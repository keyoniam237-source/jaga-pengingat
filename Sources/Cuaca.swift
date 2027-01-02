import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Prakiraan cuaca resmi BMKG (per 3 jam, 3 hari ke depan) untuk kota yang dipilih di pengaturan sholat.
/// Hasil terakhir disimpan, jadi tetap tampil saat internet mati selama prakiraannya masih berlaku.
enum Cuaca {
    struct Jam: Codable, Equatable { var ts: Double; var t: Int; var kode: Int; var ket: String; var angin: Double?; var arah: Double?; var awan: Double?; var lembap: Double? }
    struct Simpanan: Codable { var kota: String; var tempat: String; var diambil: Double; var jam: [Jam] }
    struct Ringkas { var kode: Int; var min: Int; var max: Int; var ket: String; var slot: [(nama: String, jam: Jam)] }

    /// Kode wilayah Kemendagri. Hasilnya selalu dicocokkan dengan koordinat, jadi kode yang keliru tidak akan terpakai.
    static let kodeKota: [String: String] = [
        "Banda Aceh": "11.71", "Lhokseumawe": "11.73", "Medan": "12.71", "Pematangsiantar": "12.72", "Padang": "13.71", "Bukittinggi": "13.75", "Pekanbaru": "14.71", "Dumai": "14.72",
        "Batam": "21.71", "Tanjung Pinang": "21.72", "Jambi": "15.71", "Palembang": "16.71", "Bengkulu": "17.71", "Bandar Lampung": "18.71", "Pangkal Pinang": "19.71", "Serang": "36.73",
        "Tangerang": "36.71", "Jakarta": "31.71", "Bekasi": "32.75", "Depok": "32.76", "Bogor": "32.71", "Sukabumi": "32.72", "Bandung": "32.73", "Cirebon": "32.74", "Tasikmalaya": "32.78",
        "Tegal": "33.76", "Semarang": "33.74", "Solo": "33.72", "Yogyakarta": "34.71", "Magelang": "33.71", "Madiun": "35.77", "Kediri": "35.71", "Surabaya": "35.78", "Malang": "35.73",
        "Pontianak": "61.71", "Singkawang": "61.72", "Palangka Raya": "62.71", "Denpasar (Bali)": "51.71", "Mataram (Lombok)": "52.71", "Bima": "52.72", "Kupang": "53.71", "Banjarmasin": "63.71",
        "Balikpapan": "64.71", "Samarinda": "64.72", "Tarakan": "65.71", "Makassar": "73.71", "Parepare": "73.72", "Palu": "72.71", "Kendari": "74.71", "Gorontalo": "75.71", "Manado": "71.71",
        "Ambon": "81.71", "Ternate": "82.71", "Jayapura": "91.71"]
    static let perubahan = Notification.Name("jagaCuaca")
    private static let laci = "cuaca.bmkg"
    private static var sibuk = false, cobaLagi = Date.distantPast
    private static var ingatan: Simpanan?

    static func jarak(_ a: (Double, Double), _ b: (Double, Double)) -> Double {   // km
        let r = Double.pi / 180, x = (b.1 - a.1) * r * cos((a.0 + b.0) / 2 * r), y = (b.0 - a.0) * r
        return 6371 * (x * x + y * y).squareRoot()
    }
    /// Kota terdekat yang punya kode; paling jauh 45 km supaya prakiraannya masih masuk akal.
    static func kota(_ p: PrayerSettings) -> (nama: String, kode: String)? {
        CityPreset.all.compactMap { k in kodeKota[k.name].map { (k.name, $0, jarak((p.latitude, p.longitude), (k.lat, k.lon))) } }
            .filter { $0.2 < 45 }.min { $0.2 < $1.2 }.map { ($0.0, $0.1) }
    }

    static func urai(_ d: Data) -> (tempat: String, lat: Double, lon: Double, jam: [Jam])? {
        guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let l = j["lokasi"] as? [String: Any], let isi = (j["data"] as? [[String: Any]])?.first?["cuaca"] as? [[[String: Any]]] else { return nil }
        func angka(_ x: Any?) -> Double? { (x as? NSNumber)?.doubleValue ?? (x as? String).flatMap(Double.init) }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let jam: [Jam] = isi.flatMap { $0 }.compactMap { r in
            guard let s = r["utc_datetime"] as? String, let t = f.date(from: s), let c = angka(r["t"]), let k = angka(r["weather"]) else { return nil }
            return Jam(ts: t.timeIntervalSince1970, t: Int(c.rounded()), kode: Int(k), ket: r["weather_desc"] as? String ?? "", angin: angka(r["ws"]), arah: angka(r["wd_deg"]), awan: angka(r["tcc"]), lembap: angka(r["hu"]))
        }.sorted { $0.ts < $1.ts }
        guard !jam.isEmpty, let la = angka(l["lat"]), let lo = angka(l["lon"]) else { return nil }
        return (l["kotkab"] as? String ?? "", la, lo, jam)
    }

    static func tersimpan(_ p: PrayerSettings) -> Simpanan? {
        if ingatan == nil, let d = UserDefaults.standard.data(forKey: laci) { ingatan = try? JSONDecoder().decode(Simpanan.self, from: d) }
        guard let s = ingatan, s.kota == kota(p)?.nama else { return nil }
        return s
    }
    /// BMKG hanya mengirim jam yang belum lewat; jam sebelumnya diambil dari simpanan supaya cuaca hari ini tetap utuh sampai malam.
    static func gabung(_ s: Simpanan, _ now: Date) -> Simpanan {
        guard let l = ingatan, l.kota == s.kota, let awal = s.jam.first?.ts else { return s }
        var b = s; b.jam = l.jam.filter { $0.ts < awal && $0.ts > now.timeIntervalSince1970 - 36 * 3600 } + s.jam
        return b
    }
    static func simpan(_ s: Simpanan) { ingatan = s; if let d = try? JSONEncoder().encode(s) { UserDefaults.standard.set(d, forKey: laci) } }

    /// Aman dipanggil sesering apa pun: mengambil lagi hanya kalau sudah lebih dari 2 jam (gagal: coba lagi 5 menit kemudian).
    static func segarkan(_ p: PrayerSettings, now: Date = Date()) {
        guard !sibuk, now > cobaLagi, let k = kota(p) else { return }
        if let s = tersimpan(p), now.timeIntervalSince1970 - s.diambil < 2 * 3600 { return }
        sibuk = true; cobaLagi = now.addingTimeInterval(300)
        ambil(k, (p.latitude, p.longitude), ["01.1001", "02.1001", "03.1001", "01.1002", "04.1001"]) { s in
            DispatchQueue.main.async { sibuk = false; if let s = s { simpan(gabung(s, now)); NotificationCenter.default.post(name: perubahan, object: nil) } }
        }
    }
    static func ambil(_ k: (nama: String, kode: String), _ titik: (Double, Double), _ sisa: [String], _ selesai: @escaping (Simpanan?) -> Void) {
        guard let u = sisa.first, let url = URL(string: "https://www.bmkg.go.id/publik/cuaca/\(k.kode).\(u)") else { return selesai(nil) }
        var r = URLRequest(url: url, timeoutInterval: 20); r.setValue("Jagaku/1.0 (Mac; jagapatner.my.id)", forHTTPHeaderField: "User-Agent"); r.setValue("application/json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: r) { d, _, e in
            if e != nil { return selesai(nil) }
            if let d = d, let h = urai(d), jarak((h.lat, h.lon), titik) < 70 { return selesai(Simpanan(kota: k.nama, tempat: h.tempat, diambil: Date().timeIntervalSince1970, jam: h.jam)) }
            ambil(k, titik, Array(sisa.dropFirst()), selesai)
        }.resume()
    }

    // MARK: Ringkasan

    static func parah(_ k: Int) -> Int { k >= 95 || k == 17 ? 6 : k == 65 ? 5 : k == 63 ? 4 : k == 60 || k == 61 || k == 80 ? 3 : 0 }
    static func kini(_ s: Simpanan, _ now: Date) -> Jam? {
        let t = now.timeIntervalSince1970
        return s.jam.min { abs($0.ts + 5400 - t) < abs($1.ts + 5400 - t) }.flatMap { abs($0.ts + 5400 - t) <= 3 * 3600 ? $0 : nil }
    }
    static func pada(_ s: Simpanan, _ hari: Date, _ cal: Calendar = .current) -> [Jam] { s.jam.filter { cal.isDate(Date(timeIntervalSince1970: $0.ts), inSameDayAs: hari) } }

    static func ringkas(_ s: Simpanan, _ hari: Date, dari: Date? = nil) -> Ringkas? {
        let cal = Calendar.current, semua = pada(s, hari, cal), j = semua.filter { x in dari.map { x.ts + 3 * 3600 > $0.timeIntervalSince1970 } ?? true }
        guard dari != nil || semua.count >= 3, !j.isEmpty else { return nil }   // hari ini: sisa satu jam pun tetap berguna
        func h(_ x: Jam) -> Int { cal.component(.hour, from: Date(timeIntervalSince1970: x.ts)) }
        let siang = j.filter { h($0) >= 5 }, p = siang.isEmpty ? j : siang
        var kode: Int, ket: String
        if let b = p.max(by: { parah($0.kode) < parah($1.kode) }), parah(b.kode) > 0 {
            kode = b.kode; ket = b.ket.isEmpty ? "Hujan" : b.ket.prefix(1).uppercased() + b.ket.dropFirst().lowercased()
            var w: [String] = []
            for x in p where parah(x.kode) > 0 { let n = h(x) < 11 ? "pagi" : h(x) < 15 ? "siang" : h(x) < 18 ? "sore" : "malam"; if w.last != n { w.append(n) } }
            ket += w.count > 3 ? " sepanjang hari" : w.count == 3 ? " \(w[0]) sampai \(w[2])" : " " + w.joined(separator: " dan ")
        } else {
            // tidak ada hujan: yang paling sering muncul
            let n = Dictionary(grouping: p.filter { h($0) < 19 }.isEmpty ? p : p.filter { h($0) < 19 }, by: \.kode).max { ($0.value.count, $0.key) < ($1.value.count, $1.key) }!.value[0]
            kode = n.kode; ket = n.ket.isEmpty ? "Berawan" : n.ket.prefix(1).uppercased() + n.ket.dropFirst().lowercased()
        }
        let slot: [(String, Jam)] = [("Pagi", 7), ("Siang", 13), ("Sore", 16), ("Malam", 19)].compactMap { n, jam in
            semua.min { abs(h($0) - jam) < abs(h($1) - jam) }.flatMap { abs(h($0) - jam) <= 2 ? (n, $0) : nil } }
        return Ringkas(kode: kode, min: semua.map(\.t).min()!, max: semua.map(\.t).max()!, ket: ket, slot: slot.map { (nama: $0.0, jam: $0.1) })
    }

    /// Slide cuaca per 3 jam: [keterangan, jam, on = sekarang, kode, suhu, malam]
    static func kartu(_ s: Simpanan, _ hari: Date, _ nama: String, _ now: Date) -> AppCommand.Kartu? {
        let cal = Calendar.current, ini = cal.isDate(hari, inSameDayAs: now)
        guard let r = ringkas(s, hari, dari: ini ? now : nil) else { return nil }
        let isi = pada(s, hari).filter { !ini || $0.ts + 3 * 3600 > now.timeIntervalSince1970 }, skrg = ini ? kini(s, now)?.ts : nil
        return .init(judul: "Cuaca \(nama)", sub: "\(r.ket), \(r.min == r.max ? "\(r.min)" : "\(r.min)–\(r.max)")°. Sumber: BMKG, \(s.kota)", jenis: "cuaca", baris: isi.map { baris($0, $0.ts == skrg) })
    }
    private static func baris(_ x: Jam, _ kini: Bool) -> [String] {
        let h = Calendar.current.component(.hour, from: Date(timeIntervalSince1970: x.ts))
        return [x.ket, AppCommand.pukul(h, 0), kini ? "on" : "", "\(x.kode)", "\(x.t)", h >= 18 || h < 5 ? "1" : ""]
    }

    /// Keadaan sekarang untuk peta cuaca: angka BMKG per 3 jam disesuaikan ke menit ini. Hujannya nanti diputuskan radar.
    static func peta(_ s: Simpanan, _ p: PrayerSettings, _ now: Date) -> [String: Any]? {
        let t = now.timeIntervalSince1970
        guard let k = kini(s, now), let kt = CityPreset.all.first(where: { $0.name == s.kota }) else { return nil }
        let a = s.jam.last { $0.ts <= t } ?? k, b = s.jam.first { $0.ts > t } ?? k, u = b.ts > a.ts ? min(1, max(0, (t - a.ts) / (b.ts - a.ts))) : 0
        func di(_ x: Double?, _ y: Double?) -> Double? { x.flatMap { x in y.map { x + ($0 - x) * u } } ?? x ?? y }
        let r = Double.pi / 180, sn = di(a.arah.map { sin($0 * r) }, b.arah.map { sin($0 * r) }) ?? 0, cs = di(a.arah.map { cos($0 * r) }, b.arah.map { cos($0 * r) }) ?? 1
        var o: [String: Any] = ["nama": kt.name.replacingOccurrences(of: #"\s*\(.*\)"#, with: "", options: .regularExpression), "lat": kt.lat, "lon": kt.lon, "suhu": di(Double(a.t), Double(b.t)) ?? Double(k.t),
                                "kode": k.kode, "ket": k.ket.prefix(1).uppercased() + k.ket.dropFirst().lowercased(), "hujanP": parah(k.kode) > 0,
                                "awan": di(a.awan, b.awan) ?? (k.kode <= 1 ? 15 : k.kode == 2 ? 45 : 90), "angin": di(a.angin, b.angin) ?? 4, "arah": (atan2(sn, cs) / r + 360).truncatingRemainder(dividingBy: 360),
                                "jam": s.jam.filter { $0.ts + 3 * 3600 > t }.prefix(7).map { baris($0, $0.ts == k.ts) }]
        if let l = di(a.lembap, b.lembap) { o["lembap"] = l }
        if jarak((p.latitude, p.longitude), (kt.lat, kt.lon)) > 0.3 { o["saya"] = [p.latitude, p.longitude] }
        return o
    }

    /// Isi untuk layar bola: cuaca jam ini (efek langit) dan cuaca hari ini (ikon yang mengorbit).
    static func layar(_ p: PrayerSettings, _ now: Date) -> [String: Any]? {
        guard let s = tersimpan(p) else { return nil }
        var o: [String: Any] = [:]
        if let k = kini(s, now) { o["kini"] = k.kode }
        if let r = ringkas(s, now, dari: now), let ka = kartu(s, now, "hari ini", now) {
            let h = Calendar.current.component(.hour, from: now), suhu = kini(s, now)?.t ?? r.max
            o["hari"] = ["suhu": suhu, "kode": r.kode, "malam": h >= 18 || h < 5, "teks": "\(suhu)°, \(r.ket.lowercased())",
                         "kartu": ["judul": ka.judul, "sub": ka.sub, "jenis": ka.jenis, "baris": ka.baris] as [String: Any]] as [String: Any]
        }
        if let k = peta(s, p, now) { o["peta"] = k }
        return o.isEmpty ? nil : o
    }
}

extension AppCommand {
    /// Peta cuaca sedang tampil di layar utama: perintah pendek seperti "perkecil" dan "tutup" dianggap untuk peta
    static var petaTampil = false

    /// "tampilkan cuaca melalui peta", "peta cuaca Indonesia", "daerah mana yang hujan", "zoom out", "tutup peta".
    /// Jenis kartunya "peta:<pandangan>"; layar yang menentukan gerak kameranya.
    static func perintahPeta(_ c: AppConfig, _ t: String, _ now: Date) -> Hasil? {
        let peta = ada(t, "peta|petanya|map|maps|mapsnya"), cuaca = ada(t, "cuaca|cuacanya|hujan|hujannya|awan|mendung")
        let menjauh = cocokPola(t, #"\b(zoom ?out|zoomout|perkecil|kecilin|kecilkan|jauhkan|jauhin|mundurkan|mundurin|lebih jauh)\b"#), mendekat = cocokPola(t, #"\b(zoom ?in|zoomin|perbesar|besarin|besarkan|dekatkan|dekatin|lebih dekat)\b"#)
        let daerah = cocokPola(t, #"\b(daerah|kota|wilayah|pulau|provinsi)( apa| mana| apa saja| mana saja| apa aja| mana aja)? (yang )?(lagi |sedang )?(kena |turun )?hujan\b|\bmana (saja |aja )?yang (lagi |sedang )?(kena |turun )?hujan\b|\bhujan(nya)? (di )?(daerah |kota |wilayah )?mana( saja| aja)?\b"#)
        let sekarang = cocokPola(t, #"\bcuaca(nya)? (sekarang|saat ini)\b"#), lain = ada(t, "besok|lusa|ingatkan|ingetin|ingatin|catat|tambah|tambahkan|jadwalkan|tugas|youtube|google")
        // "tampilkan pesawat", "pesawat yang lewat", "lihat pesawat di peta", "sembunyikan pesawat"
        if !lain, cocokPola(t, #"\b(pesawat|pesawatnya)\b"#), !ada(t, "tiket|harga|jadwal|jam|mode|beli|pesan|kemarin") {
            let mati = cocokPola(t, #"\b(sembunyikan|sembunyiin|matikan|matiin|hilangkan|hilangin|tutup)\b"#)
            guard !mati || petaTampil else { return nil }
            if mati || petaTampil || peta || cocokPola(t, #"^(tolong |coba )?(tampilkan|tampilin|lihat|lihatkan|lihatin|buka|nyalakan|mana|ada|cek) .*pesawat|pesawat(nya)? .*(lewat|terbang|di atas|sekarang)"#) {
                guard let s = Cuaca.tersimpan(c.prayer), var k = Cuaca.kartu(s, now, "hari ini", now) else { return nil }
                k.jenis = mati ? "peta:pesawat:mati" : "peta:pesawat"
                return Hasil(mati ? "Pesawatnya aku sembunyikan." : "Ini pesawat yang sedang terbang. Klik salah satu untuk melihat tujuannya.", lengkap: true, jawab: true, kartu: k)
            }
        }
        guard !lain, peta && (cuaca || menjauh || mendekat || petaTampil || cocokPola(t, #"^(tolong |coba )?(tampilkan|tampilin|buka|bukain|lihat|lihatkan) (peta|petanya)( indonesia| pulau| kota)?( dong| ya)?$"#)) || daerah || sekarang || petaTampil && (menjauh || mendekat || cocokPola(t, "^(tutup|tutupin|kembali)$")) else { return nil }
        if petaTampil || peta, cocokPola(t, "^(tolong |coba )?(tutup|tutupin|matikan|hilangkan|kembali)( |$)") { return Hasil("Petanya aku tutup.", lengkap: true, jawab: true, kartu: Kartu(judul: "Peta", jenis: "peta:tutup")) }
        guard let s = Cuaca.tersimpan(c.prayer), var k = Cuaca.kartu(s, now, "hari ini", now) else { return nil }
        let v = daerah || ada(t, "indonesia|nusantara|nasional") ? "indonesia" : menjauh ? "jauh" : mendekat ? "dekat" : ada(t, "pulau|jawa") ? "pulau" : petaTampil && ada(t, "kota") ? "kota" : ""
        k.jenis = "peta" + (v.isEmpty ? "" : ":" + v)
        let say = ["indonesia": "Ini pantauan hujan di seluruh Indonesia.", "jauh": "Petanya aku jauhkan.", "dekat": "Petanya aku dekatkan.", "pulau": "Ini cuaca di sekitar \(s.kota)."][v] ?? "Ini cuaca sekarang di \(s.kota)."
        return Hasil(say, lengkap: !cocokPola(t, "(peta|maps|map|cuaca)$"), jawab: true, kartu: k)
    }

    /// "cuaca besok", "cuaca hari ini", "besok hujan nggak"
    static func perintahCuaca(_ c: AppConfig, _ t: String, _ now: Date) -> Hasil? {
        if let h = perintahPeta(c, t, now) { return h }
        guard ada(t, "cuaca|cuacanya|hujan|mendung|ramalan cuaca|prakiraan cuaca"), !ada(t, "ingatkan|ingetin|ingatin|catat|tambah|tambahkan|jadwalkan|tugas|buka|cari") else { return nil }
        let cal = Calendar.current, awal = cal.startOfDay(for: now), n = ada(t, "lusa") ? 2 : ada(t, "besok|besoknya") ? 1 : 0
        let hari = cal.date(byAdding: .day, value: n, to: awal)!, nama = ["hari ini", "besok", "lusa"][n]
        guard let s = Cuaca.tersimpan(c.prayer) else {
            Cuaca.segarkan(c.prayer, now: now)
            return Hasil(Cuaca.kota(c.prayer) == nil ? "Prakiraan BMKG untuk \(c.prayer.city) belum tersedia di Jagaku." : "Prakiraan cuacanya sedang diambil dari BMKG. Pastikan ada internet, lalu tanya lagi sebentar lagi.", lengkap: true, jawab: true)
        }
        guard let r = Cuaca.ringkas(s, hari, dari: n == 0 ? now : nil) else { return Hasil("Prakiraan untuk \(nama) belum keluar dari BMKG.", lengkap: true, jawab: true) }
        return Hasil("Cuaca \(nama) di \(s.kota): \(r.ket.lowercased()), \(r.min) sampai \(r.max) derajat.", lengkap: ada(t, "hari ini|besok|besoknya|lusa"), jawab: true,
                     kartu: Cuaca.kartu(s, hari, nama, now))
    }
}
