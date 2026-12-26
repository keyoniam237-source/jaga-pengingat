import AppKit

/// Catatan kejadian terakhir dan laporan crash. Kalau Jagaku pernah tertutup sendiri, ringkasannya
/// dikirim ke akun pemilik (item "diagnosa") supaya penyebabnya bisa ditelusuri tanpa buka Terminal.
enum Diagnosa {
    private static var jejak: [String] = []
    private static let jam: DateFormatter = { let f = DateFormatter(); f.dateFormat = "MM-dd HH:mm:ss.SSS"; return f }()
    private static var berkas: URL { Store.shared.directory.appendingPathComponent("jejak.txt") }
    private static let uji = ProcessInfo.processInfo.environment["JAGAKU_UJI"]

    static func catat(_ s: String) {
        DispatchQueue.main.async {
            jejak.append(jam.string(from: Date()) + " " + s)
            if jejak.count > 120 { jejak.removeFirst(jejak.count - 120) }
            try? jejak.joined(separator: "\n").write(to: berkas, atomically: true, encoding: .utf8)
            if let u = uji { try? (jejak.joined(separator: "\n") + "\n").write(toFile: u + "/keadaan", atomically: true, encoding: .utf8) }
        }
    }

    /// Dipanggil saat mulai, sebelum catatan baru ditulis.
    static func mulai() {
        let def = UserDefaults.standard, lama = (try? String(contentsOf: berkas, encoding: .utf8)) ?? ""
        let sebelumnyaPutus = def.object(forKey: "diagnosa.bersih") as? Bool == false
        def.set(false, forKey: "diagnosa.bersih")
        NSSetUncaughtExceptionHandler { e in
            let t = "GALAT \(e.name.rawValue): \(e.reason ?? "")\n" + e.callStackSymbols.prefix(30).joined(separator: "\n")
            try? t.write(to: Store.shared.directory.appendingPathComponent("galat.txt"), atomically: true, encoding: .utf8)
        }
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: nil) { _ in def.set(true, forKey: "diagnosa.bersih") }
        DispatchQueue.global(qos: .utility).async {
            let fm = FileManager.default, dir = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/DiagnosticReports")
            let sudah = def.string(forKey: "diagnosa.terakhir") ?? ""
            let ips = ((try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
                .filter { $0.lastPathComponent.hasPrefix("JagaTouchBar") && $0.pathExtension == "ips" }
                .sorted { $0.lastPathComponent > $1.lastPathComponent }
            let baru = ips.filter { $0.lastPathComponent > sudah }.prefix(3)
            let g = Store.shared.directory.appendingPathComponent("galat.txt"), galat = (try? String(contentsOf: g, encoding: .utf8)) ?? ""
            guard !baru.isEmpty || sebelumnyaPutus || !galat.isEmpty else { return }
            let isi: [String: Any] = ["crash": baru.map(ringkas), "galat": String(galat.prefix(4000)), "putus": sebelumnyaPutus,
                                      "jejak": String(lama.suffix(9000)), "macos": ProcessInfo.processInfo.operatingSystemVersionString, "versi": JagaInfo.version]
            guard let d = try? JSONSerialization.data(withJSONObject: isi), let j = String(data: d, encoding: .utf8) else { return }
            DispatchQueue.main.async {
                Store.shared.onLocalChanges?([PendingChange(id: "diagnosa", kind: "setting", json: j, deleted: false, updatedAt: Store.nowMs())])
                if let n = baru.first?.lastPathComponent { def.set(n, forKey: "diagnosa.terakhir") }
                try? fm.removeItem(at: g)
            }
        }
    }

    private static func ringkas(_ u: URL) -> [String: Any] {
        guard let s = try? String(contentsOf: u, encoding: .utf8), let n = s.firstIndex(of: "\n"),
              let o = (try? JSONSerialization.jsonObject(with: Data(s[s.index(after: n)...].utf8))) as? [String: Any] else { return ["file": u.lastPathComponent, "mentah": String((try? String(contentsOf: u, encoding: .utf8))?.prefix(3000) ?? "")] }
        let gambar = (o["usedImages"] as? [[String: Any]])?.map { $0["name"] as? String ?? "?" } ?? []
        func bingkai(_ a: Any?) -> [String] {
            ((a as? [[String: Any]]) ?? []).prefix(28).map { f in
                let i = f["imageIndex"] as? Int ?? -1
                return "\(i >= 0 && i < gambar.count ? gambar[i] : "?") \(f["symbol"] as? String ?? "+\(f["imageOffset"] ?? "")") \(f["sourceFile"] as? String ?? "")\((f["sourceLine"] as? Int).map { ":\($0)" } ?? "")"
            }
        }
        let utas = (o["threads"] as? [[String: Any]]) ?? [], x = utas.first { $0["triggered"] as? Bool == true } ?? utas.first
        return ["file": u.lastPathComponent, "waktu": o["captureTime"] ?? "", "exception": "\(o["exception"] ?? "")", "termination": "\(o["termination"] ?? "")", "asi": "\(o["asi"] ?? "")",
                "antrian": x?["queue"] ?? x?["name"] ?? "", "utas": bingkai(x?["frames"]), "lempar": bingkai(o["lastExceptionBacktrace"])]
    }
}
