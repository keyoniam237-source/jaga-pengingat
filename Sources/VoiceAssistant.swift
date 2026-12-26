import AppKit
import SwiftUI
import Speech
import Network
import AVFoundation
import Carbon

// MARK: - Asisten Suara
// Bicara ke Jagaku → suara diubah jadi teks (Speech, bahasa Indonesia) →
// dikirim ke Claude Code di Mac ini (perintah `claude`, memakai akun Claude pemilik) →
// Claude mengerjakan di folder proyek → jawabannya dibacakan.
// Aturan: tidak pernah menerbitkan (git push) sebelum pemilik bilang "acc".

final class VoiceAssistant: NSObject, ObservableObject {
    static let shared = VoiceAssistant()

    enum Phase: Equatable { case idle, listening, working, speaking }

    struct Entry: Identifiable {
        let id = UUID()
        let fromUser: Bool
        let text: String
        let date = Date()
    }

    @Published var phase: Phase = .idle { didSet { if phase != oldValue { Diagnosa.catat("fasa \(phase)"); phaseChanged() } } }
    @Published var liveText = ""
    @Published var entries: [Entry] = []
    @Published var claudePath: String? = nil
    @Published var checkedClaude = false
    @Published var lastError: String? = nil
    @Published var hasPendingChanges = false
    @AppStorage("voice.folder") var folder: String = NSHomeDirectory() + "/JagaProjects"
    @AppStorage("voice.speak") var speakReplies = true
    @AppStorage("voice.clap") var clapEnabled = true
    @AppStorage("voice.macControl") var macControl = true
    /// Bahasa balasan: "id" Indonesia, "en" English, "auto" ikut bahasa perintah
    @AppStorage("voice.replyLang") var replyLang = "id"

    /// Mac ini bisa mengenali bahasa Indonesia tanpa internet?
    var suaraOffline: Bool { recognizer?.supportsOnDeviceRecognition ?? false }

    func L(_ id: String, _ en: String) -> String { replyLang == "en" ? en : id }
    func opened(_ what: String) -> String { L("Oke, aku buka \(what).", "Okay, opening \(what).") }

    private var languageRule: String {
        switch replyLang {
        case "en": return "\nPENTING SOAL BAHASA: pemilik boleh bicara bahasa Indonesia atau campuran, tapi SELALU jawab dalam bahasa Inggris (English) yang santai dan natural. Kalau ada perubahan yang menunggu persetujuan, akhiri dengan: \"Say acc if you want it published.\""
        case "auto": return "\nPENTING SOAL BAHASA: jawab dalam bahasa yang sama dengan bahasa yang dipakai pemilik di perintah terakhirnya."
        default: return ""
        }
    }
    @AppStorage("voice.voiceID") var voiceID = ""
    @AppStorage("voice.rate") var voiceRate = 0.5
    @AppStorage("voice.pitch") var voicePitch = 1.0
    @AppStorage("voice.clapSens") var clapSensitivity = 0.5
    @AppStorage("voice.wake") var wakeEnabled = true
    /// Berapa detik diam sebelum ucapan dianggap selesai
    @AppStorage("voice.pause") var pauseSeconds = 3.0
    /// Setelah menjawab, langsung mendengarkan lagi tanpa dipanggil ulang
    @AppStorage("voice.followUp") var followUp = true
    /// Perintah yang sudah utuh langsung dikerjakan, tanpa menunggu diam lama
    @AppStorage("voice.cepat") var cepat = true
    private var isFollowUp = false
    /// true = perintah ditangkap dari mikrofon pendengar "Hai Jaga" yang sudah menyala, tanpa jeda
    private var arusPanggil = false
    private var sapaTunda: Timer?
    private var sesi = 0
    private var sambung = PenyambungUcapan()
    /// Bola-bola di dalam aplikasi. Selama salah satunya terlihat, bola melayang tidak muncul, jadi tidak pernah ada dua sekaligus.
    private let bolaDalam = NSHashTable<NSView>.weakObjects()
    weak var layarUtama: NSView?
    private static func terlihat(_ v: NSView?) -> Bool {
        guard let v = v, let j = v.window, !v.isHiddenOrHasHiddenAncestor else { return false }
        return j.isVisible && !j.isMiniaturized && j.occlusionState.contains(.visible)
    }
    func daftarBola(_ v: NSView, _ on: Bool) {
        if on { bolaDalam.add(v) } else { bolaDalam.remove(v) }
        DispatchQueue.main.async { self.segarkanBola() }   // jangan membuka panel di tengah SwiftUI menggambar
    }
    func layarTampil() -> Bool { Self.terlihat(layarUtama) }
    /// Slide jawaban yang sedang tampil di layar utama
    var kartu: AppCommand.Kartu?
    @Published var clapActive = false
    /// Level suara 0…1 (mikrofon saat mendengarkan) untuk animasi bola
    @Published var level: Float = 0
    private let clap = ClapDetector()
    private var listenAfterSpeech = false

    /// Dipanggil untuk menampilkan status di Touch Bar.
    var onStatus: ((String, String, String) -> Void)?

    /// Mode senyap ala Jarvis: tanpa jawaban suara & tanpa tulisan — cukup bola berdetak, perintah langsung dikerjakan.
    @AppStorage("voice.silent") var silent = true
    /// Sapaan saat dipanggil ("Hai Jaga" / tepuk tangan)
    @AppStorage("voice.greeting") var greeting = "Hey, Mister Aim."

    private func notify(_ title: String, _ detail: String, _ symbol: String) {
        if !silent { onStatus?(title, detail, symbol) }
    }

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "id-ID"))
    private var audio: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var silenceTimer: Timer?
    private var process: Process?
    private var hasSession = false
    private let synth = AVSpeechSynthesizer()

    override init() {
        super.init()
        synth.delegate = self
        // jendela dibuka, ditutup, atau tertutup aplikasi lain → pilih lagi bola mana yang tampil
        NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: nil, queue: .main) { [weak self] n in
            if !(n.object is NSPanel) { self?.segarkanBola() }
        }
        clap.onDoubleClap = { [weak self] in self?.wakeByClap() }
        clap.onWakeWord = { [weak self] sisa in self?.dipanggil(sisa) ?? false }
        clap.onPerintah = { [weak self] t, selesai in self?.lanjutPerintah(t, selesai) }
        clap.onAktif = { [weak self] on in self?.clapActive = on }
        clap.onLevel = { [weak self] v in self?.level = v }
    }

    // MARK: Tepuk tangan dua kali → bangun

    /// Dipanggil saat aplikasi mulai: nyalakan pendengar tepuk tangan kalau izin mikrofon sudah ada.
    func startClapIfAllowed() {
        guard clapEnabled || wakeEnabled else { return }
        if AVCaptureDevice.authorizationStatus(for: .audio) == .authorized { phaseChanged() }
    }

    func setClap(_ on: Bool) {
        clapEnabled = on
        if on {
            AVCaptureDevice.requestAccess(for: .audio) { ok in
                DispatchQueue.main.async {
                    if !ok { self.lastError = "Izinkan Mikrofon untuk Jagaku di Pengaturan Sistem › Privasi & Keamanan." }
                    self.phaseChanged()
                }
            }
        } else { phaseChanged() }
    }

    func setWake(_ on: Bool) {
        wakeEnabled = on
        guard on else { phaseChanged(); return }
        SFSpeechRecognizer.requestAuthorization { auth in
            AVCaptureDevice.requestAccess(for: .audio) { ok in
                DispatchQueue.main.async {
                    if auth != .authorized || !ok {
                        self.lastError = "Izinkan Mikrofon dan Pengenalan Ucapan untuk Jagaku di Pengaturan Sistem › Privasi & Keamanan."
                    }
                    self.phaseChanged()
                }
            }
        }
    }

    private let orb = OrbPanel()

    private var paused = false
    /// Istirahatkan pendengar "Hai Jaga" & tepuk tangan (mis. saat merekam bacaan Quran).
    func pause(_ on: Bool) { paused = on; phaseChanged() }

    func segarkanBola() { orb.update(phase: bolaDalam.allObjects.contains(where: Self.terlihat) ? .idle : phase) }

    private func phaseChanged() {
        segarkanBola()
        let wakeOK = wakeEnabled && SFSpeechRecognizer.authorizationStatus() == .authorized
        let want = (clapEnabled || wakeOK) && (phase == .idle || (arusPanggil && phase == .listening)) && !paused && AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        clap.sensitivity = clapSensitivity
        clap.clapOn = clapEnabled
        clap.wakeOn = wakeOK
        if want { clapActive = clap.start() } else { clap.stop(); clapActive = false }
    }

    // MARK: "Hai Jaga, geser gym ke jam 5" dalam satu ucapan

    /// Setiap kali Jaga dipanggil, layar Jarvis dibuka dan dibawa ke depan.
    private func bukaLayar() {
        if LayarJarvis.aktif, !layarTampil() { AppCommand.bukaHalaman?("utama") }
    }

    /// Dipanggil begitu "Hai Jaga" terdengar. `sisa` = kata-kata yang sudah menyusul setelahnya.
    private func dipanggil(_ sisa: String) -> Bool {
        Diagnosa.catat("dipanggil Hai Jaga")
        guard phase == .idle, !paused else { return false }
        AppCommand.sinkron?()   // data terbaru dari HP/web diambil selagi kamu bicara
        lastError = nil
        arusPanggil = true
        isFollowUp = false
        liveText = sisa
        bukaLayar()
        phase = .listening
        sapaTunda?.invalidate()
        // tidak ada lanjutannya → sapa dulu, lalu dengarkan seperti biasa
        let t = Timer(timeInterval: 1.1, repeats: false) { [weak self] _ in
            guard let self = self, self.arusPanggil, self.phase == .listening, self.liveText.isEmpty else { return }
            self.lepasArus()
            self.phase = .idle
            self.wakeByClap(symbol: "waveform")
        }
        RunLoop.main.add(t, forMode: .common)
        sapaTunda = t
        if !sisa.isEmpty { restartSilenceTimer(after: jeda(sisa)) }
        return true
    }

    private func lanjutPerintah(_ t: String, _ selesai: Bool) {
        guard arusPanggil, phase == .listening else { return }
        if t != liveText, !t.isEmpty { liveText = t; restartSilenceTimer(after: jeda(t)) }
        guard selesai else { return }
        if liveText.isEmpty { lepasArus(); phase = .idle; wakeByClap(symbol: "waveform") } else { finishListening() }
    }

    private func lepasArus() {
        sapaTunda?.invalidate(); sapaTunda = nil
        guard arusPanggil else { return }
        arusPanggil = false
        clap.akhiriPerintah()
    }

    /// Berapa lama diam sebelum perintah dijalankan: sebentar kalau kalimatnya sudah utuh, lebih lama kalau masih menggantung.
    private func jeda(_ t: String) -> TimeInterval {
        guard cepat else { return max(1.2, pauseSeconds) }
        if AppCommand.menggantung(t) { return max(2.2, min(pauseSeconds, 3)) }
        if AppCommand.sudahLengkap(t) || Self.isApproval(t) { return 0.7 }
        return min(max(1.2, pauseSeconds), 1.8)
    }

    /// Tutup bola tanpa mengirim apa pun.
    func batalDengar() {
        listenAfterSpeech = false
        if phase == .speaking { synth.stopSpeaking(at: .immediate) }
        guard phase == .listening else { return }
        lepasArus(); stopAudio(); liveText = ""; isFollowUp = false
        phase = .idle
    }

    private func wakeByClap(symbol: String = "hands.clap") {
        guard phase == .idle else { return }
        bukaLayar()
        let custom = greeting.trimmingCharacters(in: .whitespacesAndNewlines)
        let hi = custom.isEmpty ? L("Hai, ada yang bisa aku bantu?", "Hi, what can I do for you?") : custom
        notify("Jagaku siap", hi, symbol)
        if !speakReplies && !silent {
            // mode senyap: cukup bunyi "tink" pendek, lalu langsung mendengarkan perintah
            NSSound(named: "Tink")?.play()
            isFollowUp = false
            startListening()
            return
        }
        listenAfterSpeech = true
        speak(hi, force: true)
        DispatchQueue.main.async { self.isFollowUp = false }
    }

    // MARK: Perintah cepat di Mac (buka website, aplikasi, folder)

    private static let sites: [(keys: [String], url: String, name: String)] = [
        (["udang", "senno", "mas seno", "masseno"], "https://udangkejumassenno.my.id", "website Udang Keju Mas Senno"),
        (["jaga kasir", "jagakasir", "kasir"], "https://jagakasir.my.id", "Jaga Kasir"),
        (["kosan", "jaga kos"], "https://jagapatner.my.id/kosan", "Jaga Kosan"),
        (["patner game", "partner game", "game"], "https://jagapatner.my.id/game", "Patner Game"),
        (["jagaku web", "pengingat"], "https://jagapatner.my.id/pengingat", "Jagaku versi web"),
        (["coffspot", "cofspot", "coffee spot", "kopi spot"], "https://coffspot.my.id", "Coffspot"),
        (["jagapatner", "jaga patner", "jaga partner", "jagapartner", "website jaga", "web jaga"], "https://jagapatner.my.id", "website Jaga Partner"),
        (["youtube"], "https://youtube.com", "YouTube"),
        (["instagram"], "https://instagram.com", "Instagram"),
        (["whatsapp web", "wa web"], "https://web.whatsapp.com", "WhatsApp Web"),
        (["github"], "https://github.com/keyoniam237-source", "GitHub"),
        (["supabase"], "https://supabase.com/dashboard", "Supabase"),
        (["gmail", "email"], "https://mail.google.com", "Gmail"),
        (["google"], "https://google.com", "Google")
    ]

    private static let folders: [(keys: [String], path: String, name: String)] = [
        (["download", "unduhan"], "Downloads", "folder Downloads"),
        (["dokumen", "document"], "Documents", "folder Dokumen"),
        (["desktop", "layar"], "Desktop", "Desktop"),
        (["gambar", "foto", "picture", "photo"], "Pictures", "folder Gambar"),
        (["video", "movie", "film"], "Movies", "folder Video"),
        (["musik", "music", "lagu"], "Music", "folder Musik"),
        (["proyek", "project", "jagaprojects"], "JagaProjects", "folder proyek")
    ]

    /// Mengembalikan teks jawaban kalau perintah bisa langsung dikerjakan di Mac, atau nil.
    func quickAction(_ text: String) -> String? {
        var t = " " + text.lowercased() + " "
        for (a, b) in [(" titik ", "."), (" dot ", "."), (" garis miring ", "/")] { t = t.replacingOccurrences(of: a, with: b) }
        t = t.components(separatedBy: CharacterSet(charactersIn: ",!?")).joined()
        if let v = volumeAction(t) { return v }
        if let c = calculate(text) { return c }
        let verbs = ["tolong bukain ", "tolong buka ", "please open ", "bukain ", "bukakan ", "buka ", "open ", "jalankan ", "launch "]
        guard let v = verbs.first(where: { t.contains(" " + $0) || t.hasPrefix(" " + $0) }),
              let r = t.range(of: v) else { return nil }
        var rest = String(t[r.upperBound...])
        for w in ["website ", "web ", "situs ", "aplikasi ", "app ", "the ", "my ", "folder ", "dong", " ya", " please", " sekarang", " aku", " saya"] {
            rest = rest.replacingOccurrences(of: w, with: " ")
        }
        rest = rest.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        guard !rest.isEmpty else { return nil }
        let isFolderAsk = t.contains("folder")
        let fm = FileManager.default
        let home = NSHomeDirectory()

        // 1. Alamat web yang diucapkan langsung (mis. "udangkejumassenno.my.id")
        let squashed = rest.replacingOccurrences(of: " ", with: "")
        if !isFolderAsk, squashed.range(of: #"^[a-z0-9-]+(\.[a-z0-9-]+)+(/\S*)?$"#, options: .regularExpression) != nil,
           let u = URL(string: "https://" + squashed) {
            NSWorkspace.shared.open(u); return opened("\(squashed)")
        }
        // 2. Folder
        if isFolderAsk || Self.folders.contains(where: { f in f.keys.contains { rest.contains($0) } }) {
            if let f = Self.folders.first(where: { f in f.keys.contains { rest.contains($0) } }) {
                let path = home + "/" + f.path
                try? fm.createDirectory(atPath: path, withIntermediateDirectories: true)
                NSWorkspace.shared.open(URL(fileURLWithPath: path)); return opened("\(f.name)")
            }
            for base in [folder, home, home + "/Documents", home + "/Desktop"] {
                let b = (base as NSString).expandingTildeInPath
                if let items = try? fm.contentsOfDirectory(atPath: b),
                   let hit = items.first(where: { Self.norm($0).contains(Self.norm(rest)) || Self.norm(rest).contains(Self.norm($0)) && Self.norm($0).count > 3 }) {
                    NSWorkspace.shared.open(URL(fileURLWithPath: b + "/" + hit)); return opened("folder \(hit)")
                }
            }
            if isFolderAsk { return L("Aku belum menemukan folder \(rest).", "I couldn't find the folder \(rest).") }
        }
        // 3. Website JAGA & situs umum
        if let s = Self.sites.first(where: { s in s.keys.contains { rest.contains($0) } }), let u = URL(string: s.url) {
            NSWorkspace.shared.open(u); return opened("\(s.name)")
        }
        // 4. Aplikasi di Mac
        let key = Self.norm(rest)
        for dir in ["/Applications", "/System/Applications", "/System/Applications/Utilities", home + "/Applications"] {
            guard let apps = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            if let hit = apps.filter({ $0.hasSuffix(".app") }).first(where: {
                let n = Self.norm(String($0.dropLast(4)))
                return n == key || (key.count > 3 && (n.contains(key) || key.contains(n) && n.count > 3))
            }) {
                NSWorkspace.shared.open(URL(fileURLWithPath: dir + "/" + hit)); return opened("\(hit.dropLast(4))")
            }
        }
        return nil
    }

    /// "putar lagu X", "mainkan X di youtube", "play X on youtube" → kata kunci lagu/video
    static func youtubeQuery(_ text: String) -> String? {
        let t = " " + text.lowercased().trimmingCharacters(in: .punctuationCharacters) + " "
        let verbs = [" putarkan ", " putar ", " puterin ", " puter ", " mainkan ", " setel ", " play "]
        guard let v = verbs.first(where: { t.contains($0) }), let r = t.range(of: v) else { return nil }
        var q = " " + String(t[r.upperBound...])
        let mentionsYT = t.contains("youtube")
        for w in [" di youtube", " on youtube", " youtube", " lagu ", " video ", " musik ", " the song ", " song ", " dong", " please", " ya ", " tolong "] {
            q = q.replacingOccurrences(of: w, with: " ")
        }
        q = q.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        if q.isEmpty || ["musik", "music", "lagu", "videonya", "video", "lagi"].contains(q) { return nil }   // "putar musik" saja → biar Claude yang atur
        guard mentionsYT || t.contains(" lagu ") || t.contains(" video ") || t.contains(" song ") else { return nil }
        return q
    }

    private func playYouTube(_ q: String) {
        let enc = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? q
        guard let searchURL = URL(string: "https://www.youtube.com/results?search_query=\(enc)") else { return }
        phase = .working
        notify("YouTube", q, "play.rectangle")
        var req = URLRequest(url: searchURL)
        req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15", forHTTPHeaderField: "User-Agent")
        req.setValue("id-ID,id;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")
        URLSession.shared.dataTask(with: req) { data, _, _ in
            let html = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            var videoID: String?
            if let r = html.range(of: #""videoId":"([A-Za-z0-9_-]{11})""#, options: .regularExpression) {
                videoID = String(html[r].dropFirst(11).prefix(11))
            }
            DispatchQueue.main.async {
                self.phase = .idle
                let reply: String
                if let id = videoID, let u = URL(string: "https://www.youtube.com/watch?v=\(id)") {
                    NSWorkspace.shared.open(u)
                    reply = self.L("Oke, aku putar \(q) di YouTube.", "Okay, playing \(q) on YouTube.")
                } else {
                    NSWorkspace.shared.open(searchURL)
                    reply = self.L("Aku buka hasil pencarian \(q) di YouTube, tinggal pilih videonya.", "I opened YouTube results for \(q). Just pick a video.")
                }
                self.entries.append(Entry(fromUser: false, text: reply))
                self.notify("Asisten", reply, "play.rectangle")
                // jangan bacakan panjang-panjang supaya tidak menimpa lagunya
                self.speak(self.L("Oke.", "Okay."))
            }
        }.resume()
    }

    // MARK: Kalkulator lisan ("hitung 23 kali 4 kali 9 tambah 2 kali 4")

    func calculate(_ text: String) -> String? {
        var t = " " + text.lowercased() + " "
        let asks = ["hitung", "berapa", "calculate", "what is", "what's", "how much is", "kalkulasi", "jumlahkan"]
        let words: [(String, String)] = [
            (" dikali ", " * "), (" dikalikan ", " * "), (" kali ", " * "), (" times ", " * "), (" multiplied by ", " * "), ("×", " * "), (" x ", " * "),
            (" ditambah ", " + "), (" tambah ", " + "), (" plus ", " + "),
            (" dikurangi ", " - "), (" kurang ", " - "), (" minus ", " - "),
            (" dibagi ", " / "), (" bagi ", " / "), (" divided by ", " / "), (" over ", " / "), ("÷", " / "), (":", " / "),
            (" koma ", "."), (" point ", "."), (" buka kurung ", " ( "), (" tutup kurung ", " ) ")
        ]
        // angka yang diucapkan sebagai kata (0–20, puluhan sederhana tidak didukung)
        let nums: [(String, String)] = [("nol","0"),("satu","1"),("dua","2"),("tiga","3"),("empat","4"),("lima","5"),("enam","6"),("tujuh","7"),
            ("delapan","8"),("sembilan","9"),("sepuluh","10"),("sebelas","11"),("seratus","100"),("seribu","1000"),
            ("zero","0"),("one","1"),("two","2"),("three","3"),("four","4"),("five","5"),("six","6"),("seven","7"),("eight","8"),("nine","9"),("ten","10")]
        for (a, b) in words { t = t.replacingOccurrences(of: a, with: b) }
        for (a, b) in nums { t = t.replacingOccurrences(of: " \(a) ", with: " \(b) ") ; t = t.replacingOccurrences(of: " \(a) ", with: " \(b) ") }
        t = t.replacingOccurrences(of: #"(\d)\.(\d{3})(?!\d)"#, with: "$1$2", options: .regularExpression)   // 1.000 → 1000
        t = t.replacingOccurrences(of: #"(\d),(\d)"#, with: "$1.$2", options: .regularExpression)           // 2,5 → 2.5
        // ambil bagian yang berupa ekspresi saja
        let allowed = CharacterSet(charactersIn: "0123456789.+-*/() ")
        guard let r = t.range(of: #"[\d(][\d\s.+\-*/()]*"#, options: .regularExpression) else { return nil }
        let expr = String(t[r]).trimmingCharacters(in: .whitespaces)
        guard expr.unicodeScalars.allSatisfy({ allowed.contains($0) }),
              expr.rangeOfCharacter(from: CharacterSet(charactersIn: "+-*/")) != nil,
              asks.contains(where: { t.contains($0) }) || expr.count >= t.trimmingCharacters(in: .whitespaces).count - 2,
              let v = Self.evaluate(expr), v.isFinite else { return nil }
        let f = NumberFormatter()
        f.locale = Locale(identifier: replyLang == "en" ? "en_US" : "id_ID")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 4
        let out = f.string(from: NSNumber(value: v)) ?? String(v)
        return L("Hasilnya \(out).", "That's \(out).")
    }

    /// Penghitung sederhana: + - * / dan kurung, urutan operasi benar.
    static func evaluate(_ s: String) -> Double? {
        var tokens: [String] = []
        var num = ""
        for ch in s {
            if ch.isNumber || ch == "." { num.append(ch); continue }
            if !num.isEmpty { tokens.append(num); num = "" }
            if "+-*/()".contains(ch) { tokens.append(String(ch)) }
        }
        if !num.isEmpty { tokens.append(num) }
        var i = 0
        func peek() -> String? { i < tokens.count ? tokens[i] : nil }
        func factor() -> Double? {
            guard let tk = peek() else { return nil }
            if tk == "-" { i += 1; return factor().map { -$0 } }
            if tk == "(" { i += 1; let v = expr(); if peek() == ")" { i += 1 }; return v }
            i += 1; return Double(tk)
        }
        func term() -> Double? {
            guard var v = factor() else { return nil }
            while let op = peek(), op == "*" || op == "/" {
                i += 1; guard let r = factor() else { return nil }
                v = op == "*" ? v * r : v / r
            }
            return v
        }
        func expr() -> Double? {
            guard var v = term() else { return nil }
            while let op = peek(), op == "+" || op == "-" {
                i += 1; guard let r = term() else { return nil }
                v = op == "+" ? v + r : v - r
            }
            return v
        }
        let v = expr()
        return i == tokens.count ? v : nil
    }

    private func volumeAction(_ t: String) -> String? {
        func run(_ src: String) { var e: NSDictionary?; NSAppleScript(source: src)?.executeAndReturnError(&e) }
        let up = ["volume naik", "naikkan volume", "keraskan", "besarin suara", "volume up", "louder"]
        let down = ["volume turun", "turunkan volume", "kecilkan", "kecilin suara", "volume down", "quieter"]
        let mute = ["bisukan", "mute", "matikan suara"]
        if mute.contains(where: { t.contains($0) }) { run("set volume with output muted"); return L("Oke, suara dibisukan.", "Okay, sound muted.") }
        if up.contains(where: { t.contains($0) }) {
            run("set volume without output muted\nset volume output volume ((output volume of (get volume settings)) + 15)")
            return L("Oke, volume aku naikkan.", "Okay, volume up.")
        }
        if down.contains(where: { t.contains($0) }) {
            run("set volume output volume ((output volume of (get volume settings)) - 15)")
            return L("Oke, volume aku turunkan.", "Okay, volume down.")
        }
        return nil
    }

    private static func norm(_ s: String) -> String {
        s.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    // MARK: Claude Code

    private static let pathPrefix = "export PATH=\"$HOME/.local/bin:$HOME/.claude/local:/opt/homebrew/bin:/usr/local/bin:$PATH\"; "

    func checkClaude() {
        DispatchQueue.global().async {
            let out = Self.runShell(Self.pathPrefix + "command -v claude", args: [])
            DispatchQueue.main.async {
                let p = out.trimmingCharacters(in: .whitespacesAndNewlines)
                self.claudePath = p.isEmpty ? nil : p
                self.checkedClaude = true
            }
        }
    }

    private static func runShell(_ script: String, args: [String]) -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/zsh")
        p.arguments = ["-l", "-c", script, "jagaku"] + args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = Pipe()
        do { try p.run() } catch { return "" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(data: data, encoding: .utf8) ?? ""
    }

    private static let systemPrompt = """
    Kamu asisten kerja JAGA yang dipanggil lewat suara dari aplikasi Jagaku di Mac pemilik.
    Folder kerja ini berisi repo website dan aplikasi milik pemilik (misalnya jagapatner, udangkejumassenno, jaga-pengingat). \
    Kalau repo yang dimaksud belum ada di folder ini, clone dari github.com/keyoniam237-source/<nama-repo>.
    Kerjakan perintah pemilik langsung, tanpa banyak bertanya. Kalau perintahnya benar-benar tidak jelas, tanyakan satu hal saja.
    ATURAN PENTING: jangan pernah menjalankan git push atau menerbitkan ke situs live sebelum pemilik bilang "acc". \
    Setelah mengubah file website, commit di lokal boleh, lalu buka pratinjaunya dengan perintah `open <file.html>` supaya pemilik bisa melihat.
    ISI APLIKASI JAGAKU (jadwal, alarm, tugas, daftar belanja, pengeluaran, gym) tidak ada di folder ini. Kalau pemilik minta mengubahnya, \
    jangan mengedit file; tulis satu baris per perubahan dengan awalan JAGAKU: dan salah satu bentuk ini, tanpa tanda kutip: \
    JAGAKU: geser <nama jadwal> hari <hari> ke jam <jam> <pagi/siang/sore/malam> | JAGAKU: ingatkan <kegiatan> <hari/tanggal> jam <jam> | \
    JAGAKU: hapus jadwal <nama> hari <hari> | JAGAKU: tambah tugas <judul> | JAGAKU: catat <keperluan> <jumlah> ribu | JAGAKU: centang <barang> | \
    JAGAKU: tambah <barang> <harga> ribu ke belanja <hari>.
    Jawaban akhirmu akan DIBACAKAN dengan suara: tulis dalam Bahasa Indonesia sehari-hari yang santai dan natural (seperti ngobrol dengan teman), maksimal 3 kalimat pendek, tanpa markdown, tanpa kode, tanpa daftar, tanpa simbol. \
    Kalau ada perubahan yang menunggu persetujuan, akhiri dengan: "Bilang acc kalau mau diterbitkan."
    """

    private static let macPrompt = """
    Kamu juga boleh MENGOPERASIKAN Mac ini sesuai perintah pemilik: membuka dan menutup aplikasi, mengatur jendela, \
    memutar atau menjeda musik, mengatur volume, membuka file dan folder, mencari file (mdfind), menyalin atau memindahkan file, \
    membuat catatan, pengingat, atau acara kalender, mengambil tangkapan layar, dan sebagainya. Pakai `open` dan `osascript` (AppleScript/JXA). \
    Kalau macOS meminta izin "Jagaku ingin mengontrol …", beri tahu pemilik untuk klik OK.
    BATASAN: jangan menghapus file, jangan mengirim pesan, email, atau postingan atas nama pemilik, jangan membayar atau membeli apa pun, \
    dan jangan mengubah pengaturan keamanan atau kata sandi. Kalau diminta, siapkan saja (misalnya draf pesan dibuka tapi belum dikirim) \
    lalu bilang pemilik yang menekan tombol terakhirnya.
    """

    private static let macTools = [
        "Bash(osascript:*)", "Bash(mdfind:*)", "Bash(find:*)", "Bash(cp:*)", "Bash(mv:*)", "Bash(touch:*)",
        "Bash(cat:*)", "Bash(head:*)", "Bash(pbcopy:*)", "Bash(pbpaste:*)", "Bash(screencapture:*)",
        "Bash(defaults read:*)", "Bash(say:*)", "Bash(date:*)", "Bash(pwd:*)", "Bash(du:*)", "Bash(df:*)"
    ]

    private static let blockedTools = ["Bash(rm:*)", "Bash(sudo:*)", "Bash(rmdir:*)", "Bash(git push:*)"]

    private static let baseTools = [
        "Read", "Edit", "Write", "Glob", "Grep", "WebFetch",
        "Bash(git status:*)", "Bash(git diff:*)", "Bash(git log:*)", "Bash(git add:*)",
        "Bash(git commit:*)", "Bash(git pull:*)", "Bash(git clone:*)", "Bash(git checkout:*)",
        "Bash(ls:*)", "Bash(open:*)", "Bash(mkdir:*)"
    ]

    func send(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { phase = .idle; return }
        guard phase != .working else { return }
        kartu = nil
        Diagnosa.catat("dengar: \(t.count) huruf")
        entries.append(Entry(fromUser: true, text: t))
        if let q = Self.youtubeQuery(t) {
            playYouTube(q)
            return
        }
        if let h = AppCommand.jalankan(t) {
            kartu = h.kartu
            entries.append(Entry(fromUser: false, text: h.say))
            listenAfterSpeech = followUp && !h.tutup
            // Jawaban ditampilkan sebagai tulisan, tidak dibacakan. Kalau layar utama tidak terlihat, dibuka dulu.
            if h.jawab, !layarTampil() {
                if LayarJarvis.aktif { AppCommand.bukaHalaman?("utama") } else { onStatus?("Jagaku", h.say, "text.bubble") }
            } else { notify("Asisten", h.say, "checkmark.circle") }
            if h.jawab { selesaiDiam() } else { speak(h.say) }
            return
        }
        if let done = quickAction(t) {
            entries.append(Entry(fromUser: false, text: done))
            notify("Asisten", done, "arrow.up.forward.app")
            listenAfterSpeech = followUp
            speak(done)
            return
        }
        if Self.isApproval(t) && hasSession {
            run(prompt: "Pemilik bilang acc. Terbitkan perubahan yang tadi: commit kalau belum, lalu git push ke cabang utama repo yang diubah. Laporkan singkat apa yang sudah terbit.", allowPush: true)
        } else {
            run(prompt: t, allowPush: false)
        }
    }

    func approve() {
        guard hasSession, phase != .working else { return }
        send("acc")
    }

    func newConversation() {
        cancelWork()
        hasSession = false
        hasPendingChanges = false
        entries.removeAll()
    }

    static func isApproval(_ s: String) -> Bool {
        let n = s.lowercased()
            .components(separatedBy: CharacterSet.letters.inverted).joined(separator: " ")
            .split(separator: " ").joined(separator: " ")
        let exact: Set<String> = ["acc", "ac", "ak", "akk", "a c c", "ace", "oke acc", "acc ya", "ya acc", "acc terbitkan", "accept", "ok acc", "aksep"]
        return exact.contains(n) || n.hasPrefix("acc ") || n == "terbitkan" || n == "terbitkan sekarang" || n == "publish"
    }

    /// Isi Jagaku ikut dikirim, supaya Claude bisa menjawab apa pun tentang aplikasi ini tanpa menyuruh pemilik mengecek sendiri.
    private static func bekal() -> String {
        """
        \nDATA JAGAKU SAAT INI (sumber jawaban untuk pertanyaan tentang jadwal, makan, gym, tugas, belanja, uang, badan):
        \(AppCommand.ringkasan())
        CARA MENJAWAB PERTANYAAN: jawab langsung dari DATA JAGAKU atau pengetahuanmu. JANGAN pernah menyuruh pemilik mengecek, membuka, atau mengetik sendiri. \
        Tulis jawabannya sebagai slide: baris pertama "SLIDE: judul singkat | keterangan singkat", lalu paling banyak 12 baris "BARIS: teks | jam atau angka" (bagian setelah | boleh kosong). Tanpa kalimat lain.
        Untuk perintah mengerjakan sesuatu (bukan pertanyaan), jawab biasa tanpa SLIDE.
        """
    }

    private func run(prompt: String, allowPush: Bool) {
        lastError = nil
        let dir = (folder as NSString).expandingTildeInPath
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        var args: [String] = ["-p", prompt, "--permission-mode", "acceptEdits",
                              "--append-system-prompt", Self.systemPrompt + (macControl ? "\n" + Self.macPrompt : "") + languageRule + Self.bekal()]
        if hasSession { args.append("--continue") }
        if macControl { args.append("--add-dir"); args.append(NSHomeDirectory()) }
        var tools = Self.baseTools
        if macControl { tools += Self.macTools }
        if allowPush { tools.append("Bash(git push:*)") }
        args.append("--allowedTools"); args.append(contentsOf: tools)
        args.append("--disallowedTools")
        args.append(contentsOf: Self.blockedTools.filter { !(allowPush && $0 == "Bash(git push:*)") })

        let script = Self.pathPrefix + "cd \"$1\" || exit 9; shift; command -v claude >/dev/null || exit 127; exec claude \"$@\""
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/zsh")
        p.arguments = ["-l", "-c", script, "jagaku", dir] + args
        let out = Pipe(), err = Pipe()
        p.standardOutput = out
        p.standardError = err
        p.standardInput = FileHandle.nullDevice

        phase = .working
        notify("Asisten bekerja…", prompt, "hammer")

        p.terminationHandler = { [weak self] proc in
            let o = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            let e = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            DispatchQueue.main.async { self?.finished(status: proc.terminationStatus, reason: proc.terminationReason, out: o, err: e, pushed: allowPush) }
        }
        do {
            try p.run()
            process = p
        } catch {
            phase = .idle
            lastError = "Tidak bisa menjalankan Claude: \(error.localizedDescription)"
        }
    }

    private func finished(status: Int32, reason: Process.TerminationReason, out: String, err: String, pushed: Bool) {
        process = nil
        if reason == .uncaughtSignal { phase = .idle; return }   // dibatalkan
        let reply: String
        switch status {
        case 0:
            hasSession = true
            hasPendingChanges = !pushed
            let (teks, k) = Self.bacaSlide(Self.kerjakanTitipan(out))
            reply = teks
            kartu = k
        case 127:
            claudePath = nil
            reply = "Claude Code belum terpasang di Mac ini. Lihat langkah pemasangan di halaman Asisten Suara."
        case 9:
            reply = "Folder proyek tidak bisa dibuka. Pilih folder lain di halaman Asisten Suara."
        default:
            let msg = (err.isEmpty ? out : err).trimmingCharacters(in: .whitespacesAndNewlines)
            lastError = String(msg.suffix(600))
            reply = msg.lowercased().contains("login") || msg.lowercased().contains("auth")
                ? "Claude Code belum masuk akun. Buka Terminal, ketik claude, lalu masuk dulu."
                : "Maaf, ada kendala saat mengerjakan. Detailnya ada di halaman Asisten Suara."
        }
        entries.append(Entry(fromUser: false, text: reply))
        if kartu != nil {   // jawaban berupa slide: ditampilkan, tidak dibacakan
            listenAfterSpeech = followUp
            if !layarTampil(), LayarJarvis.aktif { AppCommand.bukaHalaman?("utama") }
            selesaiDiam()
            return
        }
        if silent && status != 0 { NSSound(named: "Basso")?.play() }
        notify("Asisten", reply, "checkmark.bubble")
        listenAfterSpeech = followUp && status == 0
        speak(reply)
    }

    /// Claude boleh menitipkan perintah untuk isi Jagaku lewat baris "JAGAKU: …"; dikerjakan mesin yang sama dengan perintah suara.
    private static func kerjakanTitipan(_ out: String) -> String {
        var teks: [String] = [], n = 0
        for b in out.components(separatedBy: .newlines) {
            let l = b.trimmingCharacters(in: .whitespaces)
            guard l.hasPrefix("JAGAKU:") else { teks.append(b); continue }
            n += 1
            if n <= 5, let h = AppCommand.jalankan(String(l.dropFirst(7)).trimmingCharacters(in: .whitespaces)) { teks.append(h.say) }
        }
        let r = teks.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return r.isEmpty ? "Selesai." : r
    }

    static func bacaSlide(_ s: String) -> (String, AppCommand.Kartu?) {
        func dua(_ x: Substring) -> [String] {
            let p = x.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            return [p[0], p.count > 1 ? p[1] : ""]
        }
        let l = s.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        guard let j = l.first(where: { $0.hasPrefix("SLIDE:") }) else { return (s, nil) }
        let h = dua(j.dropFirst(6)), b = l.filter { $0.hasPrefix("BARIS:") }.prefix(14).map { dua($0.dropFirst(6)) + [""] }
        let k = AppCommand.Kartu(judul: h[0], sub: h[1], jenis: b.allSatisfy { $0[1].isEmpty } ? "teks" : "harga", baris: Array(b))
        return (AppCommand.kartu(k).say, k)
    }

    func cancelWork() {
        lepasArus()
        listenAfterSpeech = false
        isFollowUp = false
        if let p = process, p.isRunning { p.terminate() }
        process = nil
        synth.stopSpeaking(at: .immediate)
        stopAudio()
        phase = .idle
    }

    // MARK: Suara keluar

    private func selesaiDiam() {
        phase = .idle
        if listenAfterSpeech { listenAfterSpeech = false; isFollowUp = true; startListening() }
    }

    private func speak(_ text: String, force: Bool = false) {
        guard (speakReplies && !silent) || force else { selesaiDiam(); return }
        let clean = text.replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: "*", with: "")
            .replacingOccurrences(of: "#", with: "")
        let u = AVSpeechUtterance(string: String(clean.prefix(700)))
        u.voice = currentVoice
        u.rate = Float(voiceRate)
        u.pitchMultiplier = Float(voicePitch)
        u.preUtteranceDelay = 0.05
        clap.stop(); clapActive = false
        phase = .speaking
        synth.speak(u)
    }

    // MARK: Pilihan suara

    /// Suara bahasa Indonesia & Inggris yang ada di Mac, yang paling natural (Premium/Enhanced) di atas.
    var availableVoices: [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("id") || $0.language.hasPrefix("en") || $0.language.hasPrefix("ms") }
            .sorted {
                let a = ($0.language.hasPrefix("id") ? 10 : 0) + $0.quality.rawValue
                let b = ($1.language.hasPrefix("id") ? 10 : 0) + $1.quality.rawValue
                return a != b ? a > b : $0.name < $1.name
            }
    }

    var currentVoice: AVSpeechSynthesisVoice? {
        if !voiceID.isEmpty, let v = AVSpeechSynthesisVoice(identifier: voiceID) { return v }
        let lang = replyLang == "en" ? "en" : "id"
        let best = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix(lang) }
            .max { $0.quality.rawValue < $1.quality.rawValue }
        return best ?? AVSpeechSynthesisVoice(language: lang == "en" ? "en-US" : "id-ID")
    }

    static func qualityLabel(_ v: AVSpeechSynthesisVoice) -> String {
        switch v.quality.rawValue {
        case 3...: return "Premium"
        case 2: return "Enhanced"
        default: return "Standar"
        }
    }

    func testVoice() {
        synth.stopSpeaking(at: .immediate)
        speak(L("Hai! Aku asisten Jagaku. Mau dibantuin apa hari ini?", "Hi! I'm your Jagaku assistant. What can I help you with today?"), force: true)
    }

    // MARK: Suara masuk

    func toggle() {
        Diagnosa.catat("klik asisten, fasa \(phase)")
        switch phase {
        case .idle: listenAfterSpeech = false; bukaLayar(); startListening()
        case .listening: finishListening()
        case .speaking: synth.stopSpeaking(at: .immediate); startListening()
        case .working: break
        }
    }

    func startListening() {
        _ = Jaringan.shared
        guard phase == .idle || phase == .speaking else { return }
        lastError = nil
        SFSpeechRecognizer.requestAuthorization { auth in
            DispatchQueue.main.async {
                guard auth == .authorized else {
                    self.lastError = "Izinkan Pengenalan Ucapan untuk Jagaku di Pengaturan Sistem › Privasi & Keamanan."
                    return
                }
                AVCaptureDevice.requestAccess(for: .audio) { ok in
                    DispatchQueue.main.async {
                        guard ok else {
                            self.lastError = "Izinkan Mikrofon untuk Jagaku di Pengaturan Sistem › Privasi & Keamanan."
                            return
                        }
                        self.beginAudio()
                    }
                }
            }
        }
    }

    private func beginAudio(_ percobaan: Int = 0) {
        // tanpa internet: pakai pengenal suara di Mac ini, kalau Mac-nya mendukung
        let offline = !Jaringan.shared.online
        if offline, recognizer?.supportsOnDeviceRecognition != true {
            lastError = "Tidak ada internet, dan Mac ini belum bisa mengenali bahasa Indonesia sendiri. Perintah suara butuh internet."
            notify("Asisten", "Perintah suara butuh internet di Mac ini.", "wifi.slash")
            return
        }
        guard let rec = recognizer, rec.isAvailable else {
            lastError = "Pengenalan suara bahasa Indonesia belum tersedia. Pastikan Mac tersambung internet."
            phaseChanged()
            return
        }
        lepasArus()
        stopAudio()
        clap.stop(); clapActive = false
        sesi += 1
        let ini = sesi
        sambung = PenyambungUcapan()
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.contextualStrings = AppCommand.kosakata()
        if offline { req.requiresOnDeviceRecognition = true }
        request = req
        liveText = ""

        // Mesin baru setiap kali: mesin lama masih memegang format mikrofon yang bisa sudah berubah (headset, panggilan suara).
        let mesin = AVAudioEngine()
        var galat: Error?
        let lempar = JagaCoba {
            let input = mesin.inputNode
            guard input.inputFormat(forBus: 0).sampleRate > 0 else { galat = NSError(domain: "Jagaku", code: 1, userInfo: [NSLocalizedDescriptionKey: "tidak ada mikrofon yang aktif"]); return }
            input.installTap(onBus: 0, bufferSize: 1024, format: nil) { [weak self] buf, _ in
                req.append(buf)
                if let ch = buf.floatChannelData?[0] {
                    var peak: Float = 0
                    for k in 0..<Int(buf.frameLength) { peak = max(peak, abs(ch[k])) }
                    let lv = min(1, peak * 3)
                    DispatchQueue.main.async { self?.level = lv }
                }
            }
            mesin.prepare()
            do { try mesin.start() } catch { galat = error }
        }
        if lempar != nil || galat != nil {
            request = nil
            if percobaan < 2 {   // mikrofon sedang berpindah tangan: coba lagi sebentar
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { if self.phase == .idle || self.phase == .speaking { self.beginAudio(percobaan + 1) } }
                return
            }
            lastError = "Mikrofon tidak bisa dipakai: \(galat?.localizedDescription ?? lempar ?? "")"
            phase = .idle
            phaseChanged()   // hidupkan lagi pendengar "Hai Jaga"
            return
        }
        audio = mesin
        Diagnosa.catat("mikrofon menyala \(mesin.inputNode.outputFormat(forBus: 0).sampleRate) Hz")
        phase = .listening
        notify("Mendengarkan…", "Bicara sekarang. Diam sebentar untuk mengirim.", "mic")
        // beri waktu mulai bicara; saat lanjutan percakapan sedikit lebih lama
        restartSilenceTimer(after: max(isFollowUp ? 8 : 6, pauseSeconds + 3))

        task = rec.recognitionTask(with: req) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self = self, self.phase == .listening, ini == self.sesi, !self.arusPanggil else { return }
                if let r = result {
                    let t = self.sambung.terima(r.bestTranscription.formattedString)
                    let berubah = t != self.liveText
                    self.liveText = t
                    if r.isFinal { self.finishListening(); return }
                    if berubah { self.restartSilenceTimer(after: self.jeda(t)) }
                }
                if error != nil { self.finishListening() }
            }
        }
    }

    private func restartSilenceTimer(after s: TimeInterval) {
        silenceTimer?.invalidate()
        let t = Timer(timeInterval: s, repeats: false) { [weak self] _ in self?.finishListening() }
        RunLoop.main.add(t, forMode: .common)
        silenceTimer = t
    }

    func finishListening() {
        guard phase == .listening else { return }
        lepasArus()
        stopAudio()
        let text = liveText
        liveText = ""
        let wasFollowUp = isFollowUp
        isFollowUp = false
        if text.trimmingCharacters(in: .whitespaces).isEmpty {
            phase = .idle
            if !wasFollowUp { notify("Asisten", "Tidak ada suara yang tertangkap.", "mic.slash") }
        } else {
            phase = .idle
            send(text)
        }
    }

    private func stopAudio() {
        silenceTimer?.invalidate(); silenceTimer = nil
        sesi += 1   // hasil terlambat dari sesi lama diabaikan
        if let a = audio { audio = nil; _ = JagaCoba { a.inputNode.removeTap(onBus: 0); a.stop() } }
        request?.endAudio(); request = nil
        task?.cancel(); task = nil
    }
}

extension VoiceAssistant: AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        DispatchQueue.main.async {
            guard self.phase == .speaking else { return }
            self.phase = .idle
            if self.listenAfterSpeech {
                self.listenAfterSpeech = false
                self.isFollowUp = true
                // jeda sedikit supaya suara sendiri tidak ikut terekam
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.startListening() }
            }
        }
    }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        DispatchQueue.main.async { self.listenAfterSpeech = false; if self.phase == .speaking { self.phase = .idle } }
    }
}

// MARK: - Pendeteksi tepuk tangan dua kali

final class ClapDetector {
    var onDoubleClap: (() -> Void)?
    /// "Hai Jaga" terdengar, beserta kata yang menyusul. true = perintahnya diteruskan lewat onPerintah.
    var onWakeWord: ((String) -> Bool)?
    var onPerintah: ((String, Bool) -> Void)?
    var onAktif: ((Bool) -> Void)?
    private var perintah = false
    private var sambung = PenyambungUcapan()
    private var generasi = 0
    private let kunci = NSLock()
    private var mauHidup = false
    private var pengamat: [NSObjectProtocol] = []
    var clapOn = true
    var wakeOn = false

    // "Hai Jaga" — pengenalan ucapan berjalan terus selama Jagaku menunggu
    private let wakeRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "id-ID"))
    private var wakeRequest: SFSpeechAudioBufferRecognitionRequest?
    private var wakeTask: SFSpeechRecognitionTask?
    private var wakeRestart: Timer?
    private var wakeFiredAt: TimeInterval = 0
    static let wakePattern = #"(^|\s)((hai|hay|hey|hei|halo|hallo|hello|hi|oke|ok|okay|ayo)\s*,?\s*(jaga|jagaku|jagak|jagga|jagah|jogja|jagal|jagat|jaka|jaja|zaga|chaga)|(hai|hei|hey|halo|hi)jaga(ku)?)(\s|$|\.|,|!|\?)"#

    /// Kata-kata setelah "Hai Jaga" yang terakhir, atau nil kalau tidak ada panggilan.
    static func setelahPanggilan(_ t: String) -> String? {
        var akhir: String.Index?, dari = t.startIndex
        while dari < t.endIndex, let r = t.range(of: wakePattern, options: [.regularExpression, .caseInsensitive], range: dari..<t.endIndex) {
            akhir = r.upperBound
            dari = r.upperBound > dari ? r.upperBound : t.index(after: dari)
        }
        return akhir.map { String(t[$0...]).trimmingCharacters(in: CharacterSet(charactersIn: " ,.!?")) }
    }

    private func startWake() {
        stopWake()
        guard wakeOn else { return }
        guard let rec = wakeRecognizer, rec.isAvailable else { jadwalkan(4); return }   // mis. internet belum tersambung saat Mac baru menyala
        generasi += 1
        let gen = generasi
        perintah = false
        sambung = PenyambungUcapan()
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        if #available(macOS 13.0, *) { req.addsPunctuation = false }
        if rec.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
        req.contextualStrings = AppCommand.kosakata()
        kunci.lock(); wakeRequest = req; kunci.unlock()
        wakeTask = rec.recognitionTask(with: req) { [weak self] result, error in
            DispatchQueue.main.async {
                // hasil dari sesi yang sudah diganti diabaikan, supaya pendengar tidak saling mematikan
                guard let self = self, gen == self.generasi, self.engine != nil else { return }
                if let r = result {
                    let text = self.sambung.terima(r.bestTranscription.formattedString)
                    self.terakhirBicara = Date().timeIntervalSince1970
                    if self.perintah {
                        self.onPerintah?(Self.setelahPanggilan(text) ?? "", r.isFinal)
                        if r.isFinal && gen == self.generasi { self.startWake() }
                        return
                    }
                    if let sisa = Self.setelahPanggilan(text), sisa.count < 80 {
                        let now = Date().timeIntervalSince1970
                        if now - self.wakeFiredAt > 2 {
                            self.wakeFiredAt = now
                            self.wakeRestart?.invalidate()
                            self.perintah = true
                            if self.onWakeWord?(sisa) != true { self.perintah = false; self.startWake() }
                        }
                        return
                    }
                    if r.isFinal { self.startWake() }
                } else if error != nil {
                    if self.perintah { self.onPerintah?("", true) }
                    if gen == self.generasi { self.jadwalkan(0.3) }
                }
            }
        }
        // pengenalan ucapan Apple dibatasi ±1 menit per sesi: mulai ulang berkala, tapi jangan di tengah ucapan
        jadwalkan(45, sopan: true)
    }

    private var terakhirBicara: TimeInterval = 0
    private func jadwalkan(_ s: TimeInterval, sopan: Bool = false) {
        wakeRestart?.invalidate()
        let t = Timer(timeInterval: s, repeats: false) { [weak self] _ in
            guard let self = self, self.engine != nil, !self.perintah else { return }
            if sopan, Date().timeIntervalSince1970 - self.terakhirBicara < 1.5 { self.jadwalkan(2, sopan: true) } else { self.startWake() }
        }
        RunLoop.main.add(t, forMode: .common)
        wakeRestart = t
    }

    /// Perintah selesai ditangkap: buang teks lama dan kembali menunggu "Hai Jaga".
    func akhiriPerintah() {
        perintah = false
        if engine != nil { startWake() }
    }

    private func stopWake() {
        generasi += 1
        wakeRestart?.invalidate(); wakeRestart = nil
        kunci.lock(); let lama = wakeRequest; wakeRequest = nil; kunci.unlock()   // dibaca juga oleh utas audio
        lama?.endAudio()
        wakeTask?.cancel(); wakeTask = nil
    }

    /// Mikrofon diganti, headset dicabut, atau Mac baru bangun tidur: mesin audio berhenti diam-diam, jadi nyalakan lagi.
    private func pasangPengamat() {
        guard pengamat.isEmpty else { return }
        let pulih: (Notification) -> Void = { [weak self] n in
            guard let self = self, self.mauHidup else { return }
            if n.name == .AVAudioEngineConfigurationChange, (n.object as? AVAudioEngine) !== self.engine { return }
            self.matikan()
            self.cobaLagi(0.6)
        }
        pengamat = [NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main, using: pulih),
                    NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: pulih)]
    }
    private func cobaLagi(_ s: TimeInterval) {
        DispatchQueue.main.asyncAfter(deadline: .now() + s) { [weak self] in
            guard let self = self, self.mauHidup, self.engine == nil else { return }
            self.onAktif?(self.start())
        }
    }
    /// 0 = kurang peka, 1 = sangat peka
    var sensitivity: Double = 0.5
    private var engine: AVAudioEngine?
    private var background: Float = 0.01
    private var lastClap: TimeInterval = 0
    private var lastLoud: TimeInterval = 0
    private var cooldownUntil: TimeInterval = 0

    @discardableResult
    func start() -> Bool {
        mauHidup = true
        pasangPengamat()
        if engine != nil {
            if wakeOn && wakeTask == nil { startWake() }
            if !wakeOn && wakeTask != nil { stopWake() }
            return true
        }
        let e = AVAudioEngine()
        var jalan = false
        let lempar = JagaCoba {
            let input = e.inputNode
            guard input.inputFormat(forBus: 0).sampleRate > 0 else { return }
            input.installTap(onBus: 0, bufferSize: 512, format: nil) { [weak self] buf, _ in
                guard let self = self else { return }
                self.analyze(buf)
                self.kunci.lock(); let q = self.wakeRequest; self.kunci.unlock()
                q?.append(buf)
            }
            e.prepare()
            jalan = (try? e.start()) != nil
        }
        guard lempar == nil, jalan else { _ = JagaCoba { e.inputNode.removeTap(onBus: 0); e.stop() }; cobaLagi(3); return false }
        engine = e
        startWake()
        return true
    }

    func stop() { mauHidup = false; perintah = false; matikan() }

    private func matikan() {
        stopWake()
        guard let e = engine else { return }
        engine = nil
        _ = JagaCoba { e.inputNode.removeTap(onBus: 0); e.stop() }
    }

    /// Level mikrofon 0…1 untuk tampilan (dibaca dari thread utama)
    var onLevel: ((Float) -> Void)?
    private var levelTick: TimeInterval = 0
    private var floor: Float = 0.003

    private func analyze(_ buf: AVAudioPCMBuffer) {
        guard let ch = buf.floatChannelData?[0] else { return }
        let n = Int(buf.frameLength)
        guard n > 0 else { return }
        let rate = buf.format.sampleRate > 0 ? buf.format.sampleRate : 44100
        let chunk = max(64, Int(rate / 100))            // ±10 ms
        let base = Date().timeIntervalSince1970 - Double(n) / rate
        let s = Float(min(max(sensitivity, 0), 1))
        let minAbs: Float = 0.015 + 0.12 * (1 - s)      // 0.015 … 0.135
        let ratio: Float = 5 + 7 * (1 - s)              // 5 … 12 × suara latar
        var maxPeak: Float = 0
        var i = 0
        while i < n {
            let end = min(n, i + chunk)
            var peak: Float = 0, sq: Float = 0
            for k in i..<end { let v = ch[k]; let a = abs(v); sq += v * v; if a > peak { peak = a } }
            let rms = (sq / Float(end - i)).squareRoot()
            maxPeak = max(maxPeak, peak)
            let t = base + Double(i) / rate
            // tepukan = lonjakan tajam & singkat jauh di atas suara latar
            let isClap = clapOn && peak > minAbs && rms > floor * ratio && peak > rms * 2.2
            if isClap {
                if t - lastLoud > 0.09 && t > cooldownUntil {
                    let gap = t - lastClap
                    if gap > 0.12 && gap < 0.9 {
                        lastClap = 0
                        cooldownUntil = t + 2.0
                        DispatchQueue.main.async { self.onDoubleClap?() }
                    } else {
                        lastClap = t
                    }
                }
                lastLoud = t
            } else if rms > floor * ratio {
                lastLoud = t                             // suara panjang (bicara/musik) bukan tepukan
            } else {
                floor = max(0.0005, floor * 0.995 + rms * 0.005)
            }
            i = end
        }
        let now = Date().timeIntervalSince1970
        if now - levelTick > 0.08 {
            levelTick = now
            let lv = min(1, maxPeak * 3)
            DispatchQueue.main.async { self.onLevel?(lv) }
        }
    }
}

// MARK: - Tombol pintas ⌥⌘J (tanpa izin Aksesibilitas)

enum VoiceHotKey {
    private static var ref: EventHotKeyRef?
    static let label = "⌥⌘J"

    static func register() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { VoiceAssistant.shared.toggle() }
            return noErr
        }, 1, &type, nil, nil)
        let id = EventHotKeyID(signature: OSType(0x4A414741), id: 1)   // "JAGA"
        RegisterEventHotKey(UInt32(kVK_ANSI_J), UInt32(cmdKey | optionKey), id, GetApplicationEventTarget(), 0, &ref)
    }
}

// MARK: - Halaman

struct VoicePage: View {
    @ObservedObject var va = VoiceAssistant.shared

    var body: some View {
        PageScroll("Asisten Suara", subtitle: "Bilang “Hai Jaga”, tepuk tangan 2×, atau tekan \(VoiceHotKey.label), lalu bicara. Contoh: “geser gym besok ke jam 5 sore”, “catat ngopi 25 ribu”, “buka website udang”, “buka folder Downloads”, “ganti warna tombol di Jaga Kasir”.") {
            Card {
                VStack(spacing: 14) {
                    Button { va.toggle() } label: {
                        ZStack {
                            BolaJarvis().frame(width: 240, height: 240).background(PenandaBola()).allowsHitTesting(false)
                            if va.phase == .idle {
                                Image(systemName: micIcon).font(.system(size: 30, weight: .semibold)).foregroundColor(.white.opacity(0.9))
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(va.phase == .working)

                    Text(statusText).font(.title3.weight(.semibold))
                    if !va.liveText.isEmpty {
                        Text("“\(va.liveText)”").foregroundColor(.secondary).multilineTextAlignment(.center)
                    }
                    HStack(spacing: 10) {
                        if va.phase == .working || va.phase == .speaking {
                            Button("Hentikan") { va.cancelWork() }
                        }
                        if va.hasPendingChanges && va.phase == .idle {
                            Button { va.approve() } label: { Label("Terbitkan (acc)", systemImage: "paperplane") }
                        }
                        Button("Percakapan baru") { va.newConversation() }.disabled(va.entries.isEmpty)
                    }
                    if let e = va.lastError {
                        Text(e).font(.caption).foregroundColor(.neonPink).textSelection(.enabled)
                    }
                }
                .frame(maxWidth: .infinity)
            }

            if va.checkedClaude && va.claudePath == nil { setupCard }

            if !va.entries.isEmpty {
                Card("Percakapan", icon: "bubble.left.and.bubble.right") {
                    ForEach(va.entries) { e in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: e.fromUser ? "person.wave.2" : "sparkles")
                                .foregroundColor(e.fromUser ? .neonCyan : .jagaGold).frame(width: 20)
                            Text(e.text).textSelection(.enabled)
                            Spacer()
                        }
                        .padding(.vertical, 3)
                    }
                }
            }

            Card("Pengaturan asisten", icon: "gearshape") {
                HStack {
                    Text("Folder proyek:")
                    Text(va.folder).foregroundColor(.secondary).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("Pilih…") { pickFolder() }
                }
                Toggle("Mode senyap ala Jarvis: tidak menjawab dengan suara atau tulisan, cukup bola berdetak lalu dikerjakan", isOn: va.$silent)
                HStack {
                    Text("Sapaan saat dipanggil")
                    TextField("Hey, Mister Aim.", text: va.$greeting).textFieldStyle(.roundedBorder)
                }
                if !va.silent {
                    Toggle("Bacakan jawaban dengan suara", isOn: va.$speakReplies)
                }
                Text(va.suaraOffline ? "Suara tanpa internet: bisa di Mac ini." : "Suara tanpa internet: belum bisa di Mac ini, pengenal bahasa Indonesia dari macOS butuh internet. Jadwal, alarm, dan layar utama tetap jalan tanpa internet.")
                    .font(.caption).foregroundColor(.secondary)
                Toggle("Tetap mendengarkan setelah menjawab (lanjut bicara tanpa panggil “Hai Jaga” lagi)", isOn: va.$followUp)
                HStack {
                    Toggle("Respons cepat", isOn: va.$cepat).help("Perintah yang sudah jelas langsung dikerjakan tanpa menunggu diam lama")
                    Text("Tunggu diam \(String(format: "%.1f", va.pauseSeconds)) detik sebelum dikirim").font(.caption)
                    Slider(value: va.$pauseSeconds, in: 1.5...5, step: 0.5)
                }
                Picker("Bahasa balasan", selection: Binding(get: { va.replyLang }, set: { va.replyLang = $0; va.voiceID = ""; va.objectWillChange.send() })) {
                    Text("Bahasa Indonesia").tag("id")
                    Text("English").tag("en")
                    Text("Ikuti bahasaku").tag("auto")
                }
                .pickerStyle(.segmented)
                Text("Kamu tetap boleh bicara bahasa Indonesia. Kalau pilih English, Jagaku menjawab dan bersuara dalam bahasa Inggris.")
                    .font(.caption).foregroundColor(.secondary)
                HStack {
                    Picker("Suara", selection: Binding(get: { va.currentVoice?.identifier ?? "" }, set: { va.voiceID = $0 })) {
                        ForEach(va.availableVoices, id: \.identifier) { v in
                            Text("\(v.name) · \(v.language) · \(VoiceAssistant.qualityLabel(v))").tag(v.identifier)
                        }
                    }
                    Button("Tes suara") { va.testVoice() }
                }
                HStack {
                    Text("Kecepatan").font(.caption)
                    Slider(value: va.$voiceRate, in: 0.38...0.6)
                    Text("Nada").font(.caption)
                    Slider(value: va.$voicePitch, in: 0.8...1.3)
                }
                Text("Biar lebih natural: buka Pengaturan Sistem › Aksesibilitas › Konten Lisan › Suara Sistem › Kelola Suara…, centang suara Bahasa Indonesia versi Enhanced/Premium (misalnya Damayanti), tunggu unduhan selesai, lalu pilih di sini. Tutup dan buka lagi halaman ini kalau suaranya belum muncul.")
                    .font(.caption).foregroundColor(.secondary)
                Divider()
                Toggle("Boleh mengoperasikan Mac (buka/atur aplikasi, file, musik, volume, kalender…)", isOn: va.$macControl)
                Text("Asisten tidak akan menghapus file, mengirim pesan, atau membayar apa pun. Kalau macOS bertanya “Jagaku ingin mengontrol …”, klik OK.")
                    .font(.caption).foregroundColor(.secondary)
                Toggle(isOn: Binding(get: { va.wakeEnabled }, set: { va.setWake($0); va.objectWillChange.send() })) {
                    Text("Panggil dengan suara: “Hai Jaga” / “Hey Jaga” / “Halo Jaga”") + Text(va.clapActive && va.wakeEnabled ? "  · aktif" : "").foregroundColor(.neonGreen)
                }
                Toggle(isOn: Binding(get: { va.clapEnabled }, set: { va.setClap($0) })) {
                    Text("Tepuk tangan 2× untuk membangunkan Jagaku") + Text(va.clapActive ? "  · aktif" : "").foregroundColor(.neonGreen)
                }
                if va.clapEnabled {
                    HStack {
                        Text("Kepekaan tepukan").font(.caption)
                        Slider(value: va.$clapSensitivity, in: 0...1)
                    }
                    HStack(spacing: 8) {
                        Text("Mikrofon").font(.caption)
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.08))
                                Capsule().fill(Color.neonGreen).frame(width: g.size.width * CGFloat(va.clapActive || va.phase == .listening ? va.level : 0))
                            }
                        }
                        .frame(height: 6)
                        Text(va.clapActive ? "mendengar" : "mati").font(.caption).foregroundColor(va.clapActive ? .neonGreen : .secondary)
                    }
                    Text("Bar hijau harus melonjak saat kamu tepuk. Kalau tidak bergerak sama sekali, cek izin Mikrofon untuk Jagaku.")
                        .font(.caption).foregroundColor(.secondary)
                }
                Text("Perubahan website tidak pernah langsung terbit. Asisten membuka pratinjau dulu; bilang “acc” atau tekan Terbitkan untuk menerbitkan.")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .onAppear { if !va.checkedClaude { va.checkClaude() } }
    }

    private var setupCard: some View {
        Card("Pasang Claude Code dulu (sekali saja)", icon: "wrench.and.screwdriver") {
            Text("Asisten memakai Claude Code di Mac ini dan akun Claude kamu. Buka Terminal, tempel perintah ini, tekan Enter:")
            Text("curl -fsSL https://claude.ai/install.sh | bash")
                .font(.system(.body, design: .monospaced)).textSelection(.enabled)
                .padding(8).background(Color.primary.opacity(0.06)).cornerRadius(8)
            Text("Lalu ketik  claude  di Terminal dan masuk dengan akun Claude kamu. Setelah itu tekan Cek lagi.")
            Button("Cek lagi") { va.checkClaude() }
        }
    }

    private var micColor: Color {
        switch va.phase {
        case .listening: return .neonPink
        case .working: return .jagaGold
        case .speaking: return .neonGreen
        case .idle: return va.claudePath == nil ? .gray : .neonCyan
        }
    }
    private var micIcon: String {
        switch va.phase {
        case .listening: return "waveform"
        case .working: return "hourglass"
        case .speaking: return "speaker.wave.2"
        case .idle: return "mic"
        }
    }
    private var statusText: String {
        switch va.phase {
        case .listening: return "Mendengarkan… diam sebentar untuk mengirim"
        case .working: return "Sedang dikerjakan…"
        case .speaking: return "Membacakan jawaban"
        case .idle: return "Tekan untuk bicara (\(VoiceHotKey.label))"
        }
    }

    private func pickFolder() {
        let p = NSOpenPanel()
        p.canChooseDirectories = true
        p.canChooseFiles = false
        p.canCreateDirectories = true
        p.prompt = "Pilih"
        if p.runModal() == .OK, let u = p.url { va.folder = u.path }
    }
}


// MARK: - Bola asisten bercahaya & berasap

struct JagaOrb: View {
    var phase: VoiceAssistant.Phase
    var level: Float
    var size: CGFloat = 160

    private var palette: [Color] {
        switch phase {
        case .listening: return [Color(red: 0.25, green: 0.85, blue: 1.0), Color(red: 0.45, green: 0.40, blue: 1.0), Color(red: 0.95, green: 0.35, blue: 0.85)]
        case .working:   return [Color(red: 1.0, green: 0.78, blue: 0.30), Color(red: 0.98, green: 0.45, blue: 0.25), Color(red: 0.55, green: 0.35, blue: 0.95)]
        case .speaking:  return [Color(red: 0.30, green: 0.95, blue: 0.65), Color(red: 0.20, green: 0.70, blue: 1.0), Color(red: 0.60, green: 0.45, blue: 1.0)]
        case .idle:      return [Color(red: 0.30, green: 0.55, blue: 0.95), Color(red: 0.35, green: 0.30, blue: 0.75), Color(red: 0.20, green: 0.75, blue: 0.85)]
        }
    }

    var body: some View {
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let speed: Double = phase == .working ? 1.0 : phase == .idle ? 0.6 : 1.3
            // detak jantung saat bekerja: dua denyut cepat lalu jeda (±72 bpm)
            let beatPhase = (t * 1.2).truncatingRemainder(dividingBy: 1)
            let beat = exp(-pow((beatPhase - 0.08) / 0.05, 2)) + 0.6 * exp(-pow((beatPhase - 0.30) / 0.05, 2))
            let pulse: CGFloat = phase == .speaking ? CGFloat(0.06 * (sin(t * 9) + sin(t * 5.3)))
                               : phase == .working ? CGFloat(0.16 * beat) : 0
            let lv = CGFloat(level)
            let grow = 1 + (phase == .listening ? lv * 0.35 : 0) + pulse
            let c = palette
            ZStack {
                // asap di luar
                ForEach(0..<6, id: \.self) { i in
                    let a = t * speed * 0.5 + Double(i) * .pi / 3
                    Ellipse()
                        .fill(c[i % 3].opacity(0.30))
                        .frame(width: size * 0.75, height: size * 0.45)
                        .rotationEffect(.radians(a * 0.7))
                        .offset(x: CGFloat(cos(a)) * size * 0.16 * grow, y: CGFloat(sin(a * 1.3)) * size * 0.16 * grow)
                        .blur(radius: size * 0.12)
                }
                // inti bercahaya
                ForEach(0..<3, id: \.self) { i in
                    let a = t * speed + Double(i) * 2.1
                    Circle()
                        .fill(RadialGradient(colors: [c[i].opacity(0.95), c[i].opacity(0)], center: .center, startRadius: 0, endRadius: size * 0.35))
                        .frame(width: size * 0.62, height: size * 0.62)
                        .offset(x: CGFloat(cos(a)) * size * 0.08, y: CGFloat(sin(a)) * size * 0.08)
                        .blendMode(.screen)
                }
                Circle()
                    .fill(RadialGradient(colors: [.white.opacity(0.85), .white.opacity(0)], center: .center, startRadius: 0, endRadius: size * 0.18))
                    .frame(width: size * 0.36, height: size * 0.36)
                    .blur(radius: 4)
            }
            .scaleEffect(grow)
            .frame(width: size * 1.3, height: size * 1.3)
            .compositingGroup()
            .shadow(color: c[0].opacity(0.5), radius: size * 0.15)
        }
        .animation(.easeOut(duration: 0.12), value: level)
    }
}

/// Bola melayang di layar saat asisten mendengar, bekerja, atau bicara (seperti Siri/Jarvis).
final class OrbPanel {
    private var panel: NSPanel?
    private var hideWork: DispatchWorkItem?

    func update(phase: VoiceAssistant.Phase) {
        hideWork?.cancel()
        if phase == .idle {
            guard panel?.isVisible == true else { return }
            let w = DispatchWorkItem { [weak self] in self?.panel?.orderOut(nil) }
            hideWork = w
            // langsung hilang kalau bola di dalam aplikasi yang mengambil alih
            DispatchQueue.main.asyncAfter(deadline: .now() + (VoiceAssistant.shared.phase == .idle ? 0.6 : 0), execute: w)
            return
        }
        if panel == nil { build() }
        if panel?.isVisible != true { panel?.orderFrontRegardless() }
    }

    private func build() {
        let size = NSSize(width: 220, height: 220)
        let p = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.isMovableByWindowBackground = true
        p.contentView = NSHostingView(rootView: OrbOverlay())
        if let scr = NSScreen.main?.visibleFrame {
            p.setFrameOrigin(NSPoint(x: scr.midX - size.width / 2, y: scr.maxY - size.height - 8))   // tengah atas
        }
        panel = p
    }
}

private struct OrbOverlay: View {
    @ObservedObject var va = VoiceAssistant.shared

    // bola yang sama dengan layar utama — tanpa tulisan apa pun
    var body: some View {
        BolaJarvis()
            .overlay(Color.white.opacity(0.001).onTapGesture { va.phase == .listening ? va.finishListening() : va.cancelWork() })
            .frame(width: 220, height: 220)
    }
}

/// Status internet untuk fitur suara (dipakai juga oleh Simak hafalan).
final class Jaringan {
    static let shared = Jaringan()
    private let monitor = NWPathMonitor()
    private(set) var online = true

    private init() {
        monitor.pathUpdateHandler = { [weak self] p in
            DispatchQueue.main.async { self?.online = p.status == .satisfied }
        }
        monitor.start(queue: DispatchQueue(label: "my.id.jagapatner.jaringan"))
    }
}
