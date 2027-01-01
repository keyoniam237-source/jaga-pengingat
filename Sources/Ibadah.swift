import AppKit
import AVFoundation
import Speech
import SwiftUI
import UniformTypeIdentifiers
import WebKit

// Sunnah harian, Al-Quran, dan rekam bacaan. Tampilannya ada di Resources/ibadah
// (jalan tanpa internet), bagian ini mengurus pengingat, penyimpanan, dan mikrofon.

// MARK: - Jadwal sunnah

struct SunnahSlot {
    let id: String
    let name: String
    let inti: String
    let date: Date
}

/// Hadis untuk widget desktop: kartu sunnah yang sedang berlaku sekarang (dari sunnah.json).
struct SunnahKartu: Decodable { let title: String; let inti: String; let text: String; let src: String; let hari: [Int]?; let ar: String?; let url: String?; var latin: String? = nil }
struct SunnahIsi: Decodable { let id: String; let n: String; let k: [SunnahKartu]; let hari: [Int]? }

enum SunnahHadis {
    static let semua: [String: SunnahIsi] = {
        guard let d = try? Data(contentsOf: IbadahCenter.folder.appendingPathComponent("sunnah.json")),
              let x = try? JSONDecoder().decode([SunnahIsi].self, from: d) else { return [:] }
        return Dictionary(x.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    }()

    /// Kegiatan sunnah yang sedang berlaku (ikut Jadwalku & waktu sholat) dan salah satu hadisnya, berganti tiap 3 menit.
    static func sekarang(_ now: Date, settings p: PrayerSettings) -> (slot: SunnahSlot, kartu: SunnahKartu)? {
        let slots = SunnahPlan.slots(for: now, settings: p)
        guard let first = slots.first else { return nil }
        let cal = Calendar.current
        func m(_ d: Date) -> Int { let c = cal.dateComponents([.hour, .minute], from: d); return (c.hour ?? 0) * 60 + (c.minute ?? 0) }
        let b = m(first.date)
        func rel(_ x: Int) -> Int { (((x - b) % 1440) + 1440) % 1440 }
        let n = rel(m(now))
        let slot = slots.last { rel(m($0.date)) <= n } ?? slots[slots.count - 1]
        let h = cal.component(.weekday, from: now) - 1          // 0 = Minggu, sama seperti getDay() di JS
        guard let isi = semua[slot.id] else { return nil }
        let k = isi.k.filter { $0.hari == nil || $0.hari!.contains(h) }
        guard !k.isEmpty else { return nil }
        return (slot, k[(m(now) / 3) % k.count])
    }
}

enum SunnahPlan {
    /// id, nama, kalimat pendek untuk banner, pengingat menyala dari awal
    static let info: [(id: String, name: String, inti: String, on: Bool)] = [
        ("bangun", "Bangun tidur", "Baca doa bangun tidur, usap wajah, lalu bersihkan mulut", true),
        ("mandi", "Masuk kamar mandi", "Baca doa masuk kamar mandi", false),
        ("wudu", "Wudu dan bersiwak", "Bersiwak, lalu baca syahadat setelah wudu", false),
        ("subuh", "Salat Subuh", "Dua rakaat sebelum Subuh, lalu berjamaah", false),
        ("masjid", "Masuk dan keluar masjid", "Baca doa masuk dan keluar masjid", false),
        ("pagi", "Zikir pagi", "Tasbih 100 kali dan sayyidul istigfar", true),
        ("olahraga", "Olahraga", "Jadi mukmin yang kuat", false),
        ("sarapan", "Sarapan", "Bismillah, tangan kanan, dan alhamdulillah setelahnya", false),
        ("pakaian", "Bersiap dan berpakaian", "Mulai dari kanan", false),
        ("keluar", "Keluar rumah", "Baca doa keluar rumah", true),
        ("kerja", "Mulai bekerja", "Makan dari hasil kerja sendiri", false),
        ("salam", "Bertemu orang", "Sebarkan salam", false),
        ("duha", "Waktu duha", "Salat Duha dua rakaat", true),
        ("jumat", "Salat Jumat", "Mandi, wangi, dan berangkat lebih awal", true),
        ("zuhur", "Salat Zuhur", "Salat sunnah rawatib", true),
        ("makan", "Makan siang dan minum", "Minum dengan tiga napas", false),
        ("siang", "Tidur siang", "Istirahat sebentar", false),
        ("asar", "Salat Asar", "Jaga salat Asar", false),
        ("pulang", "Pulang ke rumah", "Sebut nama Allah saat masuk", false),
        ("petang", "Zikir petang", "Tasbih 100 kali dan sayyidul istigfar", true),
        ("maghrib", "Salat Magrib", "Dua rakaat sebelum Magrib, lalu zikir", false),
        ("malam", "Menjelang malam", "Ajak anak masuk, tutup pintu, sebut nama Allah", false),
        ("isya", "Salat Isya", "Isya berjamaah dan witir", false),
        ("tidur", "Mau tidur", "Wudu, kibas tempat tidur, lalu baca doa sebelum tidur", true)
    ]

    /// Jadwal pribadi (menit sejak tengah malam): diatur di halaman Sunnah ("Jadwalku"),
    /// kalau kosong diambil dari alarm Jagaku berjudul "Bangun…", "Tidur…", "Mulai kerja…", "Pulang…".
    static func jadwalku(_ reminders: [Reminder]? = nil) -> [String: Int] {
        var g: [String: Int] = [:]
        for r in (reminders ?? Store.shared.config.reminders) where r.enabled {
            let t = r.title.lowercased(), m = r.hour * 60 + r.minute
            if g["bangun"] == nil, t.contains("bangun") { g["bangun"] = m }
            else if g["tidur"] == nil, t.contains("tidur"), !t.contains("siang") { g["tidur"] = m }
            else if g["kerja"] == nil, t.contains("mulai kerja") || t.contains("masuk kerja") || t.contains("kantor") { g["kerja"] = m }
            else if g["pulang"] == nil, t.contains("pulang") { g["pulang"] = m }
        }
        for (k, v) in (UserDefaults.standard.dictionary(forKey: "ibadah.jadwalku") as? [String: String]) ?? [:] {
            let p = v.split(whereSeparator: { $0 == "." || $0 == ":" }).compactMap { Int($0) }
            if p.count == 2 { g[k] = p[0] * 60 + p[1] }
        }
        return g
    }

    /// Kegiatan pada satu hari: mengikuti waktu sholat di kota pengguna dan jam bangun/tidur/kerja/pulangnya.
    static func slots(for day: Date, settings p: PrayerSettings) -> [SunnahSlot] {
        let t = Dictionary(PrayerCalculator(settings: p).times(for: day).map { ($0.0, $0.1) }, uniquingKeysWith: { a, _ in a })
        let cal = Calendar.current
        func mnt(_ n: PrayerName, _ def: Int) -> Int {
            guard let d = t[n] else { return def }
            let c = cal.dateComponents([.hour, .minute], from: d); return (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }
        let sb = mnt(.subuh, 290), tr = mnt(.terbit, 345), dz = mnt(.dzuhur, 715), asr = mnt(.ashar, 915), mg = mnt(.maghrib, 1080), isy = mnt(.isya, 1155)
        let g = jadwalku()
        let B = g["bangun"] ?? (sb - 20), T = g["tidur"] ?? (21 * 60 + 30), K = g["kerja"] ?? (8 * 60), P = g["pulang"] ?? (17 * 60)
        var w: [String: Int] = [:]
        w["bangun"] = B; w["mandi"] = B + 10; w["wudu"] = B + 15
        w["subuh"] = max(sb + 2, B + 20); w["masjid"] = w["subuh"]! + 5; w["pagi"] = max(w["subuh"]! + 25, w["masjid"]! + 10)
        w["keluar"] = K - 30; w["pakaian"] = K - 45; w["sarapan"] = K - 75
        w["olahraga"] = min(max(tr + 25, w["pagi"]! + 15), w["sarapan"]! - 30)
        w["kerja"] = K; w["salam"] = K + 15; w["duha"] = min(max(K + 60, tr + 60), dz - 30)
        w["zuhur"] = dz - 10; w["makan"] = dz + 35; w["siang"] = dz + 60
        w["asar"] = asr + 3; w["pulang"] = P; w["petang"] = mg - 30; w["maghrib"] = mg + 1; w["malam"] = mg + 5; w["isya"] = isy + 3; w["tidur"] = T
        if cal.component(.weekday, from: day) == 6 { w["jumat"] = dz - 50 }   // hari Jumat saja
        func tgl(_ m: Int) -> Date {
            let x = ((m % 1440) + 1440) % 1440
            return cal.date(bySettingHour: x / 60, minute: x % 60, second: 0, of: day) ?? day
        }
        // urut sepanjang hari sejak bangun (tidur lewat tengah malam tetap di akhir)
        let rel = { (m: Int) in (((m - B) % 1440) + 1440) % 1440 }
        return info.compactMap { i in w[i.id].map { (SunnahSlot(id: i.id, name: i.name, inti: i.inti, date: tgl($0)), rel($0)) } }
            .sorted { $0.1 < $1.1 }.map { $0.0 }
    }

    /// Cocokkan alarm buatan pengguna dengan kegiatannya, mis. "Bangun pagi" → bangun.
    static func match(_ title: String) -> String? {
        let s = title.lowercased()
        let aturan: [(String, [String])] = [
            ("bangun", ["bangun"]), ("siang", ["tidur siang"]), ("tidur", ["tidur"]), ("olahraga", ["olahraga", "gym", "lari pagi"]),
            ("sarapan", ["sarapan"]), ("makan", ["makan siang"]), ("duha", ["duha", "dhuha"]),
            ("pagi", ["zikir pagi", "dzikir pagi"]), ("petang", ["zikir petang", "dzikir petang", "zikir sore", "dzikir sore"]),
            ("keluar", ["berangkat"]), ("pulang", ["pulang"]), ("kerja", ["mulai kerja", "masuk kerja"])
        ]
        return aturan.first { $0.1.contains(where: { s.contains($0) }) }?.0
    }

    static func name(_ id: String) -> String { info.first { $0.id == id }?.name ?? "" }
    static func inti(_ id: String) -> String { info.first { $0.id == id }?.inti ?? "" }
}

// MARK: - Pusat Ibadah

final class IbadahCenter: NSObject {
    static let shared = IbadahCenter()

    private enum Kunci {
        static let bel = "ibadah.bel", quran = "ibadah.quran", lanjut = "ibadah.lanjut"
        static let beres = "ibadah.beres", ingatQuran = "ibadah.ingatQuran"
    }
    private let ud = UserDefaults.standard
    private var store: Store?
    private var timer: Timer?
    private var lastCheck = Date()
    /// judul, isi, simbol, tujuan ("sunnah:bangun" / "quran:lanjut")
    var onRemind: ((String, String, String, String) -> Void)?

    // MARK: Pengingat

    func start(store: Store) {
        self.store = store
        lastCheck = Date()
        let t = Timer(timeInterval: 5, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func bell(_ id: String) -> Bool {
        (ud.dictionary(forKey: Kunci.bel)?[id] as? Bool) ?? (SunnahPlan.info.first { $0.id == id }?.on ?? false)
    }
    private func setBell(_ id: String, _ on: Bool) {
        var d = ud.dictionary(forKey: Kunci.bel) ?? [:]
        d[id] = on
        ud.set(d, forKey: Kunci.bel)
    }
    private var ingatQuran: Bool { ud.object(forKey: Kunci.ingatQuran) as? Bool ?? true }
    var pengingatQuran: Bool { get { ingatQuran } set { ud.set(newValue, forKey: Kunci.ingatQuran) } }
    /// Mushaf di Ruang Baca baru menandai bacaan: samakan catatan di halaman lama
    func muatCatatanQuran() {
        guard siap, let s = Mushaf.catatan else { return }
        js("try { Object.assign(q, \(s)) } catch (e) {}")
    }

    struct Ingatan { let date: Date; let title: String; let detail: String; let symbol: String; let tujuan: String }

    /// Semua pengingat ibadah untuk satu hari.
    func reminders(for day: Date, config cfg: AppConfig) -> [Ingatan] {
        let p = cfg.prayer
        let ramadhan = p.ramadhanMode && Hijri.components(for: day, offset: p.hijriOffset).month == 9
        let wd = Calendar.current.component(.weekday, from: day)
        // kegiatan yang sudah punya alarm sendiri tidak diingatkan dua kali
        let punyaAlarm = Set(cfg.reminders.filter { $0.enabled && $0.days.contains(wd) }.compactMap { SunnahPlan.match($0.title) })
        var out: [Ingatan] = SunnahPlan.slots(for: day, settings: p)
            .filter { bell($0.id) && !punyaAlarm.contains($0.id) && !(ramadhan && ["sarapan", "makan"].contains($0.id)) }
            .map { Ingatan(date: $0.date, title: "Sunnah: \($0.name)", detail: $0.inti, symbol: "sparkles", tujuan: "sunnah:\($0.id)") }
        if ingatQuran {
            let lanjut = ud.string(forKey: Kunci.lanjut) ?? "Al-Fatihah 1"
            for (n, t) in PrayerCalculator(settings: p).times(for: day) where n != .terbit {
                out.append(Ingatan(date: t.addingTimeInterval(20 * 60), title: "Baca Quran satu halaman",
                                   detail: "Setelah \(n.rawValue), lanjut dari \(lanjut)", symbol: "book", tujuan: "quran:lanjut"))
            }
        }
        return out.sorted { $0.date < $1.date }
    }

    private static func hariIni() -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"      // sama dengan format di app.js
    }

    private func tick() {
        guard let cfg = store?.config else { return }
        let now = Date()
        defer { lastCheck = now }
        for r in reminders(for: now, config: cfg)
        where r.date > lastCheck && r.date <= now && now.timeIntervalSince(r.date) < 180 {
            if r.tujuan == "quran:lanjut" && ud.string(forKey: Kunci.beres) == Self.hariIni() { continue }
            if recorder != nil { continue }       // jangan ganggu saat merekam
            onRemind?(r.title, r.detail, r.symbol, r.tujuan)
        }
    }

    // MARK: Tampilan

    private var web: WKWebView?
    private var siap = false
    private var antre: (tab: String, id: String?)?
    private var pesan: (tab: String, id: String)?

    /// Dipanggil sebelum pindah halaman; `show` berikutnya membuka bagian yang dimaksud.
    func request(_ tujuan: String) {
        let p = tujuan.split(separator: ":").map(String.init)
        guard p.count == 2 else { return }
        pesan = (p[0], p[1])
    }

    func view() -> WKWebView {
        if let w = web { return w }
        let c = WKWebViewConfiguration()
        c.setURLSchemeHandler(self, forURLScheme: "jagaku")
        c.mediaTypesRequiringUserActionForPlayback = []
        c.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "jagaku")
        c.userContentController.addUserScript(WKUserScript(source: "window.JAGAKU_MULAI = \(Self.json(mulai()));",
                                                           injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let w = WKWebView(frame: NSRect(x: 0, y: 0, width: 840, height: 700), configuration: c)
        w.navigationDelegate = self
        w.uiDelegate = self
        w.setValue(false, forKey: "drawsBackground")
        w.load(URLRequest(url: URL(string: "jagaku://app/index.html")!))
        web = w
        return w
    }

    func show(_ tab: String) {
        var id: String?
        if let p = pesan, p.tab == tab { id = p.id; pesan = nil }
        guard siap else { antre = (tab, id ?? antre?.id); return }
        js("Jagaku.segarkan(\(Self.json(segar()))); Jagaku.tampil(\(Self.json([tab]))[0], \(id.map { Self.json([$0]) + "[0]" } ?? "undefined"))")
    }

    private func js(_ s: String) { web?.evaluateJavaScript(s, completionHandler: nil) }

    private static func json(_ o: Any) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: o), let s = String(data: d, encoding: .utf8) else { return "null" }
        return s
    }

    private func segar() -> [String: Any] {
        let p = store?.config.prayer ?? Store.shared.config.prayer
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH.mm"
        var waktu: [String: String] = [:]
        for s in SunnahPlan.slots(for: Date(), settings: p) { waktu[s.id] = f.string(from: s.date) }
        var bel: [String: Bool] = [:]
        for i in SunnahPlan.info { bel[i.id] = bell(i.id) }
        var sholat: [String: String] = [:]
        for (n, d) in PrayerCalculator(settings: p).times(for: Date()) { sholat[n.rawValue] = f.string(from: d) }
        let jk = (ud.dictionary(forKey: "ibadah.jadwalku") as? [String: String]) ?? [:]
        return ["waktu": waktu, "bel": bel, "tema": JagaTheme.jarvis ? "jarvis" : "", "sholat": sholat, "kota": p.city, "jadwalku": jk]
    }

    private func mulai() -> [String: Any] {
        var o = segar()
        o["ingatQuran"] = ingatQuran
        if let s = ud.string(forKey: Kunci.quran), let d = s.data(using: .utf8),
           let q = try? JSONSerialization.jsonObject(with: d) { o["quran"] = q }
        return o
    }

    // MARK: Berkas di dalam aplikasi

    static var folder: URL {
        if let d = WidgetAssets.directory { return URL(fileURLWithPath: d + "/ibadah") }     // pratinjau CI
        return (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appendingPathComponent("ibadah")
    }

    // MARK: Rekam

    private var recorder: AVAudioRecorder?
    private var levelTimer: Timer?
    private var mentah: URL { FileManager.default.temporaryDirectory.appendingPathComponent("jagaku-rekaman.m4a") }
    private var wavSementara: URL { FileManager.default.temporaryDirectory.appendingPathComponent("jagaku-hasil.wav") }
    private var penulis: FileHandle?
    private var hasilTerakhir: URL?

    private func mulaiRekam(_ balas: @escaping (Any?, String?) -> Void) {
        AVCaptureDevice.requestAccess(for: .audio) { ok in
            DispatchQueue.main.async {
                guard ok else {
                    balas(["ok": false, "galat": "Izinkan Mikrofon untuk Jagaku di Pengaturan Sistem, Privasi dan Keamanan."], nil)
                    return
                }
                VoiceAssistant.shared.pause(true)        // "Hai Jaga" & tepuk tangan istirahat dulu
                try? FileManager.default.removeItem(at: self.mentah)
                let set: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100,
                                          AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 160_000]
                guard let r = try? AVAudioRecorder(url: self.mentah, settings: set) else { return self.gagalRekam(balas) }
                r.isMeteringEnabled = true
                guard r.record() else { return self.gagalRekam(balas) }
                self.recorder = r
                let t = Timer(timeInterval: 0.08, repeats: true) { [weak self] _ in
                    guard let self = self, let r = self.recorder else { return }
                    r.updateMeters()
                    let v = max(0, min(1, (Double(r.averagePower(forChannel: 0)) + 50) / 50))
                    self.js("Jagaku.level(\(String(format: "%.2f", v)))")
                }
                RunLoop.main.add(t, forMode: .common)
                self.levelTimer = t
                balas(["ok": true], nil)
            }
        }
    }

    private func gagalRekam(_ balas: (Any?, String?) -> Void) {
        VoiceAssistant.shared.pause(false)
        balas(["ok": false, "galat": "Mikrofon tidak bisa dipakai. Cek Pengaturan Sistem, Suara, Masukan."], nil)
    }

    private func selesaiRekam() -> [String: Any] {
        levelTimer?.invalidate(); levelTimer = nil
        guard let r = recorder else { return ["galat": "Belum ada rekaman."] }
        r.stop()
        recorder = nil
        VoiceAssistant.shared.pause(false)
        return ["url": "jagaku://app/rekaman.m4a?\(Int(Date().timeIntervalSince1970))"]
    }

    private func tulisPotongan(awal: Bool, isi: String) -> Bool {
        guard let d = Data(base64Encoded: isi) else { return false }
        if awal {
            try? penulis?.close()
            FileManager.default.createFile(atPath: wavSementara.path, contents: nil)
            penulis = try? FileHandle(forWritingTo: wavSementara)
        }
        guard let h = penulis else { return false }
        do { try h.write(contentsOf: d); return true } catch { return false }
    }

    /// Ubah hasil menjadi m4a di folder Musik › Jagaku.
    private func simpanRekaman(_ balas: @escaping (Any?, String?) -> Void) {
        try? penulis?.close(); penulis = nil
        let fm = FileManager.default
        let dir = (fm.urls(for: .musicDirectory, in: .userDomainMask).first ?? fm.homeDirectoryForCurrentUser).appendingPathComponent("Jagaku")
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        let tujuan = dir.appendingPathComponent("Bacaan Quran \(f.string(from: Date())).m4a")
        guard let ex = AVAssetExportSession(asset: AVURLAsset(url: wavSementara), presetName: AVAssetExportPresetAppleM4A) else {
            balas(["galat": "gagal"], nil); return
        }
        ex.outputURL = tujuan
        ex.outputFileType = .m4a
        ex.exportAsynchronously {
            DispatchQueue.main.async {
                try? fm.removeItem(at: self.wavSementara)
                if ex.status == .completed {
                    self.hasilTerakhir = tujuan
                    balas(["nama": tujuan.lastPathComponent], nil)
                } else {
                    balas(["galat": ex.error?.localizedDescription ?? "gagal"], nil)
                }
            }
        }
    }
}

extension IbadahCenter: WKScriptMessageHandlerWithReply {
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage,
                               replyHandler balas: @escaping (Any?, String?) -> Void) {
        guard let o = m.body as? [String: Any], let aksi = o["aksi"] as? String else { balas(NSNull(), nil); return }
        switch aksi {
        case "bel":
            if let id = o["id"] as? String, let on = o["on"] as? Bool { setBell(id, on) }
        case "jadwalku":
            var jk: [String: String] = [:]
            for (k, v) in (o["jadwal"] as? [String: Any]) ?? [:] { if let s = v as? String, !s.isEmpty { jk[k] = s } }
            ud.set(jk, forKey: "ibadah.jadwalku")
            balas(segar(), nil); return
        case "ingatQuran":
            if let on = o["on"] as? Bool { ud.set(on, forKey: Kunci.ingatQuran) }
        case "quran":
            if let s = o["data"] as? String { ud.set(s, forKey: Kunci.quran) }
            if let s = o["lanjut"] as? String { ud.set(s, forKey: Kunci.lanjut) }
            if let s = o["beres"] as? String { ud.set(s, forKey: Kunci.beres) }
        case "tautan":
            if let s = o["url"] as? String, s.hasPrefix("https://sunnah.com/") { openURL(s) }
        case "simakMulai": SimakSuara.shared.mulai(balas: balas, kirim: { [weak self] t, f in
                self?.js("window.Jagaku.simakDengar && Jagaku.simakDengar(\(Self.json([t]))[0], \(f))") }); return
        case "simakStop": SimakSuara.shared.stop()
        case "rekamMulai": mulaiRekam(balas); return
        case "rekamSelesai": balas(selesaiRekam(), nil); return
        case "potong":
            balas(tulisPotongan(awal: o["awal"] as? Bool ?? false, isi: o["isi"] as? String ?? ""), nil); return
        case "simpanRekaman": simpanRekaman(balas); return
        case "finder":
            if let u = hasilTerakhir { NSWorkspace.shared.activateFileViewerSelecting([u]) }
        default: break
        }
        balas(true, nil)
    }
}

extension IbadahCenter: WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        let nama = url.lastPathComponent
        let berkas = nama == "rekaman.m4a" ? mentah : Self.folder.appendingPathComponent(nama)
        guard let d = try? Data(contentsOf: berkas) else {
            task.didFailWithError(URLError(.fileDoesNotExist)); return
        }
        let jenis = ["html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8", "css": "text/css; charset=utf-8",
                     "json": "application/json; charset=utf-8", "woff2": "font/woff2", "m4a": "audio/mp4"][berkas.pathExtension] ?? "application/octet-stream"
        let r = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                headerFields: ["Content-Type": jenis, "Content-Length": "\(d.count)", "Cache-Control": "no-store"])!
        task.didReceive(r)
        task.didReceive(d)
        task.didFinish()
    }
    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

extension IbadahCenter: WKNavigationDelegate, WKUIDelegate {
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        siap = true
        if let a = antre { antre = nil; if let id = a.id { pesan = (a.tab, id) }; show(a.tab) }
    }
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { siap = false; w.reload() }
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(a.request.url?.scheme == "jagaku" ? .allow : .cancel)
    }
    func webView(_ w: WKWebView, runOpenPanelWith p: WKOpenPanelParameters, initiatedByFrame f: WKFrameInfo,
                 completionHandler: @escaping ([URL]?) -> Void) {
        let o = NSOpenPanel()
        o.allowedContentTypes = [.audio]
        o.prompt = "Pilih"
        completionHandler(o.runModal() == .OK ? o.urls : nil)
    }
}

// MARK: - Halaman di jendela utama

struct IbadahPage: NSViewRepresentable {
    let tab: String

    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        pasang(v)
        return v
    }
    func updateNSView(_ v: NSView, context: Context) {}

    private func pasang(_ v: NSView) {
        let w = IbadahCenter.shared.view()
        w.removeFromSuperview()
        w.frame = v.bounds
        w.autoresizingMask = [.width, .height]
        v.addSubview(w)
        IbadahCenter.shared.show(tab)
        DispatchQueue.main.async { w.window?.makeFirstResponder(w) }     // panah kiri/kanan langsung jalan
    }
}


/// Mendengarkan bacaan Arab (ar-SA) di Mac untuk mode Simak hafalan.
final class SimakSuara {
    static let shared = SimakSuara()
    private var mesin = AVAudioEngine()
    private var tugas: SFSpeechRecognitionTask?
    private var minta: SFSpeechAudioBufferRecognitionRequest?
    private let pengenal = SFSpeechRecognizer(locale: Locale(identifier: "ar-SA"))
    private var jalan = false
    private var kirim: ((String, Bool) -> Void)?

    func mulai(balas: @escaping (Any?, String?) -> Void, kirim: @escaping (String, Bool) -> Void) {
        self.kirim = kirim
        _ = Jaringan.shared
        SFSpeechRecognizer.requestAuthorization { st in
            AVCaptureDevice.requestAccess(for: .audio) { mic in
                DispatchQueue.main.async {
                    guard st == .authorized, mic else {
                        balas(["ok": false, "galat": "Izinkan Mikrofon dan Pengenalan Ucapan untuk Jagaku di Pengaturan Sistem, Privasi dan Keamanan."], nil); return
                    }
                    if !Jaringan.shared.online, self.pengenal?.supportsOnDeviceRecognition != true {
                        balas(["ok": false, "galat": "Tidak ada internet, dan Mac ini belum bisa mengenali bacaan Arab sendiri. Simak hafalan butuh internet."], nil); return
                    }
                    guard let p = self.pengenal, p.isAvailable else {
                        balas(["ok": false, "galat": "Pengenal bacaan Arab belum tersedia di Mac ini. Cek koneksi internet, lalu coba lagi."], nil); return
                    }
                    VoiceAssistant.shared.pause(true)
                    self.jalan = true
                    let m = AVAudioEngine()
                    self.mesin = m
                    var nyala = false
                    let lempar = JagaCoba {
                        guard m.inputNode.inputFormat(forBus: 0).sampleRate > 0 else { return }
                        m.inputNode.installTap(onBus: 0, bufferSize: 1024, format: nil) { [weak self] b, _ in self?.minta?.append(b) }
                        m.prepare()
                        nyala = (try? m.start()) != nil
                    }
                    if lempar != nil || !nyala {
                        self.jalan = false; VoiceAssistant.shared.pause(false)
                        balas(["ok": false, "galat": "Mikrofon tidak bisa dibuka."], nil); return
                    }
                    self.sesiBaru()
                    balas(["ok": true], nil)
                }
            }
        }
    }

    private func sesiBaru() {
        guard jalan, let p = pengenal else { return }
        tugas?.cancel()
        let r = SFSpeechAudioBufferRecognitionRequest()
        r.shouldReportPartialResults = true
        if #available(macOS 13.0, *) { r.addsPunctuation = false }
        if !Jaringan.shared.online && p.supportsOnDeviceRecognition { r.requiresOnDeviceRecognition = true }
        minta = r
        tugas = p.recognitionTask(with: r) { [weak self] hasil, galat in
            guard let self = self else { return }
            DispatchQueue.main.async {
                if let h = hasil { self.kirim?(h.bestTranscription.formattedString, h.isFinal) }
                if galat != nil || hasil?.isFinal == true {
                    if self.jalan { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { self.sesiBaru() } }
                }
            }
        }
        // batas satu sesi sekitar 1 menit: ganti sesi sebelum habis
        let t = tugas
        DispatchQueue.main.asyncAfter(deadline: .now() + 50) { [weak self] in
            if let self = self, self.jalan, self.tugas === t { self.minta?.endAudio() }
        }
    }

    func stop() {
        guard jalan else { return }
        jalan = false
        let m = mesin
        _ = JagaCoba { m.inputNode.removeTap(onBus: 0); m.stop() }
        minta?.endAudio(); tugas?.cancel(); tugas = nil; minta = nil
        VoiceAssistant.shared.pause(false)
    }
}
