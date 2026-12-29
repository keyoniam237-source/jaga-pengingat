import SwiftUI
import AppKit
import CryptoKit
import Network

/// Mengendalikan HP Android milik pemakai dari Mac: layar, kunci, galeri, kamera, dan rekaman.
/// Mesinnya scrcpy (Apache 2.0) yang diunduh sekali dari rilis resminya. HP harus mengizinkan Mac ini lewat "USB debugging".
/// PIN tidak pernah diminta, dibaca, atau disimpan Jagaku; pemakai mengetiknya sendiri di jendela layar HP.
final class PusatHP: ObservableObject {
    static let shared = PusatHP()

    enum Mesin: Equatable { case belum, unduh, siap, gagal(String) }
    enum Sesi: String { case layar, kamera }
    enum Status: Equatable { case kosong, izin, terputus, siap }
    struct Alat: Equatable { var seri: String; var status: Status; var nama = "HP Android"; var versi = ""; var baterai = 0
        var wifi: Bool { seri.contains(":") }
        /// tersambung lewat Tailscale, jadi HP dan Mac boleh beda jaringan
        var luar: Bool { wifi && PusatHP.alamatTailscale(seri) }
    }

    @Published var mesin: Mesin = .belum
    @Published var alat: Alat?
    @Published var sesi: Sesi?
    @Published var membuka = false
    @Published var rekamSejak: Date?
    @Published var hitung = 0
    @Published var potret: NSImage?
    @Published var pesan: String?
    @Published var rekaman: [URL] = []
    @Published var menyambung = false
    @Published var kameraDepan = UserDefaults.standard.bool(forKey: "hp.depan") { didSet { UserDefaults.standard.set(kameraDepan, forKey: "hp.depan") } }
    @Published var tajam = UserDefaults.standard.bool(forKey: "hp.4k") { didSet { UserDefaults.standard.set(tajam, forKey: "hp.4k") } }
    @Published var lampu = false
    @Published var tegak = UserDefaults.standard.object(forKey: "hp.tegak") as? Bool ?? true { didSet { UserDefaults.standard.set(tegak, forKey: "hp.tegak") } }
    /// Dipakai tes tampilan: isi contoh, tanpa memeriksa HP sungguhan
    var contoh = false
    var merekam: Bool { rekamSejak != nil }
    @Published var menyiapkanLuar = false
    @Published var mencari = false
    private let jaringan = NWPathMonitor()
    private var jalurLama = ""
    @Published var alamatLuar = UserDefaults.standard.string(forKey: "hp.luar")
    @Published var tailscaleMac = PusatHP.tailscaleDiMac()
    var siap: Bool { mesin == .siap && alat?.status == .siap }

    // MARK: Mesin

    static let versi = "5.2"
    #if arch(arm64)
    static let paket = "scrcpy-macos-aarch64-v5.2", sidik = "d17e8898825532316eb8b15fb1cd2a2c23059d621b1d5ff5918469c7b2ecf454"
    #else
    static let paket = "scrcpy-macos-x86_64-v5.2", sidik = "52abe47b42f851d0514c123fee6973e7973603a4f9fa61edadc77aac710daecc"
    #endif
    private let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Jagaku/HP")
    var dir: URL { folder.appendingPathComponent(Self.paket) }
    private var adb: URL { dir.appendingPathComponent("adb") }
    static let folderRekaman = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask)[0].appendingPathComponent("Jagaku")

    private let antrean = DispatchQueue(label: "jagaku.hp", qos: .userInitiated)
    private var proses: Process?, pantau: Timer?, dilihat = false, sibuk = false, info: [String: Alat] = [:], hitungan: Timer?

    init() {
        jaringan.pathUpdateHandler = { [weak self] p in
            let k = "\(p.status) " + p.availableInterfaces.map(\.name).joined(separator: ",") + p.gateways.map { "\($0)" }.joined()
            DispatchQueue.main.async {
                guard let s = self, s.jalurLama != k else { return }
                let awal = s.jalurLama.isEmpty; s.jalurLama = k
                if !awal, p.status == .satisfied { DispatchQueue.main.asyncAfter(deadline: .now() + 2) { s.jaringanBerubah() } }
            }
        }
        jaringan.start(queue: DispatchQueue(label: "jagaku.hp.jaringan"))
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in DispatchQueue.main.asyncAfter(deadline: .now() + 4) { self?.jaringanBerubah() } }
        if FileManager.default.isExecutableFile(atPath: adb.path) { mesin = .siap }
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            guard let s = self else { return }
            if let p = s.proses, p.isRunning { p.terminate(); let batas = Date().addingTimeInterval(3); while p.isRunning, Date() < batas { usleep(50_000) } }   // rekaman sempat ditutup rapi
            if s.dipakai { _ = s.jalan(["kill-server"], 2) }
        }
    }
    private var dipakai = false, denyut = 0

    /// Alamat Tailscale selalu di rentang 100.64.0.0/10
    static func alamatTailscale(_ s: String) -> Bool {
        let k = (s.split(separator: ":").first ?? "").split(separator: ".").compactMap { Int($0) }
        return k.count == 4 && k[0] == 100 && (64...127).contains(k[1])
    }
    static func cariTailscale(_ s: String) -> String? {
        s.components(separatedBy: "inet ").dropFirst().compactMap { $0.split(whereSeparator: { $0 == "/" || $0 == " " }).first.map(String.init) }.first(where: alamatTailscale)
    }
    /// Tes tampilan tidak punya Tailscale sungguhan
    var paksaLuar = false
    static func tailscaleDiMac() -> Bool { alamatMac().contains(where: alamatTailscale) }
    /// Mac berada di jaringan yang sama dengan alamat WiFi HP yang tersimpan
    static func sejaringan(_ ip: String) -> Bool {
        func awal(_ s: String) -> String { (s.split(separator: ":").first ?? "").split(separator: ".").prefix(3).joined(separator: ".") }
        return alamatMac().contains { awal($0) == awal(ip) }
    }
    private static func alamatMac() -> [String] {
        var a: UnsafeMutablePointer<ifaddrs>?; guard getifaddrs(&a) == 0 else { return [] }; defer { freeifaddrs(a) }
        var p = a, n: [String] = []
        while let x = p {
            if let s = x.pointee.ifa_addr, s.pointee.sa_family == UInt8(AF_INET) {
                var h = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(s, socklen_t(s.pointee.sa_len), &h, socklen_t(h.count), nil, 0, NI_NUMERICHOST) == 0 { n.append(String(cString: h)) }
            }
            p = x.pointee.ifa_next
        }
        return n
    }
    /// Menyambung ke alamat yang tersimpan: WiFi rumah dulu, lalu Tailscale. Nomor seri HP dicocokkan supaya tidak salah perangkat di jaringan lain.
    private func sambungUlang() {
        let ud = UserDefaults.standard
        for (k, batas) in [("hp.wifi", 3.0), ("hp.luar", 12.0)] {
            guard let ip = ud.string(forKey: k), paksaLuar || (k == "hp.luar" ? Self.tailscaleDiMac() : Self.sejaringan(ip)) else { continue }
            jalan(["disconnect", ip], 3)
            guard teks(["connect", ip], batas).contains("connected to") else { continue }
            let seri = teks(["-s", ip, "shell", "getprop ro.serialno"], 10)
            if seri.isEmpty { jalan(["disconnect", ip], 3); continue }   // tersambung tapi tidak menjawab: coba jalur berikutnya
            if let asli = ud.string(forKey: "hp.seri"), !asli.isEmpty, seri != asli { jalan(["disconnect", ip], 3); continue }
            return
        }
    }

    func pasangMesin(_ selesai: (() -> Void)? = nil) {
        guard mesin != .unduh else { return }
        mesin = .unduh
        let u = URL(string: "https://github.com/Genymobile/scrcpy/releases/download/v\(Self.versi)/\(Self.paket).tar.gz")!
        URLSession.shared.downloadTask(with: u) { [weak self] f, r, _ in
            guard let s = self else { return }
            func akhir(_ m: Mesin) { DispatchQueue.main.async { s.mesin = m; if m == .siap { s.periksa(); selesai?() } } }
            guard let f = f, (r as? HTTPURLResponse)?.statusCode == 200, let d = try? Data(contentsOf: f) else { return akhir(.gagal("Unduhan gagal. Periksa internet, lalu coba lagi.")) }
            guard SHA256.hash(data: d).map({ String(format: "%02x", $0) }).joined() == Self.sidik else { return akhir(.gagal("File unduhan tidak cocok dengan rilis resminya, jadi tidak dipasang. Coba lagi.")) }
            let fm = FileManager.default; try? fm.createDirectory(at: s.folder, withIntermediateDirectories: true)
            let t = Process(); t.executableURL = URL(fileURLWithPath: "/usr/bin/tar"); t.arguments = ["xzf", f.path, "-C", s.folder.path]
            do { try t.run(); t.waitUntilExit() } catch { return akhir(.gagal("Mesin tidak bisa dibuka. Ruang simpan mungkin penuh.")) }
            akhir(t.terminationStatus == 0 && fm.isExecutableFile(atPath: s.adb.path) ? .siap : .gagal("Mesin tidak bisa dibuka. Ruang simpan mungkin penuh."))
        }.resume()
    }

    /// Menjalankan adb; dipanggil dari antrean latar
    @discardableResult private func jalan(_ a: [String], _ batas: Double = 8) -> (Data, Bool) {
        let p = Process(), o = Pipe(); p.executableURL = adb; p.arguments = a; p.standardOutput = o; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
        do { try p.run() } catch { return (Data(), false) }
        let henti = DispatchWorkItem { if p.isRunning { p.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + batas, execute: henti)
        let d = o.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit(); henti.cancel()
        return (d, p.terminationStatus == 0)
    }
    private func teks(_ a: [String], _ batas: Double = 8) -> String { String(data: jalan(a, batas).0, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" }

    // MARK: Memantau sambungan

    func tampil(_ ya: Bool) {
        dilihat = ya; guard !contoh else { return }
        guard ya else { potret = nil; return }
        muatRekaman(); periksa(sambung: true); awasi()
    }
    /// Berdenyut selama halaman dilihat atau ada jendela HP yang terbuka
    private func awasi() {
        guard pantau == nil else { return }
        let t = Timer(timeInterval: 3, repeats: true) { [weak self] x in
            guard let s = self, s.dilihat || s.sesi != nil else { x.invalidate(); self?.pantau = nil; return }
            if !s.mencari { s.periksa() }
        }
        RunLoop.main.add(t, forMode: .common); pantau = t
    }

    /// Membaca keluaran `adb devices`: [(seri, keadaan)]
    static func baca(_ s: String) -> [(String, String)] {
        s.split(separator: "\n").compactMap { b in
            let k = b.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
            guard k.count >= 2, ["device", "unauthorized", "offline", "authorizing", "connecting"].contains(k[1]) else { return nil }
            return (k[0], k[1])
        }
    }
    static func pilih(_ d: [(String, String)]) -> Alat? {
        func s(_ x: String) -> Status { x == "device" ? .siap : x == "unauthorized" || x == "authorizing" ? .izin : .terputus }
        // kabel lebih stabil daripada WiFi, jadi didahulukan
        return d.map { Alat(seri: $0.0, status: s($0.1)) }.min { a, b in (a.status == .siap ? 0 : a.status == .izin ? 1 : 2, a.wifi ? 1 : 0) < (b.status == .siap ? 0 : b.status == .izin ? 1 : 2, b.wifi ? 1 : 0) }
    }

    /// Sambungan WiFi atau internet bisa tampak hidup padahal sudah mati (Mac pindah WiFi atau habis tidur), jadi HP selalu ditanya langsung.
    private func hidup(_ seri: String, _ batas: Double = 6) -> Bool { teks(["-s", seri, "shell", "echo jaga"], batas) == "jaga" }

    /// ringan = tanpa baterai dan cuplikan layar, supaya tombol cepat ditanggapi
    func periksa(sambung: Bool = false, ringan: Bool = false, _ lalu: ((Bool) -> Void)? = nil) {
        guard !contoh, mesin == .siap else { lalu?(contoh); return }
        if sibuk && lalu == nil { return }
        sibuk = true; dipakai = true; denyut += 1
        let ke = denyut, sedang = sesi != nil
        if !paksaLuar { tailscaleMac = Self.tailscaleDiMac() }
        antrean.async { [weak self] in
            guard let s = self else { return }
            var a = Self.pilih(Self.baca(s.teks(["devices"], 12))), putus = false
            if let x = a, x.status == .siap, x.wifi, !sedang || ke % 5 == 0 || ringan, !s.hidup(x.seri, sedang ? 9 : 6) { putus = true; if !sedang { s.jalan(["disconnect", x.seri], 3); a = nil } }
            if !sedang, a?.status != .siap, a?.status != .izin || a?.wifi == true, sambung || putus || a != nil || ke % 3 == 0 { s.sambungUlang(); a = Self.pilih(Self.baca(s.teks(["devices"]))) }
            var g: NSImage?
            if var x = a, x.status == .siap {
                let dulu = s.info[x.seri]
                if let k = dulu { x = k } else {
                    let p = s.teks(["-s", x.seri, "shell", "getprop ro.vivo.market.name; echo '|'; getprop ro.product.marketname; echo '|'; getprop ro.product.model; echo '|'; getprop ro.build.version.release"])
                        .components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    if p.count == 4 { x.nama = p[0...2].first { !$0.isEmpty } ?? x.nama; x.versi = p[3] }
                }
                if dulu == nil || (!ringan && !sedang && (!x.wifi || ke % 10 == 0)) {
                    let b = s.teks(["-s", x.seri, "shell", "dumpsys battery"]); if let n = b.range(of: #"level: (\d+)"#, options: .regularExpression).flatMap({ Int(b[$0].dropFirst(7)) }) { x.baterai = n }
                }
                if !x.versi.isEmpty { s.info[x.seri] = x }
                // cuplikan layar tidak diambil lewat internet: berat dan membuat tombol menunggu
                if s.dilihat, !sedang, !ringan, !x.luar { let d = s.jalan(["-s", x.seri, "exec-out", "screencap", "-p"]).0; if d.count > 1000 { g = NSImage(data: d) } }
                a = x
            }
            DispatchQueue.main.async {
                s.sibuk = false; if s.alat != a { s.alat = a }
                if s.sesi == nil, !ringan || a?.status != .siap { s.potret = s.dilihat ? g : nil }
                if sedang, s.sesi != nil {
                    if putus { s.gagalDenyut += 1 } else if ke % 5 == 0 || ringan { s.gagalDenyut = 0 }
                    if s.gagalDenyut >= 2 { s.bekukan() }
                }
                lalu?(s.siap && !(sedang && putus))
            }
        }
    }

    // MARK: Pulih sendiri

    private var gagalDenyut = 0, pulihKe = 0
    /// Gambarnya macet karena jaringan hilang: tutup jendelanya, lalu sambungkan lagi
    private func bekukan() {
        guard let s = sesi, let p = proses, setelahTutup == nil else { return }
        gagalDenyut = 0; let seri = alat?.seri
        setelahTutup = { self.antrean.async { if let x = seri { self.jalan(["disconnect", x], 3) } }; self.pulihkan(s) }
        p.terminate(); DispatchQueue.main.asyncAfter(deadline: .now() + 4) { if p.isRunning { kill(p.processIdentifier, SIGKILL) } }
    }
    /// Mencoba menyambung lagi sampai dua menit, lalu membuka jendela yang tadi
    private func pulihkan(_ s: Sesi) {
        pulihKe += 1; let ini = pulihKe, batas = Date().addingTimeInterval(120); mencari = true; pesan = "Sambungan terputus. Jagaku sedang menyambungkan lagi…"
        func coba() {
            guard ini == pulihKe else { return }
            periksa(sambung: true, ringan: true) { ok in
                guard ini == self.pulihKe else { return }
                if ok, let a = self.alat { self.mencari = false; self.pesan = nil; self.mulai(s, a.seri) }
                else if Date() < batas { DispatchQueue.main.asyncAfter(deadline: .now() + 2) { coba() } }
                else { self.mencari = false; self.pesan = "HP belum bisa dihubungi. Periksa internet dan Tailscale di HP dan Mac."; Bunyi.galat.main() }
            }
        }
        coba()
    }
    func batalPulih() { pulihKe += 1; if mencari { mencari = false; pesan = nil } }

    /// Mac bangun dari tidur atau pindah jaringan
    private func jaringanBerubah() { guard !contoh, mesin == .siap, !mencari, dilihat || sesi != nil else { return }; periksa(sambung: true, ringan: true) { _ in } }

    /// Pastikan mesin dan HP siap sebelum menjalankan sesuatu; kalau belum, jelaskan yang kurang
    private func pastikan(_ f: @escaping (String) -> Void) {
        guard !contoh else { return }
        guard mesin == .siap else { pesan = "Pasang mesin kendali dulu, cukup sekali."; return }
        batalPulih(); let tunggu = "Menghubungi HP…"; if alat?.wifi != false { pesan = tunggu }
        periksa(sambung: true, ringan: true) { [weak self] ok in
            guard let s = self else { return }
            guard ok, let a = s.alat else {
                s.pesan = s.alat?.status == .izin ? "Buka HP kamu, lalu ketuk Izinkan." : s.alamatLuar != nil ? (s.tailscaleMac ? "HP belum bisa dihubungi. Pastikan HP menyala, tersambung internet, dan Tailscale-nya aktif." : "Tailscale di Mac belum aktif. Nyalakan dulu, lalu coba lagi.") : "HP belum tersambung. Pasang kabel datanya, lalu coba lagi."
                Bunyi.galat.main(); return
            }
            if s.pesan == tunggu { s.pesan = nil }; f(a.seri)
        }
    }

    // MARK: Tombol HP

    enum Tombol: String { case beranda = "HOME", kembali = "BACK", aplikasi = "APP_SWITCH", kunci = "SLEEP", bangun = "WAKEUP", keras = "VOLUME_UP", pelan = "VOLUME_DOWN" }
    func tekan(_ t: Tombol) { pastikan { s in self.antrean.async { self.jalan(["-s", s, "shell", "input keyevent KEYCODE_\(t.rawValue)"]) } } }

    static let perintahBangun = "input keyevent KEYCODE_WAKEUP; wm dismiss-keyguard"
    static let perintahGaleri = """
    a=$(cmd package resolve-activity --brief -c android.intent.category.LAUNCHER com.vivo.gallery 2>/dev/null | tail -1); \
    case "$a" in */*) am start -n "$a";; *) o=$(am start -a android.intent.action.MAIN -c android.intent.category.APP_GALLERY 2>&1); \
    case "$o" in *Error*) am start -a android.intent.action.VIEW -d content://media/external/images/media;; esac;; esac
    """
    /// Menyalakan layar dan memunculkan tempat mengetik PIN
    func bukaKunci() { buka(Self.perintahBangun) }
    func galeri() { buka(Self.perintahBangun + "; " + Self.perintahGaleri) }
    private func buka(_ perintah: String) {
        pastikan { s in
            self.antrean.async { self.jalan(["-s", s, "shell", perintah]); DispatchQueue.main.async { if self.sesi != .layar { self.mulai(.layar, s) } else { self.kedepan() } } }
        }
    }

    // MARK: Jendela layar dan kamera

    func layar() { if sesi == .layar { kedepan() } else { pastikan { self.mulai(.layar, $0) } } }
    func kamera(depan: Bool? = nil) {
        let ganti = depan != nil && depan != kameraDepan; if let d = depan { kameraDepan = d }
        if sesi == .kamera, !ganti { kedepan() } else { pastikan { self.mulai(.kamera, $0) } }
    }
    /// Setelan kamera berubah: buka ulang supaya langsung terlihat. Rekaman yang sedang jalan tidak diganggu.
    func terapkan() { if sesi == .kamera, !merekam, hitung == 0 { pastikan { self.mulai(.kamera, $0) } } }

    func rekam(_ s: Sesi = .kamera) {
        guard !merekam, hitung == 0, !contoh else { return }
        pastikan { seri in
            let mulai = { self.mulai(s, seri, rekam: true) }
            guard s == .kamera else { mulai(); return }
            self.hitung = 3; Bunyi.tek.main()
            self.hitungan = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
                self.hitung -= 1; if self.hitung > 0 { Bunyi.tek.main() } else { t.invalidate(); mulai() }
            }
        }
    }
    func berhenti() {
        if hitung > 0 { hitungan?.invalidate(); hitung = 0; return }
        guard merekam, let s = sesi else { return }
        let seri = alat?.seri
        tutup { if s == .kamera, let x = seri { self.mulai(.kamera, x) } }   // kamera tetap terbuka untuk rekaman berikutnya
    }

    static func argumen(_ s: Sesi, seri: String, berkas: String?, depan: Bool, tajam: Bool, lampu: Bool, tegak: Bool, tinggi: Int, luar: Bool = false) -> [String] {
        var a = ["-s", seri, "--no-terminal-title", "--window-height=\(tinggi)"]
        switch s {
        case .layar: a += ["--window-title=Layar HP", "--keep-active", "--max-size=\(luar ? 1024 : 1920)"] + (luar ? ["--max-fps=30", "--no-audio"] : [])
        case .kamera:
            // sensor kamera HP selalu rebah, jadi gambarnya diputar kalau HP berdiri
            a += ["--window-title=Kamera HP", "--video-source=camera", "--camera-facing=\(depan ? "front" : "back")", "--max-size=\(luar ? (tajam ? 1920 : 1280) : tajam ? 3840 : 1920)", "--camera-ar=16:9", "--orientation=\(tegak ? (depan ? 270 : 90) : 0)", "--no-audio-playback"]
            if berkas == nil { a += ["--no-audio"] }
            if lampu && !depan { a += ["--camera-torch"] }
        }
        if let b = berkas { a += ["--record=\(b)"] + (a.contains("--no-audio") ? [] : ["--audio-codec=aac"]) }
        if luar { a += ["--video-bit-rate=\(s == .layar ? "2M" : tajam ? "8M" : "3M")"] }   // muat di internet biasa
        else if berkas != nil { a += ["--video-bit-rate=\(tajam && s == .kamera ? "45M" : "20M")"] }
        return a
    }

    private func mulai(_ s: Sesi, _ seri: String, rekam: Bool = false) {
        if proses != nil { tutup { self.mulai(s, seri, rekam: rekam) }; return }
        var berkas: URL?
        if rekam {
            let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH.mm.ss"
            try? FileManager.default.createDirectory(at: Self.folderRekaman, withIntermediateDirectories: true)
            berkas = Self.folderRekaman.appendingPathComponent("\(s == .kamera ? "Kamera" : "Layar") HP \(f.string(from: Date())).mp4")
        }
        let t = Int((NSScreen.main?.visibleFrame.height ?? 900) * (s == .kamera && !tegak ? 0.6 : 0.86))
        let p = Process(), o = Pipe(); p.executableURL = dir.appendingPathComponent("scrcpy"); p.currentDirectoryURL = dir
        p.arguments = Self.argumen(s, seri: seri, berkas: berkas?.path, depan: kameraDepan, tajam: tajam, lampu: lampu, tegak: tegak, tinggi: t, luar: seri.contains(":") && Self.alamatTailscale(seri))
        var env = ProcessInfo.processInfo.environment; env["ADB"] = adb.path; env["SCRCPY_SERVER_PATH"] = dir.appendingPathComponent("scrcpy-server").path; p.environment = env
        p.standardOutput = o; p.standardError = o; p.standardInput = FileHandle.nullDevice
        var catatan = ""
        o.fileHandleForReading.readabilityHandler = { [weak self, weak p] h in
            let d = h.availableData; guard !d.isEmpty else { h.readabilityHandler = nil; return }
            let x = String(decoding: d, as: UTF8.self)
            DispatchQueue.main.async {
                guard let self = self else { return }
                catatan = String((catatan + x).suffix(6000))
                if self.proses === p, self.membuka, catatan.contains("Texture:") { self.membuka = false; self.kedepan() }
                if self.proses === p, rekam, self.rekamSejak == nil, catatan.contains("Texture:") { self.rekamSejak = Date(); self.membuka = false; Bunyi.selesai.main() }
            }
        }
        p.terminationHandler = { [weak self] x in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                guard let self = self, self.proses === x else { return }
                let sengaja = self.setelahTutup, sempat = self.rekamSejak != nil
                self.proses = nil; self.sesi = nil; self.membuka = false; self.rekamSejak = nil; self.setelahTutup = nil
                if let b = berkas {
                    let jadi = sempat && FileManager.default.fileExists(atPath: b.path) && !catatan.contains("Recording failed")
                    if !jadi { try? FileManager.default.removeItem(at: b); self.pesan = Self.sebab(catatan, s); Bunyi.galat.main() } else { self.pesan = "Rekaman tersimpan di folder Film, Jagaku." }
                    self.muatRekaman()
                }
                else if x.terminationStatus != 0, sengaja == nil { self.pesan = Self.sebab(catatan, s); Bunyi.galat.main() }
                if let f = sengaja { f() }
                else if x.terminationStatus == 2, seri.contains(":") { self.pulihkan(s) }   // sambungan putus di tengah jalan
                else if s == .layar { self.antrean.async { self.jalan(["-s", seri, "shell", "input keyevent KEYCODE_SLEEP"]) } }   // jendelanya ditutup: HP dikunci lagi
            }
        }
        do { try p.run() } catch { pesan = "Mesin kendali tidak bisa dijalankan. Pasang ulang mesinnya."; mesin = .belum; return }
        proses = p; sesi = s; membuka = true; potret = nil; gagalDenyut = 0; awasi()
    }
    private var setelahTutup: (() -> Void)?
    /// Menutup dengan sopan (SIGTERM), supaya file rekaman selesai ditulis
    private func tutup(_ lalu: @escaping () -> Void) {
        guard let p = proses, p.isRunning else { proses = nil; lalu(); return }
        setelahTutup = lalu; p.terminate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { if p.isRunning { kill(p.processIdentifier, SIGKILL) } }
    }
    func tutupJendela() { batalPulih(); hitungan?.invalidate(); hitung = 0; let layar = sesi == .layar; tutup { if layar { self.tekan(.kunci) } } }

    static func sebab(_ c: String, _ s: Sesi) -> String {
        let k = c.lowercased()
        if k.contains("no matching camera") { return "Kamera yang dipilih tidak ada di HP ini." }
        if k.contains("not find any adb device") || k.contains("not find adb device") || k.contains("disconnected") { return "Sambungan ke HP terputus." }
        if k.contains("android 12") || k.contains("not supported before") { return "Kamera dari Mac butuh Android 12 ke atas." }
        if s == .kamera, k.contains("size") || k.contains("encoder") || k.contains("codec") { return "Kamera HP ini tidak mendukung setelan itu. Coba Full HD." }
        if s == .kamera, k.contains("camera") { return "Kamera HP tidak bisa dibuka. Tutup dulu aplikasi lain yang memakai kamera." }
        return "Layar HP tidak bisa dibuka. Cabut dan pasang lagi kabelnya, lalu coba lagi."
    }
    private func kedepan() { if let p = proses, p.isRunning { NSRunningApplication(processIdentifier: p.processIdentifier)?.activate(options: [.activateIgnoringOtherApps]) } }

    // MARK: WiFi

    func pakaiWifi() {
        pastikan { s in
            guard self.sesi == nil else { self.pesan = "Tutup dulu jendela HP, lalu sambungkan WiFi."; return }
            self.menyambung = true
            self.antrean.async {
                let r = self.teks(["-s", s, "shell", "ip -f inet addr show wlan0"]), ip = r.range(of: #"inet (\d+\.){3}\d+"#, options: .regularExpression).map { String(r[$0].dropFirst(5)) }
                var ok = false
                if let ip = ip {
                    self.jalan(["-s", s, "tcpip", "5555"]); Thread.sleep(forTimeInterval: 2)
                    for _ in 0..<4 where !ok { ok = self.teks(["connect", ip + ":5555"], 5).contains("connected to"); if !ok { Thread.sleep(forTimeInterval: 1) } }
                    if ok { self.catatSeri(ip + ":5555"); UserDefaults.standard.set(ip + ":5555", forKey: "hp.wifi") }
                }
                DispatchQueue.main.async { self.menyambung = false; self.pesan = ip == nil ? "HP belum tersambung ke WiFi." : ok ? "Sudah tersambung lewat WiFi. Kabelnya boleh dicabut." : "WiFi belum tersambung. Pastikan HP dan Mac memakai WiFi yang sama."; self.periksa() }
            }
        }
    }
    private func catatSeri(_ s: String) { let n = teks(["-s", s, "shell", "getprop ro.serialno"]); if !n.isEmpty { UserDefaults.standard.set(n, forKey: "hp.seri") } }

    /// Disiapkan sekali di rumah: HP bisa dibuka dari jaringan mana pun lewat Tailscale
    func siapkanLuar() {
        tailscaleMac = tailscaleMac || Self.tailscaleDiMac()
        guard tailscaleMac else { pesan = "Tailscale di Mac belum aktif. Pasang, masuk, lalu nyalakan dulu."; return }
        pastikan { s in
            guard self.sesi == nil else { self.pesan = "Tutup dulu jendela HP, lalu coba lagi."; return }
            self.menyiapkanLuar = true; let sudahWifi = self.alat?.wifi == true
            self.antrean.async {
                let ip = Self.cariTailscale(self.teks(["-s", s, "shell", "ip -f inet addr"])); var ok = false
                if let ip = ip {
                    if !sudahWifi { self.jalan(["-s", s, "tcpip", "5555"]); Thread.sleep(forTimeInterval: 2) }
                    for _ in 0..<4 where !ok { ok = self.teks(["connect", ip + ":5555"], 9).contains("connected to"); if !ok { Thread.sleep(forTimeInterval: 1) } }
                    if ok { self.catatSeri(ip + ":5555"); UserDefaults.standard.set(ip + ":5555", forKey: "hp.luar") }
                }
                DispatchQueue.main.async {
                    self.menyiapkanLuar = false; if ok { self.alamatLuar = ip.map { $0 + ":5555" } }
                    self.pesan = ip == nil ? "Tailscale di HP belum aktif. Buka aplikasinya, masuk dengan akun yang sama, lalu nyalakan." : ok ? "Siap. HP bisa dibuka dari WiFi mana pun selama HP tidak restart." : "Belum tersambung. Pastikan Tailscale di HP dan Mac memakai akun yang sama."
                    self.periksa()
                }
            }
        }
    }
    func matikanWifi() {
        guard let a = alat, a.wifi, !a.luar, sesi == nil else { return }
        for k in ["hp.wifi", "hp.luar"] { UserDefaults.standard.removeObject(forKey: k) }; alamatLuar = nil
        antrean.async { self.jalan(["-s", a.seri, "usb"]); self.jalan(["disconnect", a.seri]); DispatchQueue.main.async { self.periksa() } }
    }

    func muatRekaman() {
        guard !contoh else { return }
        let f = (try? FileManager.default.contentsOfDirectory(at: Self.folderRekaman, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        func tgl(_ u: URL) -> Date { (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast }
        rekaman = Array(f.filter { $0.pathExtension == "mp4" }.sorted { tgl($0) > tgl($1) }.prefix(4))
    }
}

// MARK: Halaman

struct KendaliHPPage: View {
    @ObservedObject private var hp = PusatHP.shared
    var body: some View {
        GeometryReader { g in
            HStack(alignment: .top, spacing: 44) {
                BingkaiHP(hp: hp, tinggi: min(g.size.height - 56, 760))
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 26) {
                        kepala
                        if let p = hp.pesan { Text(p).font(.j(.callout)).foregroundColor(.jagaGold).fixedSize(horizontal: false, vertical: true) }
                        if hp.mesin != .siap { pasang } else if hp.alat?.status != .siap { sambungkan } else { kendali }
                    }.frame(maxWidth: 760, alignment: .leading).padding(.bottom, 30)
                }
            }
            .padding(.horizontal, 36).padding(.top, 18)
            .frame(maxWidth: 1240, maxHeight: .infinity, alignment: .top).frame(maxWidth: .infinity)
        }
        .onAppear { hp.tampil(true) }.onDisappear { hp.tampil(false) }
    }

    private var kepala: some View {
        VStack(alignment: .leading, spacing: 5) {
            TeksSandi(hp.siap ? hp.alat?.nama ?? "HP" : "Kendali HP").font(.j(.largeTitle))
            Text(keterangan).font(.j(.callout)).foregroundColor(.redup)
        }
    }
    private var keterangan: String {
        guard let a = hp.alat, hp.siap else { return "Lihat dan pakai HP Android kamu dari Mac ini" }
        return ["Android \(a.versi)", a.luar ? "tersambung lewat internet" : a.wifi ? "tersambung lewat WiFi" : "tersambung lewat kabel", a.baterai > 0 ? "baterai \(a.baterai)%" : nil].compactMap { $0 }.joined(separator: ", ")
    }

    private var pasang: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Pasang mesin kendali").font(.j(.title3))
            Text("Mesinnya scrcpy, aplikasi gratis dan sumber terbuka. Jagaku mengunduhnya sekali dari rilis resminya, sekitar 13 MB, lalu memeriksa keasliannya.").font(.j(.body)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true)
            if case .gagal(let s) = hp.mesin { Text(s).font(.j(.callout)).foregroundColor(.neonPink).fixedSize(horizontal: false, vertical: true) }
            if hp.mesin == .unduh { HStack(spacing: 10) { ProgressView().controlSize(.small); Text("Mengunduh dan memeriksa…") } }
            else { Button("Pasang mesin kendali") { hp.pasangMesin() } }
        }.padding(22).frame(maxWidth: .infinity, alignment: .leading).background(PanelBG())
    }

    private var sambungkan: some View {
        VStack(alignment: .leading, spacing: 18) {
            if hp.alat?.status == .izin {
                Text("HP sudah terdeteksi").font(.j(.title3))
                Text("Buka kunci HP kamu. Akan muncul pertanyaan “Izinkan debugging USB?”. Centang “Selalu izinkan dari komputer ini”, lalu ketuk Izinkan.").font(.j(.body)).fixedSize(horizontal: false, vertical: true)
            } else if hp.alamatLuar != nil {
                Text("Mencari HP kamu…").font(.j(.title3))
                Text(hp.tailscaleMac ? "Pastikan HP di rumah menyala, tersambung internet, dan Tailscale-nya aktif. Kalau HP habis restart, sambungkan lagi pakai kabel." : "Tailscale di Mac ini belum aktif. Nyalakan dulu, lalu Jagaku menyambung sendiri.").font(.j(.body)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true)
                Button("Coba lagi sekarang") { hp.periksa(sambung: true) }
            } else {
                Text("Sambungkan HP vivo kamu").font(.j(.title3))
                langkah(1, "Aktifkan Opsi pengembang", "Buka Pengaturan, lalu Tentang ponsel. Cari Versi perangkat lunak atau Nomor build, dan ketuk 7 kali.")
                langkah(2, "Nyalakan USB debugging", "Buka Pengaturan, lalu Sistem atau Pengaturan lainnya, lalu Opsi pengembang. Kalau ada pilihan tentang simulasi sentuhan atau setelan keamanan USB, nyalakan juga.")
                langkah(3, "Pasang kabel data ke Mac ini", "Kalau HP bertanya kegunaan kabel, pilih Transfer file. Setelah itu ketuk Izinkan.")
            }
        }.padding(22).frame(maxWidth: .infinity, alignment: .leading).background(PanelBG())
    }
    private func langkah(_ n: Int, _ a: String, _ b: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Text("\(n)").font(.jaga(size: 26)).foregroundColor(.neonCyan).frame(width: 24)
            VStack(alignment: .leading, spacing: 4) { Text(a).font(.j(.headline)); Text(b).font(.j(.body)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true) }
        }
    }

    private var kendali: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack(spacing: 14) {
                Besar(simbol: "iphone", judul: "Layar HP", ket: hp.sesi == .layar ? "Sedang terbuka" : "Kendalikan pakai mouse", nyala: hp.sesi == .layar) { hp.layar() }
                Besar(simbol: "camera", judul: "Kamera", ket: hp.sesi == .kamera ? "Sedang terbuka" : "Lihat dari Mac", nyala: hp.sesi == .kamera) { hp.kamera() }
                Besar(simbol: hp.merekam || hp.hitung > 0 ? "stop.circle" : "record.circle", judul: hp.merekam || hp.hitung > 0 ? "Berhenti" : "Rekam", ket: hp.merekam ? "Sedang merekam" : hp.hitung > 0 ? "Mulai dalam \(hp.hitung)" : "Video kamera", nyala: hp.merekam || hp.hitung > 0, warna: .neonPink) { hp.merekam || hp.hitung > 0 ? hp.berhenti() : hp.rekam() }
            }
            bagian("Tombol HP") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    Kecil("lock.open", "Buka kunci") { hp.bukaKunci() }; Kecil("lock", "Kunci HP") { hp.sesi == .layar ? hp.tutupJendela() : hp.tekan(.kunci) }
                    Kecil("photo.on.rectangle", "Galeri") { hp.galeri() }; Kecil("house", "Beranda") { hp.tekan(.beranda) }
                    Kecil("arrow.uturn.backward", "Kembali") { hp.tekan(.kembali) }; Kecil("square.on.square", "Aplikasi") { hp.tekan(.aplikasi) }
                    Kecil("speaker.wave.1", "Pelankan") { hp.tekan(.pelan) }; Kecil("speaker.wave.3", "Keraskan") { hp.tekan(.keras) }
                }
                Text("Saat membuka kunci, ketik PIN kamu di jendela layar HP. Kalau layar PIN tampak hitam, ketik saja lalu tekan Enter. PIN tidak disimpan Jagaku.").font(.j(.caption)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true)
            }
            bagian("Setelan kamera") {
                HStack(spacing: 26) {
                    Pilih("Kamera", ["Belakang", "Depan"], $hp.kameraDepan) { hp.terapkan() }
                    Pilih("Posisi HP", ["Rebah", "Tegak"], $hp.tegak) { hp.terapkan() }
                    Pilih("Kualitas", hp.alat?.luar == true ? ["Hemat", "Full HD"] : ["Full HD", "4K"], $hp.tajam) { hp.terapkan() }
                    Pilih("Lampu", ["Mati", "Nyala"], $hp.lampu) { hp.terapkan() }.disabled(hp.kameraDepan).opacity(hp.kameraDepan ? 0.4 : 1)
                }.disabled(hp.merekam || hp.hitung > 0)
                Text("Di jendela kamera, tekan ⌘↑ dan ⌘↓ untuk zoom.").font(.j(.caption)).foregroundColor(.redup)
            }
            bagian("Sambungan dan rekaman layar") {
                HStack(spacing: 10) {
                    if hp.alat?.luar == true { EmptyView() }
                    else if hp.alat?.wifi == true { Button("Matikan sambungan WiFi") { hp.matikanWifi() }.disabled(hp.sesi != nil) }
                    else { Button(hp.menyambung ? "Menyambungkan…" : "Pakai tanpa kabel") { hp.pakaiWifi() }.disabled(hp.menyambung || hp.sesi != nil) }
                    Button("Rekam layar HP") { hp.rekam(.layar) }.disabled(hp.merekam || hp.hitung > 0)
                }
            }
            if hp.alat?.luar != true { bagian("Dari luar rumah") {
                Text(hp.alamatLuar != nil ? "Sudah siap. HP ditinggal di rumah, lalu buka halaman ini dari WiFi mana pun. Siapkan ulang kalau HP habis restart." : "Pasang Tailscale di HP dan Mac, lalu masuk dengan akun yang sama. Setelah itu klik Siapkan selagi HP masih tersambung di sini.").font(.j(.body)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button(hp.menyiapkanLuar ? "Menyiapkan…" : hp.alamatLuar != nil ? "Siapkan ulang" : "Siapkan") { hp.siapkanLuar() }.disabled(hp.menyiapkanLuar || hp.sesi != nil)
                    if !hp.tailscaleMac { Button("Unduh Tailscale untuk Mac") { if let u = URL(string: "https://tailscale.com/download/mac") { NSWorkspace.shared.open(u) } } }
                }
            } }
            bagian("Rekaman") {
                if hp.rekaman.isEmpty { Text("Belum ada rekaman. Hasilnya nanti tersimpan di folder Film, Jagaku.").font(.j(.body)).foregroundColor(.redup) }
                ForEach(hp.rekaman, id: \.self) { u in
                    HStack { Text(u.deletingPathExtension().lastPathComponent).font(.j(.body)).lineLimit(1); Spacer(); Button("Putar") { NSWorkspace.shared.open(u) }; Button("Lihat di Finder") { NSWorkspace.shared.activateFileViewerSelecting([u]) } }
                }
            }
        }
    }
    private func bagian<V: View>(_ j: String, @ViewBuilder _ v: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 12) { Text(j).font(.j(.title3)); v() }
    }
}

/// Bingkai HP: cuplikan layarnya, atau keadaan jendela yang sedang terbuka
private struct BingkaiHP: View {
    @ObservedObject var hp: PusatHP
    let tinggi: CGFloat
    var body: some View {
        let l = tinggi * 0.462, r = l * 0.11
        ZStack {
            RoundedRectangle(cornerRadius: r, style: .continuous).fill(Color(red: 0.012, green: 0.026, blue: 0.04))
            if let g = hp.potret, hp.sesi == nil { Image(nsImage: g).resizable().interpolation(.high).aspectRatio(contentMode: .fill).frame(width: l - 14, height: tinggi - 14).clipShape(RoundedRectangle(cornerRadius: r - 7, style: .continuous)) }
            else { isi.padding(24) }
            RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(hp.merekam ? Color.neonPink : Color.neonCyan.opacity(hp.siap ? 0.85 : 0.35), lineWidth: 2)
            RoundedRectangle(cornerRadius: r - 7, style: .continuous).strokeBorder(Color.neonCyan.opacity(0.16), lineWidth: 1).padding(7)
        }
        .frame(width: l, height: tinggi).shadow(color: (hp.merekam ? Color.neonPink : .neonCyan).opacity(hp.siap && JagaTheme.jarvis ? 0.28 : 0), radius: 26)
        .contentShape(Rectangle()).onTapGesture { if hp.siap { hp.layar() } }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityLabel("Buka layar HP")
    }
    @ViewBuilder private var isi: some View {
        VStack(spacing: 16) {
            IkonHologram(symbol: hp.sesi == .kamera ? "camera" : "iphone", size: 92, warna: hp.merekam ? .neonPink : .neonCyan, nyala: hp.sesi != nil)
            if hp.hitung > 0 { Text("\(hp.hitung)").font(.jaga(size: 76)) }
            else if let m = hp.rekamSejak { TimelineView(.periodic(from: m, by: 1)) { c in Text(lama(c.date.timeIntervalSince(m))).font(.jaga(size: 44)).monospacedDigit() }; Text("Sedang merekam").foregroundColor(.neonPink) }
            else { Text(hp.mencari ? "Menyambungkan lagi…" : hp.membuka ? "Membuka…" : hp.sesi == .layar ? "Layar HP sedang terbuka" : hp.sesi == .kamera ? "Kamera sedang terbuka" : hp.siap ? "Klik untuk membuka" : "Belum tersambung").font(.j(.headline)).multilineTextAlignment(.center) }
            if hp.mencari { Button("Berhenti mencoba") { hp.batalPulih() } }
            if hp.sesi != nil, !hp.merekam, !hp.membuka { Button("Tutup jendela") { hp.tutupJendela() } }
        }
    }
    private func lama(_ t: Double) -> String { let n = max(0, Int(t)); return String(format: "%02d.%02d", n / 60, n % 60) }
}

private struct Besar: View {
    let simbol: String, judul: String, ket: String, nyala: Bool
    var warna: Color = .neonCyan
    let aksi: () -> Void
    @State private var hover = false
    var body: some View {
        Button { Bunyi.klik.main(); aksi() } label: {
            VStack(alignment: .leading, spacing: 12) {
                IkonHologram(symbol: simbol, size: 54, warna: warna, nyala: nyala || hover)
                VStack(alignment: .leading, spacing: 3) { Text(judul).font(.j(.title3)).foregroundColor(.primary); Text(ket).font(.j(.callout)).foregroundColor(nyala ? warna : .redup).lineLimit(1) }
            }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(PanelBG(aksen: warna, nyala: nyala || hover)).contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { hover = $0 }
    }
}

private struct Kecil: View {
    let simbol: String, judul: String, aksi: () -> Void
    @State private var hover = false
    init(_ s: String, _ j: String, _ a: @escaping () -> Void) { simbol = s; judul = j; aksi = a }
    var body: some View {
        Button { Bunyi.klik.main(); aksi() } label: {
            HStack(spacing: 10) { Image(systemName: simbol).font(.system(size: 15, weight: .light)).frame(width: 22).foregroundColor(.neonCyan); Text(judul).font(.j(.body)).foregroundColor(.primary).lineLimit(1); Spacer(minLength: 0) }
                .padding(.horizontal, 12).frame(height: 44).background(Color.neonCyan.opacity(hover ? 0.16 : 0.06)).overlay(Rectangle().stroke(Color.neonCyan.opacity(hover ? 0.7 : 0.22), lineWidth: 1)).contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { hover = $0 }
    }
}

/// Dua pilihan berdampingan; pilihan kedua = true
private struct Pilih: View {
    let judul: String, isi: [String]
    @Binding var nilai: Bool
    let ganti: () -> Void
    init(_ j: String, _ i: [String], _ n: Binding<Bool>, _ g: @escaping () -> Void) { judul = j; isi = i; _nilai = n; ganti = g }
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(judul).font(.j(.callout)).foregroundColor(.redup)
            HStack(spacing: 0) {
                ForEach(0..<2, id: \.self) { i in
                    let on = nilai == (i == 1)
                    Button { guard !on else { return }; nilai = i == 1; Bunyi.klik.main(); ganti() } label: {
                        Text(isi[i]).font(.j(.callout)).fixedSize().padding(.horizontal, 11).frame(height: 32).foregroundColor(on ? .tinta : .primary).background(on ? Color.neonCyan : Color.neonCyan.opacity(0.06)).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                }
            }.overlay(Rectangle().stroke(Color.neonCyan.opacity(0.35), lineWidth: 1))
        }
    }
}

// MARK: Perintah suara

extension AppCommand {
    static func perintahHP(_ t: String) -> Hasil? {
        let hp = PusatHP.shared, H = #"(hp|ponsel|handphone|hape|android)( ku| aku| saya|ku|nya)?"#
        func h(_ s: String, _ f: @escaping () -> Void) -> Hasil {
            Hasil(hp.mesin == .siap ? s : "Mesin kendali HP belum dipasang. Klik Pasang di halaman Kendali HP.", lengkap: true, buka: Page.hp.rawValue, efek: { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: f) })
        }
        if hp.merekam || hp.hitung > 0, cocokPola(t, #"^(berhenti|stop|selesai|udah|sudah|cukup|setop|hentikan)( (rekam|merekam|rekaman|rekamannya|rekam video|videonya))?$"#) { return h("Rekaman selesai dan tersimpan di Mac.") { hp.berhenti() } }
        if cocokPola(t, #"^(mulai )?(rekam|merekam) (layar )"# + H + "$") { return h("Oke, layar HP aku rekam.") { hp.rekam(.layar) } }
        if cocokPola(t, #"^(mulai )?(rekam|merekam)( video| kamera)*( pakai| pake| dari| dengan| di)?( kamera)? "# + H + "$") || (hp.sesi == .kamera && cocokPola(t, #"^(mulai )?(rekam|merekam)( video| sekarang)*$"#)) { return h("Siap, rekaman mulai dalam tiga hitungan.") { hp.rekam() } }
        if cocokPola(t, "^(buka|bukain|bukakan) (kunci|kuncian) (layar )?" + H + "$") { return h("Layar HP aku nyalakan. Ketik PIN kamu di jendelanya.") { hp.bukaKunci() } }
        if cocokPola(t, "^(kunci|matikan layar) " + H + "$") { return h("Oke, HP aku kunci.") { hp.sesi == .layar ? hp.tutupJendela() : hp.tekan(.kunci) } }
        if cocokPola(t, "^(buka|lihat|liat|tampilkan) (galeri|gallery|galery|foto|foto foto)( di)? " + H + "$") { return h("Membuka galeri HP.") { hp.galeri() } }
        if let g = grup(t, "^(?:buka|nyalakan|lihat|tampilkan|pakai) kamera(?: (depan|belakang))? (?:hp|ponsel|handphone|hape|android)(?: ?ku| aku| saya|nya)?(?: (depan|belakang))?$") {
            let d = g.dropFirst().compactMap { $0 }.first { $0 == "depan" || $0 == "belakang" }
            return h("Membuka kamera HP.") { hp.kamera(depan: d.map { $0 == "depan" }) }
        }
        if hp.sesi == .kamera, !hp.merekam, cocokPola(t, "^(ganti|balik|putar|tukar|pindah)( ke)? kamera( nya| depan| belakang)?$") { return h("Kameranya aku ganti.") { hp.kamera(depan: t.hasSuffix("depan") ? true : t.hasSuffix("belakang") ? false : !hp.kameraDepan) } }
        if cocokPola(t, "^(tutup) (layar |kamera |jendela )?" + H + "$"), hp.sesi != nil { return h("Oke, aku tutup.") { hp.tutupJendela() } }
        if cocokPola(t, "^(buka|tampilkan|lihat|liat|kendalikan|kontrol|pakai|remote) (layar )?" + H + "$") { return h("Membuka layar HP.") { hp.layar() } }
        return nil
    }
}
