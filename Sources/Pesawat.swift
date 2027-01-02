import Foundation

/// Pesawat yang sedang terbang di atas Indonesia, selama peta terbuka.
/// Posisi: adsb.lol (data terbuka ODbL, tiap 10 detik) dan OpenSky (seluruh Indonesia, tiap 2 menit; jatah harian terbatas). Rute: adsbdb.com.
/// Yang dikirim ke luar hanya titik pusat wilayah dan nomor penerbangan yang diklik.
final class Pesawat {
    private static let sesi: URLSession = { let c = URLSessionConfiguration.default; c.timeoutIntervalForRequest = 15; c.requestCachePolicy = .reloadIgnoringLocalCacheData; c.httpAdditionalHeaders = ["User-Agent": "Jagaku/1.0 (Mac; jagapatner.my.id)"]; return URLSession(configuration: c) }()
    /// Lingkaran 460 km di tempat yang ada penerimanya; dipindai bergiliran
    private static let wilayah: [(Double, Double)] = [(-6.2, 107.0), (0.6, 102.0), (-8.0, 114.8), (3.4, 98.8), (-1.0, 116.6), (-5.1, 119.6), (1.2, 109.6), (-9.8, 123.0), (1.4, 125.0), (-3.6, 128.3), (-2.6, 140.4)]
    static var catatan = ""

    private var timer: Timer?, putaran = 0, langitSiap = Date.distantPast
    private var rute: [String: [String: Any]] = [:]
    private let kirim: ([[String: Any]]) -> Void, terlihat: () -> Bool
    private var pusat: (Double, Double)

    init(pusat: (Double, Double), terlihat: @escaping () -> Bool, kirim: @escaping ([[String: Any]]) -> Void) {
        self.pusat = pusat; self.kirim = kirim; self.terlihat = terlihat
    }

    func mulai() {
        guard timer == nil else { return }
        putaran = 0; detak()
        let t = Timer(timeInterval: 10, repeats: true) { [weak self] _ in self?.detak() }
        RunLoop.main.add(t, forMode: .common); timer = t
    }
    func berhenti() { timer?.invalidate(); timer = nil }

    private func detak() {
        guard terlihat() else { return }
        let w = Self.wilayah
        // yang pertama kali: semua wilayah sekaligus berjarak; sesudahnya sekitar kota tiap 10 detik dan dua wilayah lain bergiliran
        if putaran == 0 { for (i, k) in ([pusat] + w).enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.35) { [weak self] in self?.dekat(k) } } }
        else { dekat(pusat); for j in 0..<2 { let k = w[((putaran - 1) * 2 + j) % w.count]; DispatchQueue.main.asyncAfter(deadline: .now() + 0.5 * Double(j + 1)) { [weak self] in self?.dekat(k) } } }
        putaran += 1
        if Date() >= langitSiap { langitSiap = Date().addingTimeInterval(120); seluruh() }
    }

    private static func ambil(_ u: String, _ f: @escaping (Int, Any?) -> Void) {
        guard let x = URL(string: u) else { return f(0, nil) }
        sesi.dataTask(with: x) { d, r, _ in
            let k = (r as? HTTPURLResponse)?.statusCode ?? 0, j = d.flatMap { $0.count < 12_000_000 ? try? JSONSerialization.jsonObject(with: $0) : nil }
            DispatchQueue.main.async { f(k, j) }
        }.resume()
    }
    private static func angka(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue }
    private static func rapi(_ v: Any?) -> String { String(((v as? String) ?? "").trimmingCharacters(in: .whitespaces).uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }.prefix(10)) }

    private func dekat(_ k: (Double, Double)) {
        Self.ambil("https://api.adsb.lol/v2/point/\(k.0)/\(k.1)/250") { [weak self] kode, j in
            guard let s = self, s.timer != nil else { return }
            guard kode == 200, let a = (j as? [String: Any])?["ac"] as? [[String: Any]] else { Self.catatan += " lol:\(kode)"; return }
            let now = Date().timeIntervalSince1970
            s.terima(a.compactMap { x in
                guard let la = Self.angka(x["lat"]), let lo = Self.angka(x["lon"]), (x["alt_baro"] as? String) != "ground", let al = Self.angka(x["alt_baro"]) ?? Self.angka(x["alt_geom"]) else { return nil }
                var o: [String: Any] = ["h": Self.rapi(x["hex"]), "la": la, "lo": lo, "al": al, "ts": now - (Self.angka(x["seen_pos"]) ?? 0)]
                let c = Self.rapi(x["flight"]), r = Self.rapi(x["r"]), t = Self.rapi(x["t"])
                if !c.isEmpty { o["c"] = c }; if !r.isEmpty { o["r"] = r }; if !t.isEmpty { o["t"] = t }
                if let v = Self.angka(x["gs"]) { o["gs"] = v }; if let v = Self.angka(x["track"]) { o["tr"] = v }; if let v = Self.angka(x["baro_rate"]) { o["vr"] = v }
                return o
            })
        }
    }

    private func seluruh() {
        Self.ambil("https://opensky-network.org/api/states/all?lamin=-11.5&lomin=94&lamax=8&lomax=142") { [weak self] kode, j in
            guard let s = self, s.timer != nil else { return }
            guard kode == 200, let d = j as? [String: Any], let a = d["states"] as? [[Any]] else {
                Self.catatan += " sky:\(kode)"
                if kode == 429 || kode == 403 { s.langitSiap = Date().addingTimeInterval(3600) }   // jatah hari ini habis; cukup adsb.lol
                return
            }
            let jam = Self.angka(d["time"]) ?? Date().timeIntervalSince1970, now = Date().timeIntervalSince1970
            s.terima(a.compactMap { x in
                guard x.count > 11, let lo = Self.angka(x[5]), let la = Self.angka(x[6]), (x[8] as? Bool) != true, let al = Self.angka(x[7]), let tp = Self.angka(x[3]) ?? Self.angka(x[4]) else { return nil }
                var o: [String: Any] = ["h": Self.rapi(x[0]), "la": la, "lo": lo, "al": al / 0.3048, "ts": now - max(0, jam - tp)]
                let c = Self.rapi(x[1]); if !c.isEmpty { o["c"] = c }
                if let v = Self.angka(x[9]) { o["gs"] = v / 0.514444 }; if let v = Self.angka(x[10]) { o["tr"] = v }; if let v = Self.angka(x[11]) { o["vr"] = v * 196.85 }
                return o
            })
        }
    }
    private func terima(_ a: [[String: Any]]) { if !a.isEmpty { kirim(a) } }

    /// Asal, tujuan, dan jenis pesawat yang diklik
    func cariRute(hex: String, panggilan: String, _ f: @escaping ([String: Any]) -> Void) {
        let h = Self.rapi(hex), c = Self.rapi(panggilan), kunci = h + ":" + c
        guard !h.isEmpty else { return }
        if let r = rute[kunci] { return f(r) }
        var o: [String: Any] = ["h": h, "c": c], gagal = false; let g = DispatchGroup()
        g.enter()
        Self.ambil("https://api.adsbdb.com/v0/aircraft/\(h)") { kode, j in
            if let a = ((j as? [String: Any])?["response"] as? [String: Any])?["aircraft"] as? [String: Any] {
                for (k, n) in [("registration", "r"), ("icao_type", "t"), ("registered_owner", "pemilik")] { if let v = a[k] as? String, !v.isEmpty { o[n] = v } }
            } else if kode != 404 { gagal = true }
            g.leave()
        }
        if c.count >= 4 {
            g.enter()
            Self.ambil("https://api.adsbdb.com/v0/callsign/\(c)") { kode, j in
                if let r = ((j as? [String: Any])?["response"] as? [String: Any])?["flightroute"] as? [String: Any] {
                    func b(_ k: String) -> [String: Any]? {
                        guard let a = r[k] as? [String: Any], let la = Self.angka(a["latitude"]), let lo = Self.angka(a["longitude"]) else { return nil }
                        return ["kode": a["iata_code"] as? String ?? "", "kota": a["municipality"] as? String ?? "", "nama": a["name"] as? String ?? "", "negara": a["country_iso_name"] as? String ?? "", "la": la, "lo": lo]
                    }
                    if let x = b("origin"), let y = b("destination") { o["dari"] = x; o["ke"] = y }
                    if let v = r["callsign_iata"] as? String { o["nomor"] = v }
                    if let v = (r["airline"] as? [String: Any])?["name"] as? String { o["maskapai"] = v }
                } else if kode != 404 { gagal = true }
                g.leave()
            }
        }
        g.notify(queue: .main) { [weak self] in if gagal { o["gagal"] = true } else { self?.rute[kunci] = o }; f(o) }
    }
}
