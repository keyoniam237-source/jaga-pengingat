import Foundation

/// Bahan peta cuaca sekarang: jalan dan relief kota, pantauan hujan RainViewer (tiap 10 menit; untuk Indonesia berupa perkiraan, bukan radar darat), dan foto awan satelit Himawari dari NASA GIBS.
/// Yang dikirim ke luar hanya nomor petak peta di sekitar kota, tanpa data pemakai.
enum PetaCuaca {
    private static let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Jagaku/Peta")
    private static let sesi: URLSession = { let c = URLSessionConfiguration.default; c.timeoutIntervalForRequest = 25; c.httpAdditionalHeaders = ["User-Agent": "Jagaku/1.0 (Mac; jagapatner.my.id)"]; return URLSession(configuration: c) }()

    static let kotaBesar: [[Any]] = ["Banda Aceh", "Medan", "Padang", "Pekanbaru", "Palembang", "Bandar Lampung", "Jakarta", "Bandung", "Cirebon", "Tegal", "Semarang", "Solo", "Yogyakarta", "Surabaya", "Malang", "Jember", "Banyuwangi",
                                     "Denpasar (Bali)", "Mataram (Lombok)", "Bima", "Kupang", "Pontianak", "Banjarmasin", "Balikpapan", "Samarinda", "Makassar", "Palu", "Kendari", "Manado", "Ambon", "Ternate", "Jayapura"]
        .compactMap { n in CityPreset.all.first { $0.name == n }.map { [n.components(separatedBy: " (")[0], $0.lat, $0.lon] } }

    /// Jejak unduhan terakhir, untuk tes
    static var catatan = ""
    static func pusat(_ p: PrayerSettings) -> CityPreset? { Cuaca.kota(p).flatMap { k in CityPreset.all.first { $0.name == k.nama } } }
    static func slug(_ s: String) -> String { s.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: "-") }

    /// Peta kota (JSON), diunduh sekali lalu disimpan 60 hari. nil = kota ini belum ada petanya atau sedang tidak ada internet.
    static func kota(_ k: CityPreset, _ selesai: @escaping (String?) -> Void) {
        let n = slug(k.name) + ".json", f = folder.appendingPathComponent(n)
        func baca() -> String? { (try? Data(contentsOf: f)).flatMap { d in (try? JSONSerialization.jsonObject(with: d) as? [String: Any]) != nil ? String(data: d, encoding: .utf8) : nil } }
        DispatchQueue.global(qos: .userInitiated).async {
            let umur = ((try? FileManager.default.attributesOfItem(atPath: f.path))?[.modificationDate] as? Date).map { Date().timeIntervalSince($0) } ?? .infinity
            if umur < 60 * 86400, let j = baca() { return DispatchQueue.main.async { selesai(j) } }
            // GitHub kadang membatasi unduhan; jsDelivr menyajikan salinan cabang yang sama
            func unduh(_ sisa: [String]) {
                guard let u = sisa.first.flatMap(URL.init(string:)) else { let j = baca(); catatan += " selesai:\(j?.count ?? -1)"; return DispatchQueue.main.async { selesai(j) } }
                sesi.dataTask(with: u) { d, r, e in
                    catatan += " \(u.host ?? ""):\((r as? HTTPURLResponse)?.statusCode ?? 0):\(d?.count ?? 0)\(e.map { ":" + $0.localizedDescription } ?? "")"
                    guard let d = d, (r as? HTTPURLResponse)?.statusCode == 200, d.count < 8_000_000, (try? JSONSerialization.jsonObject(with: d)) != nil else { return unduh(Array(sisa.dropFirst())) }
                    do { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true); try d.write(to: f, options: .atomic) } catch { catatan += " tulis:\(error.localizedDescription)" }
                    let j = String(data: d, encoding: .utf8); catatan += " isi:\(j?.count ?? -1)"; DispatchQueue.main.async { selesai(j) }
                }.resume()
            }
            unduh(["https://raw.githubusercontent.com/keyoniam237-source/jaga-pengingat/peta/\(n)", "https://cdn.jsdelivr.net/gh/keyoniam237-source/jaga-pengingat@peta/\(n)"])
        }
    }

    // MARK: Radar dan satelit

    private static func ubin(_ lat: Double, _ lon: Double, _ z: Int) -> (Double, Double) {
        let n = pow(2, Double(z)), r = lat * .pi / 180
        return ((lon + 180) / 360 * n, (1 - log(tan(r) + 1 / cos(r)) / .pi) / 2 * n)
    }
    private static func gambar(_ d: Data) -> String { "data:image/png;base64," + d.base64EncodedString() }
    private static func ambil(_ u: String, _ f: @escaping (Data?) -> Void) {
        guard let x = URL(string: u) else { return f(nil) }
        sesi.dataTask(with: x) { d, r, _ in f((r as? HTTPURLResponse)?.statusCode == 200 ? d : nil) }.resume()
    }

    /// lengkap = seluruh pulau dan awan satelit; kalau tidak, cukup radar di sekitar kota untuk langit di layar utama
    static func langsung(_ k: CityPreset, lengkap: Bool, _ selesai: @escaping ([String: Any]) -> Void) {
        let grup = DispatchGroup(), kunci = NSLock(); var o: [String: Any] = [:]
        func taruh(_ n: String, _ v: Any) { kunci.lock(); o[n] = v; kunci.unlock() }
        grup.enter()
        ambil("https://api.rainviewer.com/public/weather-maps.json") { d in
            defer { grup.leave() }
            guard let d = d, let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let h = j["host"] as? String, let hu = URL(string: h), hu.scheme == "https", hu.host?.hasSuffix(".rainviewer.com") == true,
                  let l = ((j["radar"] as? [String: Any])?["past"] as? [[String: Any]])?.last, let ts = l["time"] as? Double, let jalur = l["path"] as? String else { return }
            var radar: [String: Any] = ["ts": ts]
            for (z, n) in lengkap ? [(6, 3), (7, 2)] : [(7, 2)] {
                let (x, y) = ubin(k.lat, k.lon, z), x0 = Int((x - Double(n) / 2).rounded()), y0 = Int((y - Double(n) / 2).rounded())
                var g = [String](repeating: "", count: n * n)
                for i in 0..<(n * n) {
                    grup.enter()
                    ambil("\(h)\(jalur)/512/\(z)/\(x0 + i % n)/\(y0 + i / n)/2/1_1.png") { d in
                        kunci.lock(); if let d = d { g[i] = gambar(d) }
                        radar["z\(z)"] = ["z": z, "x": x0, "y": y0, "n": n, "gambar": g] as [String: Any]
                        if g.contains(where: { !$0.isEmpty }) { o["radar"] = radar }
                        kunci.unlock(); grup.leave()
                    }
                }
            }
            // seluruh Indonesia, 94–142 BT: 5 × 3 petak; baris atas dan bawah dibiarkan kosong supaya lembarnya persegi
            if lengkap {
                var g = [String](repeating: "", count: 25)
                for i in 5..<20 {
                    grup.enter()
                    ambil("\(h)\(jalur)/256/5/\(24 + i % 5)/\(14 + i / 5)/2/1_1.png") { d in
                        kunci.lock(); if let d = d { g[i] = gambar(d); radar["z5"] = ["z": 5, "x": 24, "y": 14, "n": 5, "s": 256, "gambar": g] as [String: Any]; o["radar"] = radar }
                        kunci.unlock(); grup.leave()
                    }
                }
            }
        }
        if lengkap {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
            // foto terbaru biasanya terlambat 40 sampai 60 menit; yang belum terbit datang sebagai gambar kosong
            func coba(_ n: String, _ b: [Double], _ lebar: Int, _ tinggi: Int, _ m: Double) {
                guard m <= 150 else { return grup.leave() }
                let t = ((Date().timeIntervalSince1970 - m * 60) / 600).rounded(.down) * 600
                ambil("https://gibs.earthdata.nasa.gov/wms/epsg4326/best/wms.cgi?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap&LAYERS=Himawari_AHI_Band13_Clean_Infrared&CRS=EPSG:4326&BBOX=\(b[1]),\(b[0]),\(b[3]),\(b[2])&WIDTH=\(lebar)&HEIGHT=\(tinggi)&FORMAT=image/png&TIME=\(f.string(from: Date(timeIntervalSince1970: t)))") { d in
                    if let d = d, d.count > 25_000 { taruh(n, ["ts": t, "kotak": b, "gambar": gambar(d)] as [String: Any]); grup.leave() } else { coba(n, b, lebar, tinggi, m + (m < 60 ? 10 : 20)) }
                }
            }
            grup.enter(); coba("awan", [k.lon - 7.5, k.lat - 5.5, k.lon + 7.5, k.lat + 5.5], 750, 550, 40)
            grup.enter(); coba("awanB", [94, -12, 142, 8], 1200, 500, 40)   // seluruh Indonesia
        }
        grup.notify(queue: .main) { selesai(o) }
    }
}
