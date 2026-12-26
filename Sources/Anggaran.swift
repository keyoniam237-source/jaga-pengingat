import Foundation

// MARK: - Belanja & pengeluaran (item "budget"), bentuk datanya sama dengan Jagaku Web

struct BarangBelanja: Codable, Equatable {
    var id = UUID().uuidString.lowercased()
    var n = ""
    var p = 0.0
    init(n: String, p: Double) { self.n = n; self.p = p }
    enum CodingKeys: String, CodingKey { case id, n, p }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = c.v(.id, UUID().uuidString.lowercased()); n = c.v(.n, ""); p = flexNum(c, .p)
    }
}

struct DaftarBelanja: Codable, Equatable {
    var id = UUID().uuidString.lowercased()
    var name = "Belanja"
    var day = 7
    var items: [BarangBelanja] = []
    /// "yyyy-MM-dd": belanja pertama. Sebelum itu daftarnya belum dianggap jadwal hari ini.
    var mulai: String?
    enum CodingKeys: String, CodingKey { case id, name, day, items, mulai }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = c.v(.id, UUID().uuidString.lowercased()); name = c.v(.name, "Belanja"); day = c.v(.day, 7); items = c.v(.items, [])
        mulai = try? c.decodeIfPresent(String.self, forKey: .mulai)
    }
}

/// Centang: [harga saat dibeli, "yyyy-MM-dd"]
struct CentangBelanja: Codable, Equatable {
    var harga: Double
    var tgl: String
    init(harga: Double, tgl: String) { self.harga = harga; self.tgl = tgl }
    init(from d: Decoder) throws { var c = try d.unkeyedContainer(); harga = try c.decode(Double.self); tgl = try c.decode(String.self) }
    func encode(to e: Encoder) throws { var c = e.unkeyedContainer(); try c.encode(harga); try c.encode(tgl) }
}

struct CatatanKeluar: Codable, Equatable {
    var id = UUID().uuidString.lowercased()
    var k = "lain"
    var a = 0.0
    var d = ""
    var m = 1
    var n = ""
    init(k: String, a: Double, d: String, n: String) { self.k = k; self.a = a; self.d = d; self.n = n }
    enum CodingKeys: String, CodingKey { case id, k, a, d, m, n }
    init(from x: Decoder) throws {
        let c = try x.container(keyedBy: CodingKeys.self)
        id = c.v(.id, UUID().uuidString.lowercased()); k = c.v(.k, "lain"); a = flexNum(c, .a); d = c.v(.d, "")
        m = max(1, Int(flexNum(c, .m))); n = c.v(.n, "")
    }
}

struct Anggaran: Codable, Equatable {
    var lists: [DaftarBelanja] = []
    var ticks: [String: [String: CentangBelanja]] = [:]
    var plan: [String: [String: Double]] = [:]
    var log: [CatatanKeluar] = []
    var arsip: [String: [String: Double]] = [:]
    init() {}
    enum CodingKeys: String, CodingKey { case lists, ticks, plan, log, arsip }
    /// Ketat dengan sengaja: kalau ada bagian yang tidak terbaca, seluruh data ditolak
    /// supaya versi yang tidak lengkap tidak pernah menimpa data di server.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        lists = try c.decodeIfPresent([DaftarBelanja].self, forKey: .lists) ?? []
        ticks = try c.decodeIfPresent([String: [String: CentangBelanja]].self, forKey: .ticks) ?? [:]
        plan = try c.decodeIfPresent([String: [String: Double]].self, forKey: .plan) ?? [:]
        log = try c.decodeIfPresent([CatatanKeluar].self, forKey: .log) ?? []
        arsip = try c.decodeIfPresent([String: [String: Double]].self, forKey: .arsip) ?? [:]
    }

    static let kategori: [(id: String, nama: String)] = [("makan", "Makan"), ("gym", "Gym"), ("kopi", "Ngopi"), ("listrik", "Listrik"), ("kos", "Kos"), ("lain", "Lainnya")]
    static func nama(_ k: String) -> String { kategori.first { $0.id == k }?.nama ?? "Lainnya" }

    private static let fmt: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = Calendar(identifier: .gregorian); f.dateFormat = "yyyy-MM-dd"; return f
    }()
    static func tgl(_ d: Date) -> String { fmt.string(from: d) }
    static func bulanPlus(_ ym: String, _ n: Int) -> String {
        guard let y = Int(ym.prefix(4)), let m = Int(ym.suffix(2)) else { return ym }
        let t = y * 12 + m - 1 + n
        return String(format: "%04d-%02d", t / 12, t % 12 + 1)
    }

    /// Tanggal belanja yang sedang berjalan (kemarin sampai lima hari ke depan), sama dengan di web.
    static func tanggal(_ l: DaftarBelanja, now: Date) -> Date {
        let cal = Calendar.current
        var d = cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: now))!
        for _ in 0..<7 where cal.component(.weekday, from: d) != l.day { d = cal.date(byAdding: .day, value: 1, to: d)! }
        if let m = l.mulai.flatMap({ fmt.date(from: $0) }), m > d { return m }
        return d
    }
    static func kunci(_ l: DaftarBelanja, now: Date) -> String { l.id + "|" + tgl(tanggal(l, now: now)) }

    /// Daftar yang paling dekat: yang belum beres dan tanggalnya paling awal.
    func berikutnya(now: Date) -> DaftarBelanja? {
        let u = lists.sorted { Self.tanggal($0, now: now) < Self.tanggal($1, now: now) }
        return u.first { l in l.items.contains { ticks[Self.kunci(l, now: now)]?[$0.id] == nil } } ?? u.first
    }

    func keluar(_ ym: String) -> [String: Double] {
        var o = arsip[ym] ?? [:]
        for t in ticks.values { for v in t.values where v.tgl.hasPrefix(ym) { o["makan", default: 0] += v.harga } }
        for l in log { for j in 0..<l.m where Self.bulanPlus(String(l.d.prefix(7)), j) == ym { o[l.k, default: 0] += l.a / Double(l.m) } }
        return o
    }
    func budget(_ k: String, _ ym: String) -> Double {
        let p = plan[k] ?? [:], b = p.keys.sorted()
        guard let x = b.last(where: { $0 <= ym }) ?? b.first else { return 0 }
        return p[x] ?? 0
    }

    static func rp(_ v: Double) -> String {
        let n = Int(abs(v).rounded()); var s = String(n), o = ""
        while s.count > 3 { o = "." + s.suffix(3) + o; s = String(s.dropLast(3)) }
        return (v < 0 ? "-Rp" : "Rp") + s + o
    }
}
