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
    private(set) var isFollowUp = false
    /// Berapa detik tetap mendengarkan setelah satu tugas selesai
    @AppStorage("voice.tetap") var tetapDetik = 60.0
    private var lanjutSampai = Date.distantPast
    /// Sapaan diucapkan suara orang; bawaannya cukup efek suara mesin
    @AppStorage("voice.sapaSuara") var sapaSuara = false
    /// true = perintah ditangkap dari mikrofon pendengar "Hai Jaga" yang sudah menyala, tanpa jeda
    private var arusPanggil = false
    /// Bola-bola di dalam aplikasi. Selama salah satunya terlihat, bola melayang tidak muncul, jadi tidak pernah ada dua sekaligus.
    private let bolaDalam = NSHashTable<NSView>.weakObjects()
    weak var layarUtama: NSView?
    private static func terlihat(_ v: NSView?) -> Bool {
        guard let v = v, let j = v.window, !v.isHiddenOrHasHiddenAncestor else { return false }
        return j.isVisible && !j.isMiniaturized && j.occlusionState.contains(.visible) && !tengahTertutup(j)
    }
    /// Jendela yang cuma kelihatan pinggirnya dianggap tidak terlihat: yang dihitung bagian tengahnya.
    private static func tengahTertutup(_ j: NSWindow) -> Bool {
        guard !(j is NSPanel), !j.isKeyWindow, let atas = NSScreen.screens.first?.frame.maxY,
              let l = CGWindowListCopyWindowInfo([.optionOnScreenAboveWindow, .excludeDesktopElements], CGWindowID(j.windowNumber)) as? [[String: Any]] else { return false }
        let f = j.frame, t = CGRect(x: f.midX - f.width * 0.18, y: atas - f.midY - f.height * 0.18, width: f.width * 0.36, height: f.height * 0.36)
        return l.contains { d in
            guard (d[kCGWindowLayer as String] as? Int) == 0, (d[kCGWindowAlpha as String] as? Double ?? 1) > 0.1,
                  let b = d[kCGWindowBounds as String] as? NSDictionary, let k = CGRect(dictionaryRepresentation: b) else { return false }
            let i = k.intersection(t); return !i.isNull && i.width * i.height > t.width * t.height * 0.5
        }
    }
    func daftarBola(_ v: NSView, _ on: Bool) {
        if on { bolaDalam.add(v) } else { bolaDalam.remove(v) }
        DispatchQueue.main.async { self.segarkanBola() }   // jangan membuka panel di tengah SwiftUI menggambar
    }
    func layarTampil() -> Bool { Self.terlihat(layarUtama) }
    /// Slide jawaban yang sedang tampil di layar utama
    var kartu: AppCommand.Kartu? { didSet { susul = []; ulangSusul = false } }
    /// kartu yang menyusul (laporan pagi), dan apakah diulang sampai dilihat
    var susul: [AppCommand.Kartu] = []
    var ulangSusul = false
    @Published var clapActive = false
    /// Level suara 0…1 (mikrofon saat mendengarkan) untuk animasi bola
    let pengukur = PengukurSuara()
    private let clap = ClapDetector()
    private var listenAfterSpeech = false
    /// Perintah terakhir diketik atau dipilih: mikrofon tidak dibuka setelahnya
    private var diketik = false

    /// Dipanggil untuk menampilkan status di Touch Bar.
    var onStatus: ((String, String, String) -> Void)?

    /// Mode senyap ala Jarvis: tanpa jawaban suara & tanpa tulisan — cukup bola berdetak, perintah langsung dikerjakan.
    @AppStorage("voice.silent") var silent = true
    /// Sapaan saat dipanggil ("Hai Jaga" / tepuk tangan)
    @AppStorage("voice.greeting") var greeting = "Halo Aim"

    private func notify(_ title: String, _ detail: String, _ symbol: String) {
        if !silent { onStatus?(title, detail, symbol) }
    }

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "id-ID"))
    private var batas: Timer?
    /// Potongan ucapan yang masih menggantung ("ingatkan aku jam…"), disambung dengan ucapan berikutnya
    private var awalan = ""
    private var silenceTimer: Timer?
    private var process: Process?
    private var hasSession = false
    private let synth = AVSpeechSynthesizer()

    override init() {
        super.init()
        synth.delegate = self
        if greeting.hasPrefix("Hey, Mister") { greeting = "Halo Aim" }   // sapaan bawaan yang lama
        // jendela dibuka, ditutup, atau tertutup aplikasi lain → pilih lagi bola mana yang tampil
        NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: nil, queue: .main) { [weak self] n in
            if !(n.object is NSPanel) { self?.segarkanBola() }
        }
        clap.onDoubleClap = { [weak self] in self?.wakeByClap() }
        clap.onWakeWord = { [weak self] sisa in self?.dipanggil(sisa) ?? false }
        clap.onPerintah = { [weak self] t, selesai in self?.lanjutPerintah(t, selesai) }
        clap.onAktif = { [weak self] on in self?.clapActive = on }
        clap.onLevel = { [weak self] v in self?.pengukur.nilai = v }
    }

    // MARK: Tepuk tangan dua kali → bangun

    /// Dipanggil saat aplikasi mulai: nyalakan pendengar tepuk tangan kalau izin mikrofon sudah ada.
    func startClapIfAllowed() {
        guard clapEnabled || wakeEnabled else { return }
        Diagnosa.catat("izin mikrofon \(AVCaptureDevice.authorizationStatus(for: .audio).rawValue), ucapan \(SFSpeechRecognizer.authorizationStatus().rawValue)")
        mintaIzin(bukaPengaturan: false)
    }

    /// Pesan kalau pendengar tidak bisa siaga karena izin, atau nil kalau beres.
    var masalahIzin: String? {
        guard clapEnabled || wakeEnabled else { return nil }
        if AVCaptureDevice.authorizationStatus(for: .audio) != .authorized { return "Mikrofon belum diizinkan. Klik di sini" }
        if wakeEnabled, SFSpeechRecognizer.authorizationStatus() != .authorized { return "Pengenalan ucapan belum diizinkan. Klik di sini" }
        return nil
    }

    func mintaIzin(bukaPengaturan: Bool) {
        let mik = AVCaptureDevice.authorizationStatus(for: .audio), ucap = SFSpeechRecognizer.authorizationStatus()
        if bukaPengaturan, mik == .denied || ucap == .denied {
            let k = mik == .denied ? "Privacy_Microphone" : "Privacy_SpeechRecognition"
            if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(k)") { NSWorkspace.shared.open(u) }
            return
        }
        AVCaptureDevice.requestAccess(for: .audio) { _ in
            SFSpeechRecognizer.requestAuthorization { _ in
                DispatchQueue.main.async { self.phaseChanged(); NotificationCenter.default.post(name: .jagaConfigChanged, object: nil) }
            }
        }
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
        if phase == .listening { PusatTangan.shared.dipanggil() }
        let wakeOK = wakeEnabled && SFSpeechRecognizer.authorizationStatus() == .authorized
        let dengar = arusPanggil && phase == .listening
        let want = !paused && (dengar || (phase == .idle && (clapEnabled || wakeOK))) && AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        clap.sensitivity = clapSensitivity
        clap.clapOn = clapEnabled
        clap.wakeOn = wakeOK || dengar
        if want { clapActive = clap.start() } else { clap.stop(); clapActive = false }
    }

    // MARK: "Hai Jaga, geser gym ke jam 5" dalam satu ucapan

    /// Setiap kali Jaga dipanggil, layar Jarvis dibuka dan dibawa ke depan.
    private func bukaLayar() {
        guard LayarJarvis.aktif, !layarTampil() else { return }
        // sedang di aplikasi lain atau membaca buku: cukup bola melayang, jawabannya nanti muncul sebagai hologram
        if HologramLuar.perlu { HologramLuar.shared.siapkan() } else { AppCommand.bukaHalaman?("utama") }
    }
    private func bukaJawaban() { if HologramLuar.perlu { HologramLuar.shared.tampil() } else { AppCommand.bukaHalaman?("utama") } }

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
        Bunyi.panggil.main()
        awalan = ""
        if sisa.isEmpty { pasangBatas(12) } else { restartSilenceTimer(after: jeda(sisa)) }
        return true
    }

    private func lanjutPerintah(_ t: String, _ selesai: Bool) {
        guard arusPanggil, phase == .listening else { return }
        let u = (awalan + " " + t).trimmingCharacters(in: .whitespaces)
        if u != liveText, !t.isEmpty { liveText = u; restartSilenceTimer(after: jeda(u)) }
        guard selesai else { return }
        if liveText.isEmpty { clap.dengarBebas(); return }                                      // baru "Hai Jaga" saja: tunggu perintahnya
        if AppCommand.menggantung(liveText) { awalan = liveText; clap.dengarBebas(); return }   // kalimat belum selesai: tunggu sambungannya
        finishListening()
    }

    private func lepasArus() {
        guard arusPanggil else { return }
        arusPanggil = false
        clap.tungguPanggilan()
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
        Bunyi.tutup.main()
    }

    private func wakeByClap(symbol: String = "hands.clap") {
        if AppCommand.sedangBunyi() { if AppCommand.selaBunyi() { Diagnosa.catat("alarm dimatikan dengan tepukan"); AppCommand.diamkan() }; return }   // tepuk dua kali = matikan alarm
        guard phase == .idle else { return }
        bukaLayar()
        let custom = greeting.trimmingCharacters(in: .whitespacesAndNewlines)
        let hi = custom.isEmpty ? L("Hai, ada yang bisa aku bantu?", "Hi, what can I do for you?") : custom
        notify("Jagaku siap", hi, symbol)
        Bunyi.panggil.main()
        if sapaSuara {
            listenAfterSpeech = true
            speak(hi, force: true)
        } else {
            isFollowUp = false
            startListening()
        }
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
    JAGAKU: tambah <barang> <harga> ribu ke belanja <hari> | JAGAKU: timer <lama> | JAGAKU: analisis keuangan. \
    Untuk perubahan yang tidak tercakup bentuk itu, tulis satu baris per perubahan: DATA: {"aksi":"ubah|tambah|hapus","bagian":"reminders","cari":{"title":"Tidur"},"isi":{"hour":22}}. \
    Semua data di aplikasi Jagaku milik pemilik dan boleh diubah atas permintaannya; ubah hanya yang diminta. Bagian dan kolomnya: \(AppCommand.skema)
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

    /// `lanjutan` = ucapan tanpa panggilan setelah tugas sebelumnya. Yang tidak dikenali dianggap obrolan biasa dan tidak dikerjakan.
    /// Menampilkan sesuatu tanpa diminta, misalnya laporan pagi.
    func sampaikan(_ h: AppCommand.Hasil, ulang: Bool = false) {
        guard phase == .idle else { return }
        kartu = h.kartu; susul = h.susul; ulangSusul = ulang
        entries.append(Entry(fromUser: false, text: h.say)); Bunyi.panggil.main()
        ucapkan(h.ucap, tunda: 1.1)
    }
    /// Membacakan laporan; panggilan "Hai Jaga" hidup lagi setelah selesai.
    private func ucapkan(_ s: String?, tunda: Double) {
        guard let s = s else { return }
        listenAfterSpeech = false
        DispatchQueue.main.asyncAfter(deadline: .now() + tunda) { [weak self] in guard let self = self, self.phase == .idle else { return }; self.speak(s, force: true, batas: 2400, suara: Self.suaraInggris()) }
    }

    func send(_ text: String, lanjutan: Bool = false, ketikan: Bool = false) {
        diketik = ketikan
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { phase = .idle; return }
        guard phase != .working else { return }
        kartu = nil
        Diagnosa.catat(ProcessInfo.processInfo.environment["JAGAKU_UJI"] != nil ? "dengar: \(t)" : "dengar: \(t.count) huruf")
        entries.append(Entry(fromUser: true, text: t))
        // sapaan saja bukan perintah: jangan sampai memakai Claude
        if t.lowercased().range(of: #"^(hai|hei|hey|halo|hallo|hi|ya|iya|oke|ok|eh|hmm|jaga)[.,!? ]*$"#, options: .regularExpression) != nil {
            entries.append(Entry(fromUser: false, text: "Ya, Aim?")); listenAfterSpeech = true; selesaiDiam(); return
        }
        let kitab = Kitab.tanya(t) && !Kitab.punyaTeks().isEmpty   // dijawab dari bukunya, bukan dari jadwal
        if !kitab, let q = Self.youtubeQuery(t) {
            playYouTube(q)
            return
        }
        if !kitab, let h = AppCommand.jalankan(t) {
            kartu = h.kartu; susul = h.susul
            entries.append(Entry(fromUser: false, text: h.say))
            listenAfterSpeech = followUp && !h.tutup
            perpanjang()
            if h.tutup { Bunyi.tutup.main() } else if h.kartu != nil { Bunyi.slide.main() } else if h.jawab { Bunyi.klik.main() } else { Bunyi.selesai.main() }
            // Jawaban ditampilkan sebagai tulisan, tidak dibacakan. Kalau layar utama tidak terlihat, dibuka dulu.
            // Peta hanya ada di layar utama, jadi layarnya dibuka walau sedang di aplikasi lain.
            if LayarJarvis.aktif, let j = h.kartu?.jenis, j.hasPrefix("peta"), j != "peta:tutup", !layarTampil() {
                HologramLuar.shared.tutup(); AppCommand.bukaHalaman?("utama")
            } else if h.jawab || (h.kartu != nil && HologramLuar.perlu), !layarTampil() {
                if LayarJarvis.aktif { bukaJawaban() } else { onStatus?("Jagaku", h.say, "text.bubble") }
            } else { notify("Asisten", h.say, "checkmark.circle") }
            if h.ucap != nil { selesaiUcap(h.ucap!) } else if h.jawab { selesaiDiam() } else { speak(h.say) }
            return
        }
        if !kitab, let done = quickAction(t) {
            entries.append(Entry(fromUser: false, text: done))
            notify("Asisten", done, "arrow.up.forward.app")
            listenAfterSpeech = followUp
            perpanjang()
            Bunyi.selesai.main()
            speak(done)
            return
        }
        if Self.isApproval(t) && hasSession {
            run(prompt: "Pemilik bilang acc. Terbitkan perubahan yang tadi: commit kalau belum, lalu git push ke cabang utama repo yang diubah. Laporkan singkat apa yang sudah terbit.", allowPush: true)
        } else {
            if lanjutan, !kitab, Date().timeIntervalSince(claudeTerakhir) > 90 {
                entries.append(Entry(fromUser: false, text: "Belum kutangkap. Ulangi, atau awali dengan Hai Jaga."))
                listenAfterSpeech = lanjutSampai.timeIntervalSinceNow > 3
                selesaiDiam()
                return
            }
            if !Jaringan.shared.online {
                entries.append(Entry(fromUser: false, text: "Yang ini butuh internet. Jadwal, tugas, sholat, latihan, dan catatan tetap bisa."))
                Bunyi.galat.main()
                selesaiDiam()
                return
            }
            run(prompt: t, allowPush: false)
        }
    }
    private var claudeTerakhir = Date.distantPast
    private func perpanjang() { lanjutSampai = Date().addingTimeInterval(max(8, tetapDetik)) }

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
        Kalau yang diminta analisis, alasan, perbandingan, saran, atau keputusan: BERPIKIR dulu dari angka di DATA JAGAKU, lalu tulis baris pertama "ANALISIS: judul singkat | kesimpulan utama" \
        dan 3 sampai 6 baris "BARIS: alasan dengan angkanya, lalu yang sebaiknya dilakukan | temuan paling banyak 5 kata". Bedakan yang tercatat dan yang kamu perkirakan, dan katakan kalau datanya belum cukup.
        HITUNGAN YANG SUDAH JADI (dari data yang sama): \(AppCommand.semuaTemuan(Store.shared.config, Date()).map { "\($0.inti): \($0.alasan)" }.joined(separator: " | "))
        Untuk perintah mengerjakan sesuatu (bukan pertanyaan), jawab biasa tanpa SLIDE.
        """
    }

    private func run(prompt: String, allowPush: Bool) {
        lastError = nil
        let dir = (folder as NSString).expandingTildeInPath
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        var args: [String] = ["-p", prompt, "--permission-mode", "acceptEdits",
                              "--append-system-prompt", Self.systemPrompt + (macControl ? "\n" + Self.macPrompt : "") + languageRule + Self.bekal() + Kitab.bekal()]
        if hasSession { args.append("--continue") }
        if macControl { args.append("--add-dir"); args.append(NSHomeDirectory()) }
        var tools = Self.baseTools
        if !Kitab.punyaTeks().isEmpty { args += ["--add-dir", Kitab.folder(.shared).path]; tools.append("Bash(\(Kitab.alat) --kitab:*)") }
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
        Bunyi.proses.main()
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
        claudeTerakhir = Date(); perpanjang()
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
        (status != 0 ? Bunyi.galat : kartu != nil ? .slide : .selesai).main()
        if kartu != nil {   // jawaban berupa slide: ditampilkan, tidak dibacakan
            listenAfterSpeech = followUp
            if !layarTampil(), LayarJarvis.aktif { bukaJawaban() }
            selesaiDiam()
            return
        }
        notify("Asisten", reply, "checkmark.bubble")
        listenAfterSpeech = followUp && status == 0
        speak(reply)
    }

    /// Claude boleh menitipkan perintah untuk isi Jagaku lewat baris "JAGAKU: …"; dikerjakan mesin yang sama dengan perintah suara.
    private static func kerjakanTitipan(_ out: String) -> String {
        var teks: [String] = [], n = 0, m = 0, gagal = 0
        let awal = Store.shared.config
        defer { if m > 1, AppCommand.berubah(awal, Store.shared.config) { AppCommand.urung = (awal, Store.shared.config) } }   // satu "batalkan" untuk semuanya
        for b in out.components(separatedBy: .newlines) {
            let l = b.trimmingCharacters(in: .whitespaces)
            if l.hasPrefix("DATA:") {   // perubahan bebas pada isi Jagaku; bisa dibatalkan dengan "batalkan"
                m += 1
                if m <= 20, AppCommand.tambal(String(l.dropFirst(5)).trimmingCharacters(in: .whitespaces)) == nil { gagal += 1 }
                continue
            }
            guard l.hasPrefix("JAGAKU:") else { teks.append(b); continue }
            n += 1
            if n <= 5, let h = AppCommand.jalankan(String(l.dropFirst(7)).trimmingCharacters(in: .whitespaces)) { teks.append(h.say) }
        }
        if gagal > 0 { teks.append("\(gagal) perubahan tidak bisa disimpan.") }
        let r = teks.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return r.isEmpty ? "Selesai." : r
    }

    static func bacaSlide(_ s: String) -> (String, AppCommand.Kartu?) {
        func dua(_ x: Substring) -> [String] {
            let p = x.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            return [p[0], p.count > 1 ? p[1] : ""]
        }
        let l = s.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        guard let j = l.first(where: { $0.hasPrefix("SLIDE:") || $0.hasPrefix("ANALISIS:") }) else { return (s, nil) }
        let analisis = j.hasPrefix("ANALISIS:"), h = dua(j.dropFirst(analisis ? 9 : 6)), b = l.filter { $0.hasPrefix("BARIS:") }.prefix(14).map { dua($0.dropFirst(6)) + [""] }
        let k = AppCommand.Kartu(judul: h[0], sub: h[1], jenis: analisis ? "rinci" : b.allSatisfy { $0[1].isEmpty } ? "teks" : "harga", baris: Array(b))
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

    private func selesaiUcap(_ s: String) { phase = .idle; ucapkan(s, tunda: 0.9) }

    private func selesaiDiam() {
        phase = .idle
        if diketik { listenAfterSpeech = false }
        if listenAfterSpeech { listenAfterSpeech = false; isFollowUp = true; startListening() }
    }

    private func speak(_ text: String, force: Bool = false, batas: Int = 700, suara: AVSpeechSynthesisVoice? = nil) {
        guard (speakReplies && !silent) || force else { selesaiDiam(); return }
        let clean = text.replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: "*", with: "")
            .replacingOccurrences(of: "#", with: "")
        let u = AVSpeechUtterance(string: String(clean.prefix(batas)))
        u.voice = suara ?? currentVoice
        u.rate = Float(voiceRate)
        u.pitchMultiplier = Float(voicePitch)
        u.preUtteranceDelay = 0.05
        clap.stop(); clapActive = false
        phase = .speaking
        synth.speak(u)
    }

    // MARK: Pilihan suara

    private var daftarSuara: [AVSpeechSynthesisVoice]?
    /// Suara bahasa Indonesia & Inggris yang ada di Mac, yang paling natural (Premium/Enhanced) di atas.
    var availableVoices: [AVSpeechSynthesisVoice] {
        if let d = daftarSuara { return d }   // memuat daftar suara itu lambat: cukup sekali
        let d = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("id") || $0.language.hasPrefix("en") || $0.language.hasPrefix("ms") }
            .sorted {
                let a = ($0.language.hasPrefix("id") ? 10 : 0) + $0.quality.rawValue
                let b = ($1.language.hasPrefix("id") ? 10 : 0) + $1.quality.rawValue
                return a != b ? a > b : $0.name < $1.name
            }
        daftarSuara = d
        return d
    }

    /// Laporan pagi berbahasa Inggris: aksen Inggris (Daniel) kalau ada, kualitas terbaik yang terpasang.
    static func suaraInggris() -> AVSpeechSynthesisVoice? {
        func nilai(_ v: AVSpeechSynthesisVoice) -> Int { (v.name.hasPrefix("Daniel") ? 100 : v.language == "en-GB" ? 20 : v.language == "en-US" ? 10 : 0) + (v.gender == .male ? 5 : 0) + v.quality.rawValue }
        return AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("en") }.max { nilai($0) < nilai($1) } ?? AVSpeechSynthesisVoice(language: "en-GB")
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
        if AppCommand.sedangBunyi() { AppCommand.diamkan(); return }   // klik saat alarm berbunyi = matikan
        Diagnosa.catat("klik asisten, fasa \(phase)")
        switch phase {
        case .idle: listenAfterSpeech = false; isFollowUp = false; bukaLayar(); Bunyi.panggil.main(); startListening()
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

    private func beginAudio() {
        guard phase == .idle || phase == .speaking else { return }
        if !Jaringan.shared.online, recognizer?.supportsOnDeviceRecognition != true {
            lastError = "Tidak ada internet. Ketik saja perintahnya di sini, lalu tekan Enter."
            notify("Asisten", "Perintah suara butuh internet di Mac ini.", "wifi.slash")
            Bunyi.galat.main()
            return
        }
        guard recognizer?.isAvailable == true else {
            lastError = "Pengenalan suara bahasa Indonesia belum tersedia. Coba lagi sebentar lagi."
            Bunyi.galat.main()
            return
        }
        liveText = ""; awalan = ""
        arusPanggil = true
        phase = .listening   // menyalakan mikrofon lewat phaseChanged()
        clap.dengarBebas()
        notify("Mendengarkan…", "Bicara sekarang. Diam sebentar untuk mengirim.", "mic")
        let s = isFollowUp ? max(5, lanjutSampai.timeIntervalSinceNow) : 12
        pasangBatas(s)
    }

    /// Tidak ada yang bicara sampai batas ini → layar kembali siaga, tetap menunggu "Hai Jaga".
    private func pasangBatas(_ s: TimeInterval) {
        batas?.invalidate()
        let t = Timer(timeInterval: s, repeats: false) { [weak self] _ in
            guard let self = self, self.phase == .listening, self.liveText.isEmpty else { return }
            self.isFollowUp = false
            self.lepasArus()
            self.phase = .idle
            Bunyi.tutup.main()
        }
        RunLoop.main.add(t, forMode: .common)
        batas = t
    }

    private func restartSilenceTimer(after s: TimeInterval) {
        silenceTimer?.invalidate()
        let t = Timer(timeInterval: s, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            // teks datang sedikit terlambat dari suara: selama orangnya masih bicara, jangan dipotong
            if self.clap.heningSejak < 0.75, !self.liveText.isEmpty { self.restartSilenceTimer(after: 0.25); return }
            self.finishListening()
        }
        RunLoop.main.add(t, forMode: .common)
        silenceTimer = t
    }

    func finishListening() {
        guard phase == .listening else { return }
        let lanjutan = isFollowUp && !clap.denganPanggilan
        lepasArus()
        stopAudio()
        let text = liveText
        liveText = ""
        isFollowUp = false
        if text.trimmingCharacters(in: .whitespaces).isEmpty {
            phase = .idle
            Bunyi.tutup.main()
        } else {
            phase = .idle
            send(text, lanjutan: lanjutan)
        }
    }

    private func stopAudio() {
        silenceTimer?.invalidate(); silenceTimer = nil
        batas?.invalidate(); batas = nil
        awalan = ""
    }
}

extension VoiceAssistant: AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        DispatchQueue.main.async {
            guard self.phase == .speaking else { return }
            self.phase = .idle
            if self.diketik { self.listenAfterSpeech = false }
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

/// Keras-pelannya mikrofon. Dipisah supaya halaman lain tidak digambar ulang 12 kali sedetik.
final class PengukurSuara: ObservableObject { @Published var nilai: Float = 0 }

struct BarMikrofon: View {
    @ObservedObject var ukur: PengukurSuara
    let hidup: Bool
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Kapsul().fill(Color.primary.opacity(0.08))
                Kapsul().fill(Color.neonGreen).frame(width: g.size.width * CGFloat(hidup ? ukur.nilai : 0))
            }
        }
        .frame(height: 6)
    }
}

struct EfekSuaraRow: View {
    @AppStorage(Bunyi.kunci) private var efek = true
    @AppStorage(Bunyi.kunciVolume) private var volume = 0.6
    @AppStorage(SuaraPengingat.kunci) private var suaraIngat = true
    @AppStorage(SuaraPengingat.kunciKali) private var kaliIngat = 3
    @State private var coba: PutarSuara?
    @AppStorage(Bunyi.kunciBurung) private var burung = true
    @ViewBuilder var body: some View {
        HStack {
            Toggle("Pengingat diucapkan dengan suara orang", isOn: $suaraIngat)
            if suaraIngat {
                Stepper("Diulang \(kaliIngat) kali", value: $kaliIngat, in: 1...5)
                Button("Coba") { coba?.berhenti(); coba = PutarSuara(["minum-1"]); coba?.mulai() }
            }
        }
        HStack {
            Toggle("Efek suara mesin (dipanggil, pindah layar, jawaban muncul)", isOn: $efek)
            if efek {
                Toggle("Kicau burung", isOn: $burung)
                Slider(value: $volume, in: 0.1...1).frame(maxWidth: 160)
                Button("Coba") { Bunyi.panggil.main(paksa: true) }
            }
        }
    }
}

struct VoicePage: View {
    @AppStorage(HologramLuar.kunci) private var luar = true
    @ObservedObject var va = VoiceAssistant.shared

    var body: some View {
        PageScroll("Asisten Suara", subtitle: "Bilang “Hai Jaga”, tepuk tangan 2×, atau tekan \(VoiceHotKey.label), lalu bicara. Contoh: “geser gym besok ke jam 5 sore”, “catat ngopi 25 ribu”, “buka website udang”, “buka folder Downloads”, “ganti warna tombol di Jaga Kasir”.") {
            Card {
                VStack(spacing: 14) {
                    Button { va.toggle() } label: {
                        ZStack {
                            BolaJarvis().frame(width: 240, height: 240).background(PenandaBola()).allowsHitTesting(false)
                            if va.phase == .idle {
                                Image(systemName: micIcon).font(.jaga(size: 30, weight: .semibold)).foregroundColor(.white.opacity(0.9))
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(va.phase == .working)

                    Text(statusText).font(Font.j(.title3).weight(.semibold))
                    if !va.liveText.isEmpty {
                        Text("“\(va.liveText)”").foregroundColor(.redup).multilineTextAlignment(.center)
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
                        Text(e).font(Font.j(.caption)).foregroundColor(.neonPink).textSelection(.enabled)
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
                    Text(va.folder).foregroundColor(.redup).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("Pilih…") { pickFolder() }
                }
                Toggle("Mode senyap ala Jarvis: tidak menjawab dengan suara atau tulisan, cukup bola berdetak lalu dikerjakan", isOn: va.$silent)
                HStack {
                    Text("Sapaan saat dipanggil")
                    TextField("Halo Aim", text: va.$greeting).textFieldStyle(.roundedBorder)
                }
                if !va.silent {
                    Toggle("Bacakan jawaban dengan suara", isOn: va.$speakReplies)
                }
                Text(va.suaraOffline ? "Suara tanpa internet: bisa di Mac ini." : "Suara tanpa internet: belum bisa di Mac ini, pengenal bahasa Indonesia dari macOS butuh internet. Tanpa internet, ketik perintahnya di layar utama lalu tekan Enter; hasilnya sama.")
                    .font(Font.j(.caption)).foregroundColor(.redup)
                Toggle("Jawaban muncul melayang di atas aplikasi lain (tanpa membuka jendela Jagaku)", isOn: $luar)
                Toggle("Tetap mendengarkan setelah menjawab (lanjut bicara tanpa panggil “Hai Jaga” lagi)", isOn: va.$followUp)
                if va.followUp {
                    Picker("Lama mendengarkan setelah tugas selesai", selection: va.$tetapDetik) {
                        Text("30 detik").tag(30.0); Text("1 menit").tag(60.0); Text("3 menit").tag(180.0); Text("10 menit").tag(600.0)
                    }.frame(maxWidth: 420)
                }
                EfekSuaraRow()
                Toggle("Ucapkan sapaan dengan suara orang", isOn: va.$sapaSuara)
                HStack {
                    Toggle("Respons cepat", isOn: va.$cepat).help("Perintah yang sudah jelas langsung dikerjakan tanpa menunggu diam lama")
                    Text("Tunggu diam \(String(format: "%.1f", va.pauseSeconds)) detik sebelum dikirim").font(Font.j(.caption))
                    Slider(value: va.$pauseSeconds, in: 1.5...5, step: 0.5)
                }
                Picker("Bahasa balasan", selection: Binding(get: { va.replyLang }, set: { va.replyLang = $0; va.voiceID = ""; va.objectWillChange.send() })) {
                    Text("Bahasa Indonesia").tag("id")
                    Text("English").tag("en")
                    Text("Ikuti bahasaku").tag("auto")
                }
                .pickerStyle(.segmented)
                Text("Kamu tetap boleh bicara bahasa Indonesia. Kalau pilih English, Jagaku menjawab dan bersuara dalam bahasa Inggris.")
                    .font(Font.j(.caption)).foregroundColor(.redup)
                HStack {
                    Picker("Suara", selection: Binding(get: { va.currentVoice?.identifier ?? "" }, set: { va.voiceID = $0 })) {
                        ForEach(va.availableVoices, id: \.identifier) { v in
                            Text("\(v.name) · \(v.language) · \(VoiceAssistant.qualityLabel(v))").tag(v.identifier)
                        }
                    }
                    Button("Tes suara") { va.testVoice() }
                }
                HStack {
                    Text("Kecepatan").font(Font.j(.caption))
                    Slider(value: va.$voiceRate, in: 0.38...0.6)
                    Text("Nada").font(Font.j(.caption))
                    Slider(value: va.$voicePitch, in: 0.8...1.3)
                }
                Text("Biar lebih natural: buka Pengaturan Sistem › Aksesibilitas › Konten Lisan › Suara Sistem › Kelola Suara…, centang suara Bahasa Indonesia versi Enhanced/Premium (misalnya Damayanti), tunggu unduhan selesai, lalu pilih di sini. Tutup dan buka lagi halaman ini kalau suaranya belum muncul.")
                    .font(Font.j(.caption)).foregroundColor(.redup)
                Divider()
                Toggle("Boleh mengoperasikan Mac (buka/atur aplikasi, file, musik, volume, kalender…)", isOn: va.$macControl)
                Text("Asisten tidak akan menghapus file, mengirim pesan, atau membayar apa pun. Kalau macOS bertanya “Jagaku ingin mengontrol …”, klik OK.")
                    .font(Font.j(.caption)).foregroundColor(.redup)
                Toggle(isOn: Binding(get: { va.wakeEnabled }, set: { va.setWake($0); va.objectWillChange.send() })) {
                    Text("Panggil dengan suara: “Hai Jaga” / “Hey Jaga” / “Halo Jaga”") + Text(va.clapActive && va.wakeEnabled ? "  · aktif" : "").foregroundColor(.neonGreen)
                }
                Toggle(isOn: Binding(get: { va.clapEnabled }, set: { va.setClap($0) })) {
                    Text("Tepuk tangan 2× untuk membangunkan Jagaku") + Text(va.clapActive ? "  · aktif" : "").foregroundColor(.neonGreen)
                }
                Toggle(isOn: Binding(get: { PusatTangan.mode }, set: { PusatTangan.shared.aturMode($0); va.objectWillChange.send() })) {
                    Text("Mode tangan: bentuk jari, ayunan, dan genggaman lewat kamera")
                }
                if va.clapEnabled {
                    HStack {
                        Text("Kepekaan tepukan").font(Font.j(.caption))
                        Slider(value: va.$clapSensitivity, in: 0...1)
                    }
                    HStack(spacing: 8) {
                        Text("Mikrofon").font(Font.j(.caption))
                        BarMikrofon(ukur: va.pengukur, hidup: va.clapActive || va.phase == .listening)
                        Text(va.clapActive ? "mendengar" : "mati").font(Font.j(.caption)).foregroundColor(va.clapActive ? .neonGreen : .secondary)
                    }
                    Text("Bar hijau harus melonjak saat kamu tepuk. Kalau tidak bergerak sama sekali, cek izin Mikrofon untuk Jagaku.")
                        .font(Font.j(.caption)).foregroundColor(.redup)
                }
                Text("Perubahan website tidak pernah langsung terbit. Asisten membuka pratinjau dulu; bilang “acc” atau tekan Terbitkan untuk menerbitkan.")
                    .font(Font.j(.caption)).foregroundColor(.redup)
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
