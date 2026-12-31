import SwiftUI
import AppKit
import WebKit
import PDFKit
import UniformTypeIdentifiers

/// Koleksi buku milik pemakai. Berkasnya disalin ke folder Jagaku di Mac ini saja; tidak pernah diunggah.
final class RakBuku {
    static let shared = RakBuku()
    struct Isi: Codable { var id: String; var judul: String; var halaman: Int; var ke = 0; var warna: Int; var dibuka: Double = 0 }
    private(set) var buku: [Isi] = []
    static let perubahan = Notification.Name("jagaku.rakBuku")
    let folder: URL
    private var indeks: URL { folder.appendingPathComponent("rak.json") }

    init(folder f: URL? = nil) {
        folder = f ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Jagaku/Buku")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let d = try? Data(contentsOf: indeks), let b = try? JSONDecoder().decode([Isi].self, from: d) { buku = b }
    }
    private func simpan(_ kabari: Bool = true) {
        if let d = try? JSONEncoder().encode(buku) { try? d.write(to: indeks, options: .atomic) }
        if kabari { NotificationCenter.default.post(name: Self.perubahan, object: nil) }
    }
    func berkas(_ id: String) -> URL { folder.appendingPathComponent(id + ".pdf") }

    /// nil = berhasil, selain itu alasannya
    func tambah(_ u: URL) -> String? {
        let nama = u.deletingPathExtension().lastPathComponent
        guard let d = PDFDocument(url: u) else { return "\(nama) tidak bisa dibuka. Pastikan filenya PDF." }
        guard !d.isLocked else { return "\(nama) dikunci kata sandi, jadi belum bisa dibaca di sini." }
        guard d.pageCount > 0 else { return "\(nama) tidak punya halaman." }
        let j = Self.judul(nama, d.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String), id = UUID().uuidString.lowercased()
        if buku.contains(where: { $0.judul == j && $0.halaman == d.pageCount }) { return "\(j) sudah ada di rak." }
        do { try FileManager.default.copyItem(at: u, to: berkas(id)) } catch { return "\(nama) gagal disalin. Ruang simpan mungkin penuh." }
        buku.append(Isi(id: id, judul: j, halaman: d.pageCount, warna: buku.count)); simpan(); Kitab.siapkanSemua(self)
        return nil
    }
    static func judul(_ nama: String, _ meta: String?) -> String {
        if let m = meta?.trimmingCharacters(in: .whitespacesAndNewlines), m.count > 2, m.count < 90, m.range(of: #"\.(pdf|docx?|indd|qxd|pmd)$|^(untitled|microsoft|layout)"#, options: [.regularExpression, .caseInsensitive]) == nil { return m }
        let s = nama.replacingOccurrences(of: "_", with: " ").replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        return s.isEmpty ? "Tanpa judul" : s
    }
    func catat(_ id: String, _ ke: Int) {
        guard let i = buku.firstIndex(where: { $0.id == id }) else { return }
        buku[i].ke = max(0, min(ke, buku[i].halaman - 1)); buku[i].dibuka = Date().timeIntervalSince1970; simpan(false)
    }
    func ubahJudul(_ id: String, _ j: String) {
        let j = j.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !j.isEmpty, let i = buku.firstIndex(where: { $0.id == id }) else { return }
        buku[i].judul = String(j.prefix(90)); simpan()
    }
    func hapus(_ id: String) { buku.removeAll { $0.id == id }; try? FileManager.default.removeItem(at: berkas(id)); Kitab.buang(self, id); simpan() }
    var terakhir: Isi? { buku.filter { $0.dibuka > 0 }.max { $0.dibuka < $1.dibuka } ?? buku.last }
    /// "wa dilatuhu" dan "fikih" tetap ketemu "Al-Fiqh … wa Adillatuhu"
    private static func longgar(_ s: String) -> String {
        var h = ""; for c in s.lowercased().replacingOccurrences(of: #"fi[kq]ih|fi[kq]h"#, with: "fiqh", options: .regularExpression) where c.isLetter || c.isNumber { if h.last != c { h.append(c) } }; return h
    }
    func cari(_ q: String) -> Isi? {
        let l = Self.longgar(q); if l.count > 3, let b = buku.first(where: { Self.longgar($0.judul).contains(l) }) { return b }
        let k = q.lowercased().split(separator: " ").map(String.init).filter { $0.count > 1 }; guard !k.isEmpty else { return nil }
        let n = buku.map { b -> (Isi, Int) in let j = b.judul.lowercased(); return (b, k.filter { j.contains($0) }.count) }.max { $0.1 < $1.1 }
        return n.flatMap { $0.1 * 2 > k.count ? $0.0 : nil }
    }
}

/// Perintah untuk ruang baca, dari suara maupun ketikan
enum PerintahBuku: Equatable { case buka(String), lompat(Int), balik(Int), ayat(Int), tandai, rak }

struct RuangBacaPage: NSViewRepresentable {
    static let perintah = Notification.Name("jagaku.perintahBuku")
    /// Buku yang harus dibuka begitu halamannya siap
    static var antre: String?
    static weak var aktif: Otak?
    static var membaca: Bool { aktif?.terbuka != nil }
    var rak: RakBuku = .shared
    /// "quran" = langsung buka mushaf
    var mulai: String? = nil
    var kembali: () -> Void = {}

    func makeCoordinator() -> Otak { Otak(rak, kembali, mulai) }
    func makeNSView(context: Context) -> WKWebView {
        let k = WKWebViewConfiguration(); k.userContentController.add(Lemah(context.coordinator), name: "jarvis")
        let w = Web(frame: NSRect(x: 0, y: 0, width: 1060, height: 700), configuration: k); w.setValue(false, forKey: "drawsBackground")
        context.coordinator.pasang(w)
        let dir = WidgetAssets.directory.map { URL(fileURLWithPath: $0) } ?? Bundle.main.resourceURL ?? URL(fileURLWithPath: "/")
        let u = URL(fileURLWithPath: dir.appendingPathComponent("jarvis/buku.html").path)
        w.loadFileURL(u, allowingReadAccessTo: u.deletingLastPathComponent())
        return w
    }
    func updateNSView(_ w: WKWebView, context: Context) {}
    static func dismantleNSView(_ w: WKWebView, coordinator: Otak) { coordinator.lepas(); w.configuration.userContentController.removeScriptMessageHandler(forName: "jarvis") }

    /// Tombol panah langsung jalan tanpa harus klik dulu
    private final class Web: WKWebView {
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); DispatchQueue.main.async { [weak self] in self?.window?.makeFirstResponder(self) } }
    }
    private final class Lemah: NSObject, WKScriptMessageHandler {
        weak var tujuan: Otak?
        init(_ t: Otak) { tujuan = t }
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
            guard m.frameInfo.isMainFrame, m.frameInfo.request.url?.isFileURL == true, let k = m.body as? String else { return }
            tujuan?.pesan(k)
        }
    }

    final class Otak: NSObject {
        let rak: RakBuku, kembali: () -> Void
        private weak var web: WKWebView?
        private var pdf: PDFDocument?
        private(set) var terbuka: String?
        private var siap = false, pantau: [NSObjectProtocol] = []
        private let antrean = DispatchQueue(label: "jagaku.buku", qos: .userInitiated)
        private let mulai: String?
        init(_ r: RakBuku, _ k: @escaping () -> Void, _ m: String? = nil) { rak = r; kembali = k; mulai = m }

        func pasang(_ w: WKWebView) {
            web = w; RuangBacaPage.aktif = self
            pantau = [NotificationCenter.default.addObserver(forName: RakBuku.perubahan, object: nil, queue: .main) { [weak self] _ in self?.kirimRak() },
                      NotificationCenter.default.addObserver(forName: RuangBacaPage.perintah, object: nil, queue: .main) { [weak self] n in if let p = n.object as? PerintahBuku { self?.jalankan(p) } }]
        }
        func lepas() { pantau.forEach(NotificationCenter.default.removeObserver); pantau = []; if RuangBacaPage.aktif === self { RuangBacaPage.aktif = nil } }

        private func js(_ f: String, _ a: [Any]) {
            guard siap, let d = try? JSONSerialization.data(withJSONObject: a), let s = String(data: d, encoding: .utf8) else { return }
            web?.evaluateJavaScript("buku.\(f)(...\(s))", completionHandler: nil)
        }
        private func kirimRak() {
            let quran: [String: Any] = ["id": "quran", "j": "Al-Quran", "n": 604, "ke": 0, "warna": 2, "m": Double(Mushaf.posisi) / 6236]
            js("rak", [[quran] + rak.buku.sorted { ($0.dibuka, $0.warna) > ($1.dibuka, $1.warna) }.map { ["id": $0.id, "j": $0.judul, "n": $0.halaman, "ke": $0.ke, "warna": $0.warna, "m": $0.dibuka == 0 ? 0 : $0.ke + 2 >= $0.halaman ? 1 : max(0.02, Double($0.ke) / Double($0.halaman - 1))] as [String: Any] }, terbuka == nil])
        }
        func buka(_ id: String) {
            guard siap else { RuangBacaPage.antre = id; return }
            if id == "quran" || id.hasPrefix("ayat:") { bukaQuran(id.hasPrefix("ayat:") ? Int(id.dropFirst(5)) : nil); return }
            guard let b = rak.buku.first(where: { $0.id == id }) else { return }
            guard let d = PDFDocument(url: rak.berkas(id)), let h = d.page(at: min(1, d.pageCount - 1)) else { js("kabar", ["\(b.judul) tidak bisa dibuka. Hapus dari rak, lalu tambahkan lagi."]); return }
            pdf = d; terbuka = id; let u = Self.ukuran(h)
            js("bukaPdf", [["id": id, "j": b.judul, "n": d.pageCount, "ke": b.ke, "warna": b.warna, "rasio": Double(u.width / max(1, u.height))] as [String: Any]])
            rak.catat(id, b.ke)
        }
        private func bukaQuran(_ ayat: Int?) {
            if terbuka == "quran" { js("ayat", [ayat ?? min(6236, Mushaf.posisi + 1)]); return }
            guard let isi = Mushaf.data else { js("kabar", ["Data Al-Quran tidak bisa dibuka. Pasang ulang Jagaku."]); return }
            pdf = nil; terbuka = "quran"
            let q = Mushaf.catatan ?? "null"
            web?.evaluateJavaScript("buku.mushaf(\(isi),\(q),\(IbadahCenter.shared.pengingatQuran),\(ayat ?? 0))", completionHandler: nil)
        }
        func jalankan(_ p: PerintahBuku) {
            switch p {
            case .buka(let id): buka(id)
            case .lompat(let n): js("lompat", [n - 1])
            case .balik(let a): js("maju", [a])
            case .ayat(let v): js("ayat", [v])
            case .tandai: js("tandai", [])
            case .rak: terbuka = nil; pdf = nil; kirimRak()
            }
        }
        func pesan(_ k: String) {
            let a = k.split(separator: ":", maxSplits: 3).map(String.init)
            if a[0] == "siap" { siap = true; kirimRak(); if let i = RuangBacaPage.antre ?? mulai { RuangBacaPage.antre = nil; buka(i) }; return }
            if k.hasPrefix("buku:quran:") { Mushaf.simpan(String(k.dropFirst(11))); return }
            if k.hasPrefix("buku:ingat:") { IbadahCenter.shared.pengingatQuran = k.hasSuffix("1"); return }
            if a[0] == "bunyi", a.count > 1 { Bunyi(rawValue: a[1])?.main(); return }
            guard a[0] == "buku", a.count > 1 else { return }
            let id = a.count > 2 ? a[2] : ""
            switch a[1] {
            case "tutup": kembali()
            case "rak": terbuka = nil; pdf = nil; kirimRak()
            case "tambah": tambah()
            case "buka": buka(id)
            case "ke": if a.count > 3, let n = Int(a[3]), id == terbuka { rak.catat(id, n) }
            case "nama": if a.count > 3 { rak.ubahJudul(id, a[3]) }
            case "hapus": rak.hapus(id)
            case "hal": if a.count > 3, id == terbuka, let d = pdf { let p = a[3].split(separator: ":").compactMap { Int($0) }; if p.count == 2 { gambar(d, id, p[0], p[1], "gambar") } }
            case "sampul":
                antrean.async { [weak self] in guard let self = self, let d = PDFDocument(url: self.rak.berkas(id)) else { return }; self.render(d, id, 0, 420, "sampul") }
            default: break
            }
        }
        private func tambah() {
            let p = NSOpenPanel(); p.allowedContentTypes = [.pdf]; p.allowsMultipleSelection = true; p.prompt = "Tambahkan"; p.message = "Pilih buku PDF. Salinannya disimpan di Mac ini saja."
            p.begin { [weak self] r in
                guard r == .OK, let self = self else { return }
                let salah = p.urls.compactMap { self.rak.tambah($0) }
                if let s = salah.first { self.js("kabar", [s]) }
            }
        }

        // MARK: Menggambar halaman PDF

        static func ukuran(_ h: PDFPage) -> NSSize { let b = h.bounds(for: .cropBox); return h.rotation % 180 == 0 ? b.size : NSSize(width: b.height, height: b.width) }
        private func gambar(_ d: PDFDocument, _ id: String, _ i: Int, _ l: Int, _ f: String) { antrean.async { [weak self] in self?.render(d, id, i, l, f) } }
        private func render(_ d: PDFDocument, _ id: String, _ i: Int, _ lebar: Int, _ f: String) {
            autoreleasepool {
                guard let h = d.page(at: i), let (data, warna) = Self.jpeg(h, min(2200, max(200, lebar))) else { return }
                let s = "data:image/jpeg;base64," + data.base64EncodedString()
                DispatchQueue.main.async { [weak self] in self?.js(f, [id, i, s, warna]) }
            }
        }
        /// Gambar halaman, dan apakah isinya berwarna (foto atau sampul) sehingga tidak boleh dibalik warnanya di mode malam
        static func jpeg(_ h: PDFPage, _ lebar: Int) -> (Data, Bool)? {
            let u = ukuran(h); guard u.width > 0, u.height > 0 else { return nil }
            let t = min(4000, Int((CGFloat(lebar) * u.height / u.width).rounded()))
            guard let r = CGColorSpace(name: CGColorSpace.sRGB), let c = CGContext(data: nil, width: lebar, height: t, bitsPerComponent: 8, bytesPerRow: lebar * 4, space: r, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
            c.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: lebar, height: t))
            c.interpolationQuality = .high; c.scaleBy(x: CGFloat(lebar) / u.width, y: CGFloat(t) / u.height); h.draw(with: .cropBox, to: c)
            guard let g = c.makeImage(), let p = c.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
            var n = 0, w = 0
            for y in stride(from: 0, to: t, by: max(1, t / 60)) { for x in stride(from: 0, to: lebar, by: max(1, lebar / 40)) {
                let o = (y * lebar + x) * 4, a = Int(p[o]), b = Int(p[o + 1]), e = Int(p[o + 2]); n += 1
                if max(a, b, e) - min(a, b, e) > 40 { w += 1 }
            } }
            guard let j = NSBitmapImageRep(cgImage: g).representation(using: .jpeg, properties: [.compressionFactor: 0.86]) else { return nil }
            return (j, w * 5 > n)
        }
    }
}

/// Data dan tanda bacaan Al-Quran, tersimpan di tempat yang sama dengan sebelumnya
enum Mushaf {
    static let data: String? = try? String(contentsOf: IbadahCenter.folder.appendingPathComponent("quran.json"), encoding: .utf8)
    static let surah: [(nama: String, ayat: Int)] = {
        guard let d = data?.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let s = o["S"] as? [[Any]] else { return [] }
        return s.compactMap { r in guard r.count > 3, let n = r[1] as? String, let a = r[3] as? Int else { return nil }; return (n, a) }
    }()
    static let juz: [Int] = {
        guard let d = data?.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return [] }
        return o["J"] as? [Int] ?? []
    }()
    /// JSON yang sudah diperiksa, aman ditempel ke halaman
    static var catatan: String? {
        guard let s = UserDefaults.standard.string(forKey: "ibadah.quran"), let d = s.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let r = try? JSONSerialization.data(withJSONObject: o) else { return nil }
        return String(data: r, encoding: .utf8)
    }
    static var posisi: Int {
        guard let d = catatan?.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return 0 }
        return max(0, min(6236, o["pos"] as? Int ?? 0))
    }
    static func simpan(_ s: String) {
        guard let d = s.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: String], let q = o["data"] else { return }
        let ud = UserDefaults.standard; ud.set(q, forKey: "ibadah.quran"); ud.set(o["lanjut"] ?? "", forKey: "ibadah.lanjut"); ud.set(o["beres"] ?? "", forKey: "ibadah.beres")
        IbadahCenter.shared.muatCatatanQuran()
    }
    /// Nama surah dari ucapan; ejaan yang mirip tetap ketemu ("yasin", "al mulk", "arrahman")
    static func cari(_ q: String) -> (nama: String, ayat: Int)? {
        func rapi(_ s: String) -> String { var r = ""; for c in s.lowercased().replacingOccurrences(of: "sy", with: "s").replacingOccurrences(of: "sh", with: "s").replacingOccurrences(of: "dz", with: "z") where c.isLetter && c.isASCII { if r.last != c { r.append(c) } }; return r }
        func inti(_ s: String) -> String { let k = s.lowercased().split(whereSeparator: { $0 == "-" || $0 == " " }).map(String.init); return rapi(k.count > 1 && k[0].count <= 3 && k[0].hasPrefix("a") ? k.dropFirst().joined() : k.joined()) }
        func jarak(_ a: [Character], _ b: [Character]) -> Int {
            var p = Array(0...b.count); for i in 0..<a.count { var c = [i + 1]; for j in 0..<b.count { c.append(min(p[j] + (a[i] == b[j] ? 0 : 1), p[j + 1] + 1, c[j] + 1)) }; p = c }; return p[b.count]
        }
        let a = rapi(q), b = inti(q); guard a.count > 1 else { return nil }
        if let s = surah.first(where: { rapi($0.nama) == a || inti($0.nama) == b }) { return s }
        let n = surah.map { ($0, min(jarak(Array(rapi($0.nama)), Array(a)), jarak(Array(inti($0.nama)), Array(b)))) }.min { $0.1 < $1.1 }
        return n.flatMap { $0.1 <= (b.count < 5 ? 1 : 2) ? $0.0 : nil }
    }
}

extension AppCommand {
    static func perintahBuku(_ t: String) -> Hasil? {
        func kirim(_ p: PerintahBuku) { DispatchQueue.main.async { NotificationCenter.default.post(name: RuangBacaPage.perintah, object: p) } }
        func buka(_ b: RakBuku.Isi) -> Hasil {
            Hasil("Membuka \(b.judul), halaman \(b.ke + 1).", lengkap: true, buka: Page.buku.rawValue, efek: { if let a = RuangBacaPage.aktif { a.buka(b.id) } else { RuangBacaPage.antre = b.id } })
        }
        let kosong = Hasil("Rak bukunya masih kosong. Klik Tambah buku, lalu pilih file PDF.", lengkap: true, jawab: true, buka: Page.buku.rawValue)
        func quran(_ say: String, _ v: Int?) -> Hasil {
            let id = v.map { "ayat:\($0)" } ?? "quran"
            return Hasil(say, lengkap: true, buka: RuangBacaPage.aktif == nil ? Page.quran.rawValue : nil, efek: { if let a = RuangBacaPage.aktif { a.buka(id) } else { RuangBacaPage.antre = id } })
        }
        if cocokPola(t, #"^(aku |saya )?(mau |ingin )?(lanjut|lanjutkan|lanjutin|terusin|teruskan|buka|baca)( aku| saya)?( baca| membaca| ngaji)? (quran|qur'an|al quran|mushaf|ngaji)( tadi| kemarin| terakhir)?$"#) { return quran("Membuka Al-Quran.", nil) }
        if let g = grup(t, #"^(?:aku |saya )?(?:mau |ingin )?(?:buka |baca |ke |lanjut )?(?:quran )?(?:surah|surat) (.+)$"#), let q = g[1], let s = Mushaf.cari(q) { return quran("Surah \(s.nama).", s.ayat) }
        if let g = grup(t, #"^(?:buka |baca |ke )?(?:quran )?juz (?:ke )?(\d{1,2})$"#), let n = g[1].flatMap({ Int($0) }), (1...30).contains(n), Mushaf.juz.count == 30 { return quran("Juz \(n).", Mushaf.juz[n - 1]) }
        if cocokPola(t, #"^(aku |saya )?(mau |ingin )?(lanjut|lanjutkan|lanjutin|terusin|teruskan)( aku| saya)? (baca|membaca|bacaan)( buku| novel)?( tadi| ku| kemarin| terakhir)?$"#) {
            guard let b = RakBuku.shared.terakhir else { return kosong }; return buka(b)
        }
        if cocokPola(t, #"^(buka|tampilkan|lihat|ke) (rak buku|rak kitab|ruang baca|rak|koleksi buku|buku ku|bukuku|buku saya|buku)$"#) {
            return Hasil("Ini rak bukumu.", lengkap: true, buka: Page.buku.rawValue, efek: { kirim(.rak) })
        }
        if let g = grup(t, #"^(?:aku |saya )?(?:mau |ingin )?(?:buka|baca|bacakan|lanjut baca) (?:buku |novel |kitab |(?=.*dil+atuhu))(.+)$"#), let q = g[1], let b = RakBuku.shared.cari(q) { return buka(b) }
        guard let a = RuangBacaPage.aktif, a.terbuka != nil else { return nil }   // sisanya hanya saat ada buku yang terbuka
        if cocokPola(t, #"^((ke )?(halaman|lembar) (berikutnya|selanjutnya|depan)|(balik|buka)( ke)? halaman( berikutnya| selanjutnya)?|lanjut halaman|berikutnya|selanjutnya)$"#) { return Hasil("Oke.", lengkap: true, efek: { kirim(.balik(1)) }) }
        if cocokPola(t, #"^(((balik |kembali )?ke )?(halaman|lembar) (sebelumnya|sebelum|tadi)|mundur( satu| 1)?( halaman)?|sebelumnya)$"#) { return Hasil("Oke.", lengkap: true, efek: { kirim(.balik(-1)) }) }
        if let g = grup(t, #"^(?:buka |ke |lompat ke |pindah ke )?halaman (?:ke )?(\d{1,4})$"#), let n = g[1].flatMap({ Int($0) }) { return Hasil("Halaman \(n).", lengkap: true, efek: { kirim(.lompat(n)) }) }
        if a.terbuka == "quran", cocokPola(t, #"^(tandai|tandain|tandakan)( sampai| sampe)?( sini| di sini| halaman ini| ayat ini)?$"#) { return Hasil("Bacaanmu sudah aku tandai.", lengkap: true, efek: { kirim(.tandai) }) }
        if cocokPola(t, #"^(tutup|simpan) (quran|mushaf|buku|bukunya|novel|novelnya)$"#) { return Hasil("Halamannya sudah aku tandai.", lengkap: true, efek: { kirim(.rak) }) }
        return nil
    }
}
