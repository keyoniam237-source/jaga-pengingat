import AppKit
import Speech
import AVFoundation

// MARK: - Pendengar: satu mikrofon untuk "Hai Jaga", perintah, lanjutan percakapan, dan tepuk tangan
// Mikrofon dipantau di Mac ini saja. Pengenal ucapan baru dijalankan saat ada orang bicara
// (termasuk 1,2 detik sebelumnya, jadi kata pertama tidak terpotong), lalu berhenti saat hening.
// Dengan begitu pendengar bisa siaga seharian tanpa kena batas pemakaian dari Apple.

final class ClapDetector {
    enum Mode { case tunggu      // menunggu "Hai Jaga"
                case perintah    // "Hai Jaga" sudah terdengar, sisa ucapan ini adalah perintah
                case bebas }     // ucapan apa pun dianggap perintah (diklik, atau lanjutan percakapan)

    var onDoubleClap: (() -> Void)?
    /// "Hai Jaga" terdengar, beserta kata yang menyusul. false = abaikan.
    var onWakeWord: ((String) -> Bool)?
    /// Teks perintah sejauh ini; true = ucapannya sudah selesai.
    var onPerintah: ((String, Bool) -> Void)?
    var onAktif: ((Bool) -> Void)?
    var onLevel: ((Float) -> Void)?
    var clapOn = true
    var wakeOn = false
    /// 0 = kurang peka, 1 = sangat peka (tepukan)
    var sensitivity: Double = 0.5
    /// Ucapan terakhir di mode bebas diawali "Hai Jaga"
    private(set) var denganPanggilan = false
    private(set) var mode = Mode.tunggu

    static let wakePattern = #"(^|\s)((hai|hay|hey|hei|halo|hallo|hello|hi|oke|ok|okay|ayo)\s*,?\s*(jaga|jagaku|jagak|jagga|jagah|jogja|jagal|jagat|jaka|jaja|zaga|chaga|yaga|jagat|raga|jagain)|(hai|hei|hey|halo|hi)jaga(ku)?)(\s|$|\.|,|!|\?)"#

    /// Kata-kata setelah "Hai Jaga" yang terakhir, atau nil kalau tidak ada panggilan.
    static func setelahPanggilan(_ t: String) -> String? {
        var akhir: String.Index?, dari = t.startIndex
        while dari < t.endIndex, let r = t.range(of: wakePattern, options: [.regularExpression, .caseInsensitive], range: dari..<t.endIndex) {
            akhir = r.upperBound
            dari = r.upperBound > dari ? r.upperBound : t.index(after: dari)
        }
        return akhir.map { String(t[$0...]).trimmingCharacters(in: CharacterSet(charactersIn: " ,.!?")) }
    }

    // MARK: Mesin audio

    private var engine: AVAudioEngine?
    private var mauHidup = false
    private var pengamat: [NSObjectProtocol] = []

    @discardableResult
    func start() -> Bool {
        mauHidup = true
        pasangPengamat()
        if engine != nil { if !wakeOn { hentikanPengenal() }; return true }
        let e = AVAudioEngine()
        var jalan = false
        let lempar = JagaCoba {
            let input = e.inputNode
            guard input.inputFormat(forBus: 0).sampleRate > 0 else { return }
            input.installTap(onBus: 0, bufferSize: 1024, format: nil) { [weak self] buf, _ in self?.terima(buf) }
            e.prepare()
            jalan = (try? e.start()) != nil
        }
        guard lempar == nil, jalan else {
            Diagnosa.catat("mikrofon gagal: \(lempar ?? "tidak bisa dimulai")")
            _ = JagaCoba { e.inputNode.removeTap(onBus: 0); e.stop() }
            cobaLagi(2); return false
        }
        engine = e
        Diagnosa.catat("mikrofon siaga")
        return true
    }

    func stop() { mauHidup = false; matikan() }

    private func matikan() {
        hentikanPengenal()
        kunci.lock(); cincin.removeAll(); kunci.unlock()
        guard let e = engine else { return }
        engine = nil
        _ = JagaCoba { e.inputNode.removeTap(onBus: 0); e.stop() }
    }

    /// Mikrofon diganti, headset dicabut, atau Mac baru bangun tidur: mesin audio berhenti diam-diam, jadi nyalakan lagi.
    private func pasangPengamat() {
        guard pengamat.isEmpty else { return }
        let pulih: (Notification) -> Void = { [weak self] n in
            guard let self = self, self.mauHidup else { return }
            if n.name == .AVAudioEngineConfigurationChange, (n.object as? AVAudioEngine) !== self.engine { return }
            Diagnosa.catat("mikrofon berganti, dinyalakan ulang")
            self.matikan()
            self.cobaLagi(0.5)
        }
        pengamat = [NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main, using: pulih),
                    NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: pulih)]
        // penjaga: kalau 6 detik tidak ada suara masuk sama sekali, mesinnya macet
        let t = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            guard let self = self, self.mauHidup, self.engine != nil else { return }
            self.kunci.lock(); let lama = Date().timeIntervalSince1970 - self.bufTerakhir; self.kunci.unlock()
            if lama > 6 { Diagnosa.catat("mikrofon macet, dinyalakan ulang"); self.matikan(); self.cobaLagi(0.3) }
        }
        RunLoop.main.add(t, forMode: .common)
    }
    private func cobaLagi(_ s: TimeInterval) {
        kunci.lock(); bufTerakhir = Date().timeIntervalSince1970 + 5; kunci.unlock()
        DispatchQueue.main.asyncAfter(deadline: .now() + s) { [weak self] in
            guard let self = self, self.mauHidup, self.engine == nil else { return }
            self.onAktif?(self.start())
        }
    }

    // MARK: Pengenal ucapan

    private let pengenal = SFSpeechRecognizer(locale: Locale(identifier: "id-ID"))
    private var tugas: SFSpeechRecognitionTask?
    private var generasi = 0
    private var sambung = PenyambungUcapan()
    private var teks = ""
    private var mulaiPada: TimeInterval = 0

    // dipakai bersama utas audio, selalu di dalam kunci
    private let kunci = NSLock()
    private var minta: SFSpeechAudioBufferRecognitionRequest?
    private var cincin: [AVAudioPCMBuffer] = []
    private var bufTerakhir: TimeInterval = Date().timeIntervalSince1970 + 5
    private var suaraTerakhir: TimeInterval = 0
    private var sedangMulai = false

    /// Berapa lama sudah hening di mikrofon
    var heningSejak: TimeInterval { kunci.lock(); defer { kunci.unlock() }; return Date().timeIntervalSince1970 - suaraTerakhir }

    func tungguPanggilan() { mode = .tunggu; hentikanPengenal() }
    /// Dengarkan apa pun. Ucapan yang sedang berjalan dibuang supaya teks lama tidak terbawa.
    func dengarBebas() { mode = .bebas; denganPanggilan = false; hentikanPengenal() }

    private func hentikanPengenal() {
        generasi += 1
        kunci.lock(); let r = minta; minta = nil; sedangMulai = false; kunci.unlock()
        r?.endAudio()
        tugas?.cancel(); tugas = nil
        teks = ""
    }

    private func mulaiPengenal() {
        guard engine != nil, wakeOn, let rec = pengenal, rec.isAvailable, SFSpeechRecognizer.authorizationStatus() == .authorized else {
            kunci.lock(); sedangMulai = false; kunci.unlock(); return
        }
        tugas?.cancel()
        generasi += 1
        let gen = generasi
        sambung = PenyambungUcapan(); teks = ""
        mulaiPada = Date().timeIntervalSince1970
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        if #available(macOS 13.0, *) { req.addsPunctuation = false }
        if rec.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
        req.contextualStrings = AppCommand.kosakata()
        kunci.lock()
        for b in cincin { req.append(b) }   // termasuk suara sesaat sebelum terdeteksi
        cincin.removeAll()
        minta = req; sedangMulai = false
        kunci.unlock()
        tugas = rec.recognitionTask(with: req) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self = self, gen == self.generasi else { return }   // hasil dari ucapan lama diabaikan
                if let r = result {
                    self.teks = self.sambung.terima(r.bestTranscription.formattedString)
                    self.hasil(self.teks, r.isFinal)
                } else if error != nil {
                    self.hasil(self.teks, true)
                }
            }
        }
    }

    private func hasil(_ t: String, _ selesai: Bool) {
        let gen = generasi
        // alarm sedang berbunyi: "stop" saja sudah cukup
        if AppCommand.sedangBunyi(), mode == .tunggu, AppCommand.mintaDiam(t) {
            Diagnosa.catat("alarm dimatikan dengan suara"); AppCommand.diamkan(); hentikanPengenal(); return
        }
        switch mode {
        case .tunggu:
            if let sisa = Self.setelahPanggilan(t) {
                mode = .perintah
                if onWakeWord?(sisa) != true { mode = .tunggu; hentikanPengenal(); return }
                if selesai { onPerintah?(sisa, true) }
            }
        case .perintah: onPerintah?(Self.setelahPanggilan(t) ?? "", selesai)
        case .bebas:
            let p = Self.setelahPanggilan(t)
            if p != nil { denganPanggilan = true }
            if !t.isEmpty { onPerintah?(p ?? t, selesai) }
        }
        if selesai, gen == generasi { hentikanPengenal() }
    }

    /// Hening: tutup ucapan supaya hasil akhirnya cepat keluar.
    private func tutupUcapan() {
        kunci.lock(); let r = minta; minta = nil; kunci.unlock()
        guard let q = r else { return }
        q.endAudio()
        let gen = generasi
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in   // hasil akhir tidak kunjung datang
            guard let self = self, gen == self.generasi else { return }
            self.hasil(self.teks, true)
        }
    }

    // MARK: Utas audio

    private var derau: Float = 0.004
    private var berturut = 0
    private var ramaiSejak: TimeInterval = 0

    private func terima(_ buf: AVAudioPCMBuffer) {
        analyze(buf)
        guard let ch = buf.floatChannelData?[0], buf.frameLength > 0 else { return }
        let n = Int(buf.frameLength)
        var sq: Float = 0
        for k in 0..<n { sq += ch[k] * ch[k] }
        let rms = (sq / Float(n)).squareRoot(), now = Date().timeIntervalSince1970
        let bicara = rms > max(0.0022, derau * 2.2)
        if bicara {
            berturut += 1
            if ramaiSejak == 0 { ramaiSejak = now }
            if now - ramaiSejak > 6 { derau = derau * 0.99 + rms * 0.01 }   // musik atau kipas: lama-lama dianggap latar
        } else {
            berturut = 0; ramaiSejak = 0
            derau = max(0.0004, derau * 0.97 + rms * 0.03)
        }
        kunci.lock()
        bufTerakhir = now
        if bicara { suaraTerakhir = now }
        var mulai = false, tutup = false
        if let r = minta {
            r.append(buf)
            tutup = now - suaraTerakhir > 1.3 || now - mulaiPada > 50   // Apple membatasi ±1 menit per ucapan
        } else {
            cincin.append(buf)
            var lama = cincin.reduce(0.0) { $0 + Double($1.frameLength) / $1.format.sampleRate }
            while lama > 1.2, cincin.count > 1 { lama -= Double(cincin[0].frameLength) / cincin[0].format.sampleRate; cincin.removeFirst() }
            if berturut >= 3, wakeOn, !sedangMulai { sedangMulai = true; mulai = true }
        }
        kunci.unlock()
        if mulai { DispatchQueue.main.async { self.mulaiPengenal() } }
        if tutup { DispatchQueue.main.async { self.tutupUcapan() } }
    }

    // MARK: Tepuk tangan dua kali

    private var lastClap: TimeInterval = 0
    private var lastLoud: TimeInterval = 0
    private var cooldownUntil: TimeInterval = 0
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

