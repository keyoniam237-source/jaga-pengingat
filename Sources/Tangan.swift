import SwiftUI
import AppKit
import AVFoundation
import Vision

// MARK: - Kendali tangan: kamera Mac membaca bentuk jari dan ayunan tangan
// Gambar kamera dibaca langsung di Mac ini lalu dibuang. Tidak ada yang direkam, disimpan, atau dikirim.

// MARK: Mengenali bentuk tangan (murni hitungan, bisa diuji tanpa kamera)

/// 21 titik satu tangan dalam satuan tinggi gambar; x sudah dicerminkan (kanan gambar = kanan pemakai), y ke atas
struct Tangan {
    /// urutan: pergelangan, lalu jempol, telunjuk, tengah, manis, kelingking; tiap jari 4 titik dari pangkal ke ujung
    var t: [CGPoint]
    func p(_ jari: Int, _ ruas: Int) -> CGPoint { t[1 + jari * 4 + ruas] }
    var pusat: CGPoint { let a = [t[0], p(1, 0), p(4, 0)]; return CGPoint(x: a.map(\.x).reduce(0, +) / 3, y: a.map(\.y).reduce(0, +) / 3) }
    var telapak: CGFloat { max(0.001, Tangan.jarak(t[0], p(2, 0))) }
    static func jarak(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    /// Jari yang terbuka: [jempol, telunjuk, tengah, manis, kelingking]. Batas-batasnya disetel dari foto tangan asli banyak orang.
    var terbuka: [Bool] {
        var o = [Bool](repeating: false, count: 5)
        for j in 1...4 { o[j] = Tangan.jarak(p(j, 3), t[0]) > Tangan.jarak(p(j, 1), t[0]) * 1.12 && Tangan.lurus(p(j, 0), p(j, 1), p(j, 3)) > 0.72 }
        o[0] = jauhJempol > 0.62 && Tangan.jarak(p(0, 3), p(4, 0)) > Tangan.jarak(p(0, 2), p(4, 0))
        return o
    }
    /// Jarak ujung jempol ke pangkal jari tengah, dalam ukuran telapak: melipat < 0,55, terbuka > 0,7
    private var jauhJempol: CGFloat { Tangan.jarak(p(0, 3), p(2, 0)) / telapak }
    /// Seberapa rapat keempat jari melipat: kepalan asli sekitar 0,6, tangan santai sekitar 1
    private var lipatan: CGFloat { (1...4).map { Tangan.jarak(p($0, 3), t[0]) / max(0.0001, Tangan.jarak(p($0, 1), t[0])) }.reduce(0, +) / 4 }
    /// 1 = lurus, 0 = siku
    static func lurus(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> CGFloat {
        let u = CGPoint(x: b.x - a.x, y: b.y - a.y), v = CGPoint(x: c.x - b.x, y: c.y - b.y), d = hypot(u.x, u.y) * hypot(v.x, v.y)
        return d < 1e-6 ? 0 : (u.x * v.x + u.y * v.y) / d
    }
    var bentuk: Isyarat? {
        let b = terbuka, n = b.dropFirst().filter { $0 }.count
        if Tangan.jarak(p(0, 3), p(1, 3)) < telapak * 0.34, b[2], b[3], b[4] { return .oke }
        if n == 0 {
            guard lipatan < 0.88 else { return nil }
            if jauhJempol < 0.85 { return .kepal }
            let d = CGPoint(x: p(0, 3).x - p(0, 1).x, y: p(0, 3).y - p(0, 1).y)
            return abs(d.y) < abs(d.x) * 0.9 ? nil : d.y > 0 ? .jempol : .jempolBawah
        }
        if b[1], b[4], !b[2], !b[3] { return .metal }
        switch n {
        case 1: return b[1] ? .satu : b[4] && jauhJempol > 0.5 ? .telepon : nil
        case 2: return b[1] && b[2] ? (b[0] ? .tiga : .dua) : nil
        case 3: return .tiga
        default: return b[0] ? .lima : .empat
        }
    }
}

enum Isyarat: String, CaseIterable {
    case satu, dua, tiga, empat, lima, sepuluh, oke, jempol, jempolBawah, metal, telepon, kepal
    var nama: String {
        switch self {
        case .satu: return "1 jari"; case .dua: return "2 jari"; case .tiga: return "3 jari"; case .empat: return "4 jari"; case .lima: return "5 jari"; case .sepuluh: return "10 jari"
        case .oke: return "Oke"; case .jempol: return "Jempol ke atas"; case .jempolBawah: return "Jempol ke bawah"; case .metal: return "Metal"; case .telepon: return "Telepon"; case .kepal: return "Mengepal"
        }
    }
    var lambang: String {
        switch self {
        case .satu: return "☝️"; case .dua: return "✌️"; case .tiga: return "3"; case .empat: return "4"; case .lima: return "🖐️"; case .sepuluh: return "10"
        case .oke: return "👌"; case .jempol: return "👍"; case .jempolBawah: return "👎"; case .metal: return "🤘"; case .telepon: return "🤙"; case .kepal: return "✊"
        }
    }
    /// Perintah bawaan; kosong = tidak melakukan apa-apa
    var bawaan: String {
        switch self {
        case .satu: return "jadwal hari ini"; case .dua: return "cek tugas"; case .tiga: return "musik"; case .empat: return "cuaca hari ini"; case .lima: return ""; case .sepuluh: return "cek semua isi jagaku"
        case .oke: return "dengarkan"; case .jempol: return "volume naik"; case .jempolBawah: return "volume turun"; case .metal: return "kapan ramadhan"; case .telepon: return "layar utama"; case .kepal: return ""
        }
    }
    var kunci: String { "tangan." + rawValue }
    var perintah: String { UserDefaults.standard.string(forKey: kunci) ?? bawaan }
    static func sebut(_ p: String) -> String { ["musik": "Putar atau jeda musik", "dengarkan": "Dengarkan perintah", "layar utama": "Kembali ke layar utama"][p] ?? p.prefix(1).uppercased() + p.dropFirst() }
}

/// Mengubah gerakan tangan menjadi kejadian: bentuk jari (ditahan sekejap), ayunan telapak, atau genggaman yang menyeret layar.
struct PenilaiTangan {
    enum Hasil: Equatable { case perintah(Isyarat), geser(Int), genggam, seret(CGFloat, CGFloat), lepas(CGFloat, CGFloat) }   // geser +1 = berikutnya
    static let tahan = 0.28, ulangVolume = 0.35
    private(set) var kini: Isyarat?, maju = 0.0, menggenggam = false
    private var sejak = 0.0, sudah: Isyarat?, riwayat: [(t: Double, b: Isyarat?)] = [], jejak: [(t: Double, p: CGPoint, buka: Bool)] = [], hilang = 0.0
    private var bebas = 0.0, balik: (arah: Int, sampai: Double) = (0, 0), pegang = CGPoint.zero, tarik = CGPoint.zero, longgar = 0, skala: CGFloat = 1

    mutating func masuk(_ h: [Tangan], _ now: Double) -> Hasil? {
        guard let a = h.first else {
            if hilang == 0 { hilang = now }
            jejak.removeAll()
            guard now - hilang > 0.25 else { return nil }   // kedipan sesaat diabaikan
            kini = nil; maju = 0; sudah = nil; riwayat.removeAll()
            if menggenggam { menggenggam = false; return .lepas(tarik.x, tarik.y) }
            return nil
        }
        hilang = 0
        var b = a.bentuk
        if h.count > 1 { b = h[0].bentuk == .lima && h[1].bentuk == .lima ? .sepuluh : nil }

        // semua jarak diukur dari besar telapak, jadi berdiri dekat atau jauh terasa sama
        let T = a.telapak
        // ---- genggaman: layar ikut ke mana pun tangan pergi sampai dilepas ----
        if menggenggam {
            longgar = a.terbuka.dropFirst().filter { $0 }.count >= 2 ? longgar + 1 : 0
            if longgar >= 2 { menggenggam = false; bebas = now + 0.35; jejak.removeAll(); riwayat.removeAll(); kini = nil; maju = 0; sudah = .lima; return .lepas(tarik.x, tarik.y) }
            if longgar == 0 { let x = (a.pusat.x - pegang.x) * skala, y = (a.pusat.y - pegang.y) * skala; tarik = CGPoint(x: tarik.x + (x - tarik.x) * 0.6, y: tarik.y + (y - tarik.y) * 0.6) }
            return .seret(tarik.x, tarik.y)
        }

        // ---- ayunan: telapak terbuka bergerak cepat ke samping ----
        let buka = a.terbuka.dropFirst().filter { $0 }.count >= 3
        if let l = jejak.last, Tangan.jarak(l.p, a.pusat) > max(0.25, min(0.5, T * 4)) { jejak.removeAll() }   // pindah ke tangan lain, bukan ayunan
        jejak.append((now, a.pusat, buka)); jejak.removeAll { now - $0.t > 0.6 }; while jejak.count > 3, now - jejak[0].t > 0.32 { jejak.removeFirst() }
        if now > bebas, h.count == 1, jejak.count >= 3, jejak.filter(\.buka).count * 3 >= jejak.count * 2, let s = jejak.first {
            let dx = a.pusat.x - s.p.x, dy = a.pusat.y - s.p.y, lama = max(0.03, now - s.t), arah = dx < 0 ? 1 : -1
            if abs(dx) > min(0.35, max(0.13, T * 2.2)), abs(dx) / CGFloat(lama) > min(1.0, max(0.4, T * 6.5)), abs(dx) > abs(dy) * 1.8 {
                jejak.removeAll(); riwayat.removeAll(); kini = nil; maju = 0; sejak = now
                // tangan yang kembali ke tempat semula jangan dianggap ayunan balik
                if balik.arah == arah, now < balik.sampai { balik.sampai = now + 0.3; return nil }
                bebas = now + 0.35; balik = (-arah, now + 1.0); return .geser(arah)
            }
        }
        let k0 = jejak[max(0, jejak.count - 4)], laju = jejak.count > 2 ? Tangan.jarak(k0.p, a.pusat) / CGFloat(max(0.02, now - k0.t)) : 0

        // ---- bentuk: suara terbanyak dari beberapa gambar terakhir ----
        riwayat.append((now, b)); while riwayat.count > 3, now - riwayat[0].t > 0.2 { riwayat.removeFirst() }
        let n = Dictionary(grouping: riwayat.compactMap(\.b), by: { $0 }).mapValues(\.count).max { $0.value < $1.value }
        let yakin = n.flatMap { $0.value * 10 >= riwayat.count * 6 && riwayat.count >= 3 ? $0.key : nil }
        if yakin != kini { kini = yakin; sejak = now; maju = 0; if yakin != sudah { sudah = nil } }
        guard let k = kini, now > bebas else { return nil }
        if k == .kepal {
            guard b == .kepal, now - sejak > 0.08 else { return nil }
            menggenggam = true; pegang = a.pusat; skala = 0.13 / min(0.22, max(0.045, T)); tarik = .zero; longgar = 0; maju = 0; return .genggam
        }
        guard laju < min(0.7, max(0.3, T * 5)) else { sejak = now; maju = 0; return nil }
        if k == sudah { maju = 1; return nil }
        if k.perintah.isEmpty { maju = 0; return nil }
        maju = min(1, (now - sejak) / Self.tahan)
        guard maju >= 1 else { return nil }
        // volume berulang selama jempolnya ditahan
        if k.perintah.hasPrefix("volume") { sejak = now + Self.ulangVolume - Self.tahan } else { sudah = k }
        return .perintah(k)
    }
}

// MARK: Kamera

final class PusatTangan: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    static let shared = PusatTangan()
    static let kunciMode = "tangan.mode", kunciGambar = "tangan.gambar"
    /// Mode ketiga selain "Hai Jaga" dan tepuk tangan. Mati = kamera tidak pernah dibuka.
    static var mode: Bool { UserDefaults.standard.bool(forKey: kunciMode) }
    func aturMode(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: Self.kunciMode); objectWillChange.send()
        if on { mulai() } else { berhenti() }
    }
    /// Jaga dipanggil (suara, tepuk, atau klik): tangan ikut dibaca kalau modenya aktif
    func dipanggil() { if Self.mode { mulai(otomatis: true) } }

    @Published private(set) var nyala = false
    @Published private(set) var pesan: String?
    @Published private(set) var terakhir = ""
    private(set) var sesi: AVCaptureSession?
    private let antrean = DispatchQueue(label: "jagaku.tangan", qos: .userInitiated)
    private let permintaan: VNDetectHumanHandPoseRequest = { let r = VNDetectHumanHandPoseRequest(); r.maximumHandCount = 2; return r }()
    private var halus: [Tangan] = [], waktuGambar = 0.0, lihatTangan = Date(), otomatis = false, penjaga: Timer?
    private var nilai = PenilaiTangan()
    private let lapisan = LapisanTangan()

    /// Memuat pengenal tangan di belakang layar, supaya gerakan pertama langsung terbaca
    func hangatkan() {
        guard Self.mode else { return }
        antrean.async {
            var b: CVPixelBuffer?; CVPixelBufferCreate(nil, 640, 480, kCVPixelFormatType_32BGRA, nil, &b)
            if let b = b { try? VNImageRequestHandler(cvPixelBuffer: b, options: [:]).perform([self.permintaan]) }
        }
    }
    func mulai(otomatis o: Bool = false) {
        guard Self.mode else { return }
        if nyala { if !o { otomatis = false }; lihatTangan = Date(); return }
        pesan = nil
        AVCaptureDevice.requestAccess(for: .video) { ok in
            DispatchQueue.main.async {
                guard Self.mode else { return }
                guard ok else { self.pesan = "Izinkan Kamera untuk Jagaku di Pengaturan Sistem, Privasi & Keamanan."; return }
                self.pasang(o)
            }
        }
    }
    private func pasang(_ o: Bool) {
        guard !nyala else { return }
        let alat = AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera], mediaType: .video, position: .unspecified).devices.first ?? AVCaptureDevice.default(for: .video)
        guard let k = alat, let masuk = try? AVCaptureDeviceInput(device: k) else { pesan = "Kamera tidak ditemukan, atau sedang dipakai aplikasi lain."; return }
        let s = AVCaptureSession(), keluar = AVCaptureVideoDataOutput()
        s.beginConfiguration()
        if s.canSetSessionPreset(.vga640x480) { s.sessionPreset = .vga640x480 }
        guard s.canAddInput(masuk), s.canAddOutput(keluar) else { s.commitConfiguration(); pesan = "Kamera tidak bisa dibuka."; return }
        s.addInput(masuk); s.addOutput(keluar)
        keluar.alwaysDiscardsLateVideoFrames = true; keluar.setSampleBufferDelegate(self, queue: antrean)
        s.commitConfiguration()
        sesi = s; otomatis = o; nyala = true; lihatTangan = Date()
        antrean.async { self.halus = []; self.nilai = PenilaiTangan(); self.waktuGambar = 0; s.startRunning() }
        lapisan.tampil(s)
        penjaga?.invalidate()
        penjaga = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            // tidak ada tangan: kamera istirahat (2 menit setelah dipanggil, 10 menit setelah modenya dinyalakan). Panggil Jaga untuk menyalakannya lagi.
            if Date().timeIntervalSince(self.lihatTangan) > (self.otomatis ? 120 : 600), VoiceAssistant.shared.phase == .idle { self.berhenti() }
        }
    }
    func berhenti() {
        penjaga?.invalidate(); penjaga = nil
        let s = sesi; sesi = nil; nyala = false; terakhir = ""
        antrean.async { s?.stopRunning() }
        lapisan.tutup()
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput b: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = CACurrentMediaTime(); guard now - waktuGambar > 0.030, let px = CMSampleBufferGetImageBuffer(b) else { return }   // sampai 30 gambar per detik
        waktuGambar = now
        let rasio = CGFloat(CVPixelBufferGetWidth(px)) / CGFloat(max(1, CVPixelBufferGetHeight(px)))
        autoreleasepool {
            try? VNImageRequestHandler(cvPixelBuffer: px, orientation: .up, options: [:]).perform([permintaan])
            olah((permintaan.results ?? []).compactMap { Self.urai($0, rasio) }, rasio, now)
        }
    }
    static func titik(_ o: VNHumanHandPoseObservation, _ rasio: CGFloat) -> [(x: CGFloat, y: CGFloat, k: Float)]? {
        guard let d = try? o.recognizedPoints(.all) else { return nil }
        let n: [VNHumanHandPoseObservation.JointName] = [.wrist, .thumbCMC, .thumbMP, .thumbIP, .thumbTip, .indexMCP, .indexPIP, .indexDIP, .indexTip, .middleMCP, .middlePIP, .middleDIP, .middleTip, .ringMCP, .ringPIP, .ringDIP, .ringTip, .littleMCP, .littlePIP, .littleDIP, .littleTip]
        return n.map { let p = d[$0]; return ((1 - (p?.location.x ?? 0)) * rasio, p?.location.y ?? 0, p?.confidence ?? 0) }
    }
    static func urai(_ o: VNHumanHandPoseObservation, _ rasio: CGFloat) -> Tangan? {
        guard o.confidence > 0.5, let d = try? o.recognizedPoints(.all) else { return nil }
        let n: [VNHumanHandPoseObservation.JointName] = [.wrist, .thumbCMC, .thumbMP, .thumbIP, .thumbTip, .indexMCP, .indexPIP, .indexDIP, .indexTip, .middleMCP, .middlePIP, .middleDIP, .middleTip, .ringMCP, .ringPIP, .ringDIP, .ringTip, .littleMCP, .littlePIP, .littleDIP, .littleTip]
        var t: [CGPoint] = [], kuat = 0
        for k in n { guard let p = d[k] else { return nil }; if p.confidence > 0.3 { kuat += 1 }; t.append(CGPoint(x: (1 - p.location.x) * rasio, y: p.location.y)) }
        let h = Tangan(t: t)
        return kuat >= 17 && h.telapak > 0.035 ? h : nil   // tangan orang yang jauh di belakang tidak ikut dibaca
    }
    private func olah(_ mentah: [Tangan], _ rasio: CGFloat, _ now: Double) {
        // tangan terbesar (terdekat) dulu; titiknya dihaluskan supaya cahayanya tidak bergetar
        var m = mentah.sorted { $0.telapak > $1.telapak }
        if m.count > 1, m[1].telapak < m[0].telapak * 0.55 { m.removeLast() }   // tangan orang lain di belakang
        let hasil = nilai.masuk(m, now), kini = nilai.kini, maju = nilai.maju, genggam = nilai.menggenggam
        var lama = halus
        halus = m.map { h in
            guard let i = lama.indices.min(by: { Tangan.jarak(lama[$0].pusat, h.pusat) < Tangan.jarak(lama[$1].pusat, h.pusat) }), Tangan.jarak(lama[i].pusat, h.pusat) < 0.3 else { return h }
            let l = lama.remove(at: i)
            return Tangan(t: zip(l.t, h.t).map { a, b in let k = min(1, 0.55 + Tangan.jarak(a, b) * 12); return CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k) })
        }
        let g = halus
        DispatchQueue.main.async {
            guard self.nyala else { return }
            if !g.isEmpty { self.lihatTangan = Date() }
            self.lapisan.gambar(g, rasio, kini, maju, genggam)
            if let h = hasil { self.kerjakan(h) }
        }
    }

    // MARK: Menjalankan

    private func kerjakan(_ h: PenilaiTangan.Hasil) {
        switch h {
        case .genggam: terakhir = "Layar digenggam"; Bunyi.klik.main(); GeserLayar.genggam()
        case .seret(let x, let y): GeserLayar.seret(x, y)
        case .lepas(let x, let y): if let n = GeserLayar.lepas(x, y) { lapisan.kilat(n) }
        case .geser(let n):
            terakhir = n > 0 ? "Geser ke berikutnya" : "Geser ke sebelumnya"; lapisan.kilat(n); Bunyi.slide.main(); GeserLayar.geser(n)
        case .perintah(let i):
            let p = i.perintah; terakhir = "\(i.nama): \(Isyarat.sebut(p))"
            lapisan.kabar(Isyarat.sebut(p)); if !p.hasPrefix("volume") { Bunyi.klik.main() }
            Self.jalankan(p)
        }
    }
    static func jalankan(_ p: String) {
        switch p {
        case "": break
        case "musik": Musik.tukar()
        case "dengarkan": if VoiceAssistant.shared.phase == .idle { VoiceAssistant.shared.toggle() }
        case "layar utama": HologramLuar.shared.tutup(); AppCommand.bukaHalaman?("utama")
        default: VoiceAssistant.shared.send(p, ketikan: true)
        }
    }
}

enum Musik {
    /// Tombol putar/jeda, sama seperti di keyboard: berlaku untuk YouTube, Spotify, atau Musik, mana yang terakhir dipakai
    static func tukar() {
        if AXIsProcessTrusted() {
            for turun in [true, false] {
                let d = (16 << 16) | ((turun ? 0xA : 0xB) << 8)   // 16 = NX_KEYTYPE_PLAY
                NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: NSEvent.ModifierFlags(rawValue: turun ? 0xA00 : 0xB00), timestamp: 0, windowNumber: 0, context: nil, subtype: 8, data1: d, data2: -1)?.cgEvent?.post(tap: .cghidEventTap)
            }
        } else {
            DispatchQueue.global(qos: .userInitiated).async { var e: NSDictionary?; NSAppleScript(source: "tell application \"Music\" to playpause")?.executeAndReturnError(&e) }
        }
    }
}

// MARK: Ayunan tangan menggeser layar

enum GeserLayar {
    static weak var router: Router?
    static weak var jendela: NSWindow?
    /// Urutan halaman saat digeser; nil = layar utama
    static let urutan: [Page?] = [nil, .schedule, .todo, .gym, .prayer, .sunnah, .quran, .buku, .focus, .hp]
    static func tujuan(_ kini: Page?, _ n: Int) -> Page? {
        let i = urutan.firstIndex { $0 == kini } ?? 0
        return urutan[(i + n + urutan.count) % urutan.count]
    }
    private static var didalam: Bool { NSApp.isActive && jendela?.isVisible == true }
    static func geser(_ n: Int, dari x: CGFloat = 0) {
        if didalam {
            if RuangBacaPage.membaca { NotificationCenter.default.post(name: RuangBacaPage.perintah, object: PerintahBuku.balik(n)); return }   // di buku dan mushaf: balik halaman
            guard let r = router else { return }
            let t = CATransition(); t.type = .push; t.subtype = n > 0 ? .fromRight : .fromLeft; t.duration = 0.3 * Double(1 - min(0.5, abs(x))); t.timingFunction = CAMediaTimingFunction(name: .easeOut)
            jendela?.contentView?.layer?.add(t, forKey: "geser")
            r.semua = false; r.page = tujuan(r.page, n)
            return
        }
        // aplikasi lain sedang dipakai: pindah layar (Spaces) seperti usapan tiga jari
        guard AXIsProcessTrusted() else { mintaIzin(); return }
        for turun in [true, false] {
            let e = CGEvent(keyboardEventSource: nil, virtualKey: n > 0 ? 124 : 123, keyDown: turun)
            e?.flags = [.maskControl, .maskSecondaryFn, .maskNumericPad]; e?.post(tap: .cghidEventTap)
        }
    }

    // ---- Menggenggam layar ----
    private static var jendelaLain: (el: AXUIElement, asal: CGPoint)?, pegangDalam = false
    /// Layar mengecil sedikit seperti benar-benar dipegang, lalu mengikuti tangan
    static func genggam() {
        pegangDalam = didalam; jendelaLain = nil
        if pegangDalam { susun(0, 0, 0.95, 0.18); return }
        guard AXIsProcessTrusted() else { mintaIzin(); return }
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        var w: CFTypeRef?, p: CFTypeRef?
        let a = AXUIElementCreateApplication(app.processIdentifier); AXUIElementSetMessagingTimeout(a, 0.25)
        guard AXUIElementCopyAttributeValue(a, kAXFocusedWindowAttribute as CFString, &w) == .success, let w = w, CFGetTypeID(w) == AXUIElementGetTypeID() else { return }
        let el = w as! AXUIElement; var o = CGPoint.zero
        guard AXUIElementCopyAttributeValue(el, kAXPositionAttribute as CFString, &p) == .success, let p = p, CFGetTypeID(p) == AXValueGetTypeID(), AXValueGetValue(p as! AXValue, .cgPoint, &o) else { return }
        jendelaLain = (el, o)
    }
    /// x, y dalam satuan tinggi gambar kamera; gerak tangan sejengkal kira-kira sama dengan sepertiga layar
    static func seret(_ x: CGFloat, _ y: CGFloat) {
        if pegangDalam { susun(x, y, 0.95, 0.05); return }
        guard let j = jendelaLain, let s = NSScreen.main?.frame.size else { return }
        var q = CGPoint(x: j.asal.x + x * s.height * 1.3, y: max(0, j.asal.y - y * s.height * 1.3))   // y jendela dihitung dari atas
        if let v = AXValueCreate(.cgPoint, &q) { AXUIElementSetAttributeValue(j.el, kAXPositionAttribute as CFString, v) }
    }
    /// Dilepas setelah ditarik cukup jauh: pindah halaman; ditarik ke bawah: ke layar utama; selain itu layarnya kembali ke tempatnya
    static func lepas(_ x: CGFloat, _ y: CGFloat) -> Int? {
        defer { jendelaLain = nil; pegangDalam = false }
        guard pegangDalam else { return nil }
        if abs(x) > 0.2, abs(x) > abs(y) { let n = x < 0 ? 1 : -1; susun(0, 0, 1, 0); geser(n, dari: x); return n }
        susun(0, 0, 1, 0.3)
        if y < -0.25 { HologramLuar.shared.tutup(); AppCommand.bukaHalaman?("utama") }
        return nil
    }
    static func susun(_ x: CGFloat, _ y: CGFloat, _ k: CGFloat, _ lama: Double) {
        guard let v = jendela?.contentView, let l = v.layer else { return }
        let b = v.bounds.size; var t = CATransform3DIdentity; t.m34 = -1 / 1400
        t = CATransform3DTranslate(t, x * b.height * 1.15, y * b.height * (v.isFlipped ? -0.45 : 0.45), 0)
        t = CATransform3DRotate(t, max(-0.16, min(0.16, x * 0.3)), 0, 1, 0); t = CATransform3DScale(t, k, k, 1)
        if x == 0, y == 0, k == 1 { t = CATransform3DIdentity }
        // sublayerTransform berpusat di anchorPoint, jadi digeser dulu ke tengah jendela
        let c = CGPoint(x: b.width * (0.5 - l.anchorPoint.x), y: b.height * (0.5 - l.anchorPoint.y))
        let u = CATransform3DConcat(CATransform3DConcat(CATransform3DMakeTranslation(-c.x, -c.y, 0), t), CATransform3DMakeTranslation(c.x, c.y, 0))
        CATransaction.begin(); CATransaction.setDisableActions(true)
        if lama > 0 { let a = CABasicAnimation(keyPath: "sublayerTransform"); a.fromValue = l.presentation()?.sublayerTransform ?? l.sublayerTransform; a.toValue = u; a.duration = lama; a.timingFunction = CAMediaTimingFunction(name: .easeOut); l.add(a, forKey: "genggam") } else { l.removeAnimation(forKey: "genggam") }
        l.sublayerTransform = u
        CATransaction.commit()
    }
    static func mintaIzin() { _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary) }
}

// MARK: Cahaya di jari, di atas layar apa pun

final class LapisanTangan {
    private var panel: NSPanel?, akar = CALayer(), gambarKamera: AVCaptureVideoPreviewLayer?
    private var tangan: [SatuTangan] = [], jaring = CAShapeLayer(), tulisan = CATextLayer(), kabarSampai = Date.distantPast
    static let biru = NSColor(red: 0.435, green: 0.827, blue: 0.961, alpha: 1).cgColor, emas = NSColor(red: 0.949, green: 0.757, blue: 0.306, alpha: 1).cgColor

    /// Lapisan gambar satu tangan: tulang, sendi, cincin berputar di tiap ujung jari, dan lingkar telapak
    private final class SatuTangan {
        let wadah = CALayer(), tulang = CAShapeLayer(), halo = CAShapeLayer(), sendi = CAShapeLayer(), telapak = CAShapeLayer(), maju = CAShapeLayer()
        var ujung: [(titik: CAShapeLayer, cincin: CAShapeLayer, luar: CAShapeLayer)] = []
        init() {
            for (l, w, a) in [(halo, 11.0, 0.16), (tulang, 2.0, 0.85)] { l.fillColor = nil; l.strokeColor = LapisanTangan.biru; l.lineWidth = w; l.opacity = Float(a); l.lineCap = .round; l.lineJoin = .round; wadah.addSublayer(l) }
            sendi.fillColor = NSColor.white.cgColor; wadah.addSublayer(sendi)
            telapak.fillColor = nil; telapak.strokeColor = LapisanTangan.biru; telapak.lineWidth = 1.5; telapak.lineDashPattern = [2, 7]; wadah.addSublayer(telapak); putar(telapak, 9)
            maju.fillColor = nil; maju.strokeColor = LapisanTangan.emas; maju.lineWidth = 5; maju.lineCap = .round; maju.strokeEnd = 0; wadah.addSublayer(maju)
            for i in 0..<5 {
                let t = CAShapeLayer(), c = CAShapeLayer(), l = CAShapeLayer()
                for x in [l, c, t] { x.fillColor = nil; x.strokeColor = LapisanTangan.biru; wadah.addSublayer(x) }
                c.lineWidth = 2; c.lineDashPattern = [7, 5]; l.lineWidth = 1; l.opacity = 0.6; t.fillColor = NSColor.white.cgColor; t.strokeColor = nil
                putar(c, 2.2 + Double(i) * 0.25); putar(l, -4.5 - Double(i) * 0.3); ujung.append((t, c, l))
            }
            wadah.shadowColor = LapisanTangan.biru; wadah.shadowOpacity = 0
        }
        private func putar(_ l: CALayer, _ d: Double) { let a = CABasicAnimation(keyPath: "transform.rotation.z"); a.fromValue = 0; a.toValue = d > 0 ? Double.pi * 2 : -Double.pi * 2; a.duration = abs(d); a.repeatCount = .infinity; a.isRemovedOnCompletion = false; l.add(a, forKey: "putar") }

        func letak(_ q: [CGPoint], _ buka: [Bool], _ m: Double) {
            let p = CGMutablePath(), s = CGMutablePath(), uk = max(26, hypot(q[0].x - q[9].x, q[0].y - q[9].y))
            for j in 0..<5 { p.move(to: q[j == 0 ? 0 : 1 + j * 4]); if j == 0 { p.addLine(to: q[1]) }; for r in 1...3 { p.addLine(to: q[1 + j * 4 + r]) } }
            p.move(to: q[0]); for i in [5, 9, 13, 17] { p.addLine(to: q[i]) }; p.addLine(to: q[0])
            for (i, x) in q.enumerated() where i % 4 != 0 || i == 0 { s.addEllipse(in: CGRect(x: x.x - 3, y: x.y - 3, width: 6, height: 6)) }
            tulang.path = p; halo.path = p; sendi.path = s
            let pusat = CGPoint(x: (q[0].x + q[5].x + q[17].x) / 3, y: (q[0].y + q[5].y + q[17].y) / 3), R = uk * 0.52
            telapak.path = CGPath(ellipseIn: CGRect(x: -R, y: -R, width: R * 2, height: R * 2), transform: nil); telapak.position = pusat
            let g = CGMutablePath(); g.addArc(center: .zero, radius: R + 9, startAngle: .pi / 2, endAngle: .pi / 2 - .pi * 2, clockwise: true); maju.path = g; maju.position = pusat; maju.strokeEnd = CGFloat(m)
            for j in 0..<5 {
                let u = ujung[j], x = q[4 + j * 4], on = buka[j], r = uk * (on ? 0.20 : 0.11), w = on ? LapisanTangan.emas : LapisanTangan.biru
                u.titik.path = CGPath(ellipseIn: CGRect(x: -r * 0.3, y: -r * 0.3, width: r * 0.6, height: r * 0.6), transform: nil)
                u.cincin.path = CGPath(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2), transform: nil)
                let b = CGMutablePath(); for k in 0..<3 { let a = CGFloat(k) * 2.094; b.move(to: CGPoint(x: cos(a) * r * 1.45, y: sin(a) * r * 1.45)); b.addArc(center: .zero, radius: r * 1.45, startAngle: a, endAngle: a + 1.1, clockwise: false) }; u.luar.path = b
                u.cincin.strokeColor = w; u.luar.strokeColor = w; u.luar.isHidden = !on
                for l in [u.titik, u.cincin, u.luar] { l.position = x }
            }
        }
    }

    func tampil(_ s: AVCaptureSession?) {
        let di = NSEvent.mouseLocation; guard let layar = NSScreen.screens.first(where: { $0.frame.contains(di) }) ?? NSScreen.main else { return }
        let p = panel ?? {
            let p = NSPanel(contentRect: layar.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false; p.level = .statusBar; p.ignoresMouseEvents = true; p.isReleasedWhenClosed = false; p.hidesOnDeactivate = false
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            let v = NSView(); v.wantsLayer = true; p.contentView = v; v.layer?.addSublayer(akar)
            jaring.fillColor = nil; jaring.strokeColor = Self.emas; jaring.lineWidth = 1.2; jaring.opacity = 0.75; akar.addSublayer(jaring)
            tangan = [SatuTangan(), SatuTangan()]; for t in tangan { t.wadah.isHidden = true; akar.addSublayer(t.wadah) }
            tulisan.fontSize = 22; tulisan.font = NSFont(name: "JagakuSora-Light", size: 22) ?? NSFont.systemFont(ofSize: 22, weight: .light); tulisan.alignmentMode = .center; tulisan.foregroundColor = NSColor.white.cgColor; tulisan.contentsScale = layar.backingScaleFactor
            tulisan.backgroundColor = NSColor(red: 0.02, green: 0.06, blue: 0.09, alpha: 0.82).cgColor; tulisan.cornerRadius = 3; tulisan.borderColor = Self.biru; tulisan.borderWidth = 1; tulisan.isHidden = true; akar.addSublayer(tulisan)
            return p
        }()
        panel = p; p.setFrame(layar.frame, display: true); CATransaction.begin(); CATransaction.setDisableActions(true); akar.frame = CGRect(origin: .zero, size: layar.frame.size); CATransaction.commit()
        gambarKamera?.removeFromSuperlayer(); gambarKamera = nil
        if let s = s, UserDefaults.standard.bool(forKey: PusatTangan.kunciGambar) {
            let g = AVCaptureVideoPreviewLayer(session: s); g.videoGravity = .resizeAspectFill; g.frame = CGRect(x: layar.frame.width - 264, y: 24, width: 240, height: 180); g.cornerRadius = 3; g.masksToBounds = true; g.borderColor = Self.biru; g.borderWidth = 1; g.opacity = 0.85
            if let k = g.connection, k.isVideoMirroringSupported { k.automaticallyAdjustsVideoMirroring = false; k.isVideoMirrored = true }
            akar.addSublayer(g); gambarKamera = g
        }
        p.orderFrontRegardless(); kabar("Tunjukkan tanganmu")
    }
    func tutup() { gambarKamera?.removeFromSuperlayer(); gambarKamera = nil; tangan.forEach { $0.wadah.isHidden = true }; jaring.path = nil; tulisan.isHidden = true; panel?.orderOut(nil) }

    /// Seluruh gambar kamera dipetakan ke seluruh layar, jadi tangan di kanan tampil di kanan
    func gambar(_ h: [Tangan], _ rasio: CGFloat, _ bentuk: Isyarat?, _ maju: Double, _ genggam: Bool = false) {
        let uk = akar.bounds.size; guard uk.width > 0 else { return }
        CATransaction.begin(); CATransaction.setAnimationDuration(0.06); CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .linear))
        func layar(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x / rasio * uk.width, y: p.y * uk.height) }
        for (i, t) in tangan.enumerated() {
            guard i < h.count else { t.wadah.isHidden = true; continue }
            // ukuran tangan dijaga proporsional walau layar lebih lebar dari gambar kamera
            let c = h[i].pusat, k = uk.height * 0.9, c2 = layar(c)
            if t.wadah.isHidden { CATransaction.setDisableActions(true) }
            t.letak(h[i].t.map { CGPoint(x: c2.x + ($0.x - c.x) * k, y: c2.y + ($0.y - c.y) * k) }, h[i].terbuka, genggam ? 1 : bentuk == nil ? 0 : maju)
            t.wadah.isHidden = false; CATransaction.setDisableActions(false)
        }
        if h.count == 2 {   // dua tangan: ujung jari yang sama dihubungkan garis cahaya
            let p = CGMutablePath(), k = uk.height * 0.9
            for j in 0..<5 { let a = h[0], b = h[1], u = a.p(j, 3), v = b.p(j, 3), ca = layar(a.pusat), cb = layar(b.pusat)
                let x = CGPoint(x: ca.x + (u.x - a.pusat.x) * k, y: ca.y + (u.y - a.pusat.y) * k), y = CGPoint(x: cb.x + (v.x - b.pusat.x) * k, y: cb.y + (v.y - b.pusat.y) * k)
                p.move(to: x); p.addQuadCurve(to: y, control: CGPoint(x: (x.x + y.x) / 2, y: (x.y + y.y) / 2 - 60 + CGFloat(j) * 30)) }
            jaring.path = p
        } else { jaring.path = nil }
        CATransaction.commit()
        if Date() > kabarSampai {
            if genggam { tulis("Tarik ke samping, lalu buka tanganmu") } else if let b = bentuk, !b.perintah.isEmpty { tulis("\(b.nama)  ·  \(Isyarat.sebut(b.perintah))") } else if !tulisan.isHidden { tulisan.isHidden = true }
        }
    }
    private func tulis(_ s: String) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let w = (s as NSString).size(withAttributes: [.font: NSFont(name: "JagakuSora-Light", size: 22) ?? NSFont.systemFont(ofSize: 22)]).width + 44
        tulisan.string = s; tulisan.frame = CGRect(x: (akar.bounds.width - w) / 2, y: 70, width: w, height: 33); tulisan.isHidden = false
        CATransaction.commit()
    }
    func kabar(_ s: String) { tulis(s); kabarSampai = Date().addingTimeInterval(1.6) }
    /// Sapuan cahaya ke arah ayunan
    func kilat(_ n: Int) {
        kabar(n > 0 ? "Berikutnya  ›" : "‹  Sebelumnya")
        let g = CAGradientLayer(), b = akar.bounds; g.colors = [NSColor.clear.cgColor, LapisanTangan.biru.copy(alpha: 0.35)!, NSColor.clear.cgColor]; g.startPoint = CGPoint(x: 0, y: 0.5); g.endPoint = CGPoint(x: 1, y: 0.5)
        g.frame = CGRect(x: 0, y: 0, width: b.width * 0.35, height: b.height); g.position = CGPoint(x: n > 0 ? -b.width * 0.3 : b.width * 1.3, y: b.midY); akar.addSublayer(g)
        let a = CABasicAnimation(keyPath: "position.x"); a.fromValue = n > 0 ? b.width * 1.2 : -b.width * 0.2; a.toValue = n > 0 ? -b.width * 0.2 : b.width * 1.2; a.duration = 0.42
        CATransaction.begin(); CATransaction.setCompletionBlock { g.removeFromSuperlayer() }; g.add(a, forKey: "sapu"); CATransaction.commit()
    }
    /// Untuk tes otomatis
    var tampilan: NSView? { panel?.contentView }
}

// MARK: Halaman pengaturan

struct KendaliTanganPage: View {
    @ObservedObject private var pusat = PusatTangan.shared
    @AppStorage(PusatTangan.kunciMode) private var mode = false
    @AppStorage(PusatTangan.kunciGambar) private var gambar = false
    @State private var izin = AXIsProcessTrusted()
    @State private var segar = 0
    private let kol = [GridItem(.adaptive(minimum: 320), spacing: 14)]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .center, spacing: 22) {
                    IkonHologram(symbol: "hand.raised", size: 84, nyala: pusat.nyala)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Kendali tangan").font(.j(.largeTitle)).foregroundColor(.primary)
                        Text(mode && !pusat.nyala ? "Mode tangan aktif, kameranya sedang istirahat. Panggil Jaga untuk membangunkannya." : pusat.nyala ? (pusat.terakhir.isEmpty ? "Kamera membaca tanganmu. Bentuk jari, ayunkan tangan, atau genggam layarnya." : pusat.terakhir) : "Tunjukkan bentuk jari ke kamera iMac, Jagaku yang mengerjakan.").font(.j(.body)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 20)
                    if mode && !pusat.nyala { Button("Bangunkan") { pusat.mulai() } }
                    Button(mode ? "Matikan mode tangan" : "Aktifkan mode tangan") { pusat.aturMode(!mode) }
                }
                if let p = pusat.pesan { Text(p).font(.j(.callout)).foregroundColor(.emasJ) }
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Tampilkan gambar kamera kecil di pojok layar", isOn: $gambar).onChange(of: gambar) { _ in if pusat.nyala { pusat.berhenti(); pusat.mulai() } }
                    Text("Kalau mode tangan mati, kamera tidak pernah dibuka. Kalau aktif, kamera menyala saat Jaga dipanggil dan istirahat sendiri kalau tidak ada tangan. Gambarnya hanya dibaca di Mac ini, tidak direkam dan tidak dikirim. Selama dipakai, lampu hijau di iMac menyala.").font(.j(.callout)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true)
                }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(PanelBG())
                if !izin {
                    HStack(spacing: 16) {
                        Text("Supaya bisa memutar musik di aplikasi apa pun dan menggeser layar di luar Jagaku, izinkan Aksesibilitas.").font(.j(.callout)).foregroundColor(.primary).fixedSize(horizontal: false, vertical: true)
                        Spacer(); Button("Izinkan") { GeserLayar.mintaIzin() }
                    }.padding(18).background(PanelBG(aksen: .emasJ))
                }
                VStack(alignment: .leading, spacing: 12) {
                    HStack { Text("Perintah tiap bentuk").font(.j(.title3)).foregroundColor(.primary); Spacer(); Button("Kembalikan bawaan") { for i in Isyarat.allCases { UserDefaults.standard.removeObject(forKey: i.kunci) }; segar += 1 } }
                    Text("Isi dengan kalimat yang biasa kamu ucapkan ke Jaga, misalnya \"putar lagu hujan di youtube\". Kosongkan kalau tidak dipakai.").font(.j(.callout)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true)
                    LazyVGrid(columns: kol, spacing: 14) { ForEach(Isyarat.allCases.filter { $0 != .kepal }, id: \.self) { BarisIsyarat(i: $0) } }.id(segar)
ForEach([("✋", "Ayunkan telapak terbuka", "Ke kiri: halaman berikutnya. Ke kanan: sebelumnya. Di buku dan Quran membalik halaman."), ("✊", "Genggam lalu tarik", "Layar ikut tanganmu. Buka tangan untuk melepas. Ditarik ke bawah: kembali ke layar utama. Di aplikasi lain, jendelanya yang ikut pindah.")], id: \.0) { x in
                        HStack(spacing: 14) { Text(x.0).font(.system(size: 26)).frame(width: 44); VStack(alignment: .leading, spacing: 3) { Text(x.1).font(.j(.body)).foregroundColor(.primary); Text(x.2).font(.j(.callout)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true) }; Spacer() }.padding(14).background(PanelBG())
                    }
                }
            }.frame(maxWidth: 1100, alignment: .leading).padding(.horizontal, 36).padding(.vertical, 24).frame(maxWidth: .infinity)
        }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in let b = AXIsProcessTrusted(); if b != izin { izin = b } }
    }
}
private struct BarisIsyarat: View {
    let i: Isyarat
    @State private var isi = ""
    var body: some View {
        HStack(spacing: 14) {
            Text(i.lambang).font(.system(size: i.lambang.count < 3 && i.lambang.allSatisfy(\.isNumber) ? 22 : 26, weight: .light)).foregroundColor(.cahaya).frame(width: 44)
            VStack(alignment: .leading, spacing: 5) {
                Text(i.nama).font(.j(.body)).foregroundColor(.primary)
                TextField("Tidak dipakai", text: $isi).textFieldStyle(.roundedBorder).onChange(of: isi) { v in UserDefaults.standard.set(v.trimmingCharacters(in: .whitespaces).lowercased(), forKey: i.kunci) }
            }
        }.padding(14).background(PanelBG()).onAppear { isi = i.perintah }
    }
}

// MARK: Perintah suara

extension AppCommand {
    static func perintahTangan(_ t: String) -> Hasil? {
        let T = #"(mode |kendali |kontrol |sensor |kamera |gerakan )+(tangan|jari|tanganku|jariku|gerakan)"#
        if cocokPola(t, "^(matikan|matiin|stop|tutup|hentikan|nonaktifkan) (" + T + "|kamera|kameranya)$"), PusatTangan.mode || cocokPola(t, T) { return Hasil("Mode tangan aku matikan.", lengkap: true, efek: { PusatTangan.shared.aturMode(false) }) }
        if cocokPola(t, "^(nyalakan|nyalain|hidupkan|hidupin|aktifkan|mulai|pakai) (" + T + ")$") || cocokPola(t, "^(lihat|liat|baca) (gerakan )?(tangan|jari)(ku)?$") { return Hasil("Mode tangan aktif. Tunjukkan tanganmu ke kamera.", lengkap: true, efek: { PusatTangan.shared.aturMode(true) }) }
        if cocokPola(t, "^(buka|tampilkan|atur|pengaturan) (" + T + ")$") { return Hasil("Membuka Kendali tangan.", lengkap: true, buka: Page.tangan.rawValue) }
        return nil
    }
}
