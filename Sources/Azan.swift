import AppKit

/// Penunjang suara azan: mencari berkasnya, menjaga Mac tidak tertidur, dan mencatat hasil terakhir.
enum Azan {
    /// Lokasi berkas ikut tersinkron antar-Mac, padahal nama pengguna Mac bisa berbeda.
    /// Kalau lokasi itu tidak ada, pakai adzan.* di folder data Mac ini.
    static func berkas(_ path: String) -> String? {
        let fm = FileManager.default
        if fm.isReadableFile(atPath: path) { return path }
        guard let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("JagaTouchBar", isDirectory: true),
              let isi = try? fm.contentsOfDirectory(atPath: dir.path) else { return nil }
        return isi.filter { $0.hasPrefix("adzan.") }.sorted().first.map { dir.appendingPathComponent($0).path }
    }

    /// iMac, Mac mini, dll. tidak punya Touch Bar, jadi pengingat selalu tampil di layar.
    static let tanpaTouchBar: Bool = {
        var n = 0
        sysctlbyname("hw.model", nil, &n, nil, 0)
        var b = [CChar](repeating: 0, count: max(1, n))
        sysctlbyname("hw.model", &b, &n, nil, 0)
        return !String(cString: b).hasPrefix("MacBook")
    }()

    private static var kegiatan: NSObjectProtocol?

    /// Mac yang tidur tidak bisa membunyikan azan. Di Mac meja (iMac, Mac mini) tidur otomatis
    /// ditahan selama Jagaku terbuka; layar tetap boleh mati. Di MacBook hanya App Nap yang ditahan.
    static func jaga(_ aktif: Bool) {
        if aktif, kegiatan == nil {
            let opsi: ProcessInfo.ActivityOptions = tanpaTouchBar
                ? [.userInitiated, .idleSystemSleepDisabled] : .userInitiatedAllowingIdleSystemSleep
            kegiatan = ProcessInfo.processInfo.beginActivity(options: opsi, reason: "Menunggu waktu sholat")
        } else if !aktif, let k = kegiatan {
            ProcessInfo.processInfo.endActivity(k)
            kegiatan = nil
        }
    }

    private static let kunci = "azan.terakhir"
    static var terakhir: String { UserDefaults.standard.string(forKey: kunci) ?? "" }
    static func catat(_ judul: String, _ hasil: String) {
        let f = DateFormatter(); f.dateFormat = "dd/MM HH:mm"
        UserDefaults.standard.set("\(f.string(from: Date())) · \(judul) · \(hasil)", forKey: kunci)
    }
}
