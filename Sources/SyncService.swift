import Foundation
import Network
import Security

struct Account: Codable, Equatable {
    var id: String
    var wa: String
    var name: String
    var plan: String
    var planUntil: Date?
    var hasPass: Bool = true
    var userType: String?

    var isPro: Bool {
        plan == "pro" || plan == "lifetime" || (plan == "trial" && (planUntil ?? .distantPast) > Date())
    }

    var planLabel: String {
        switch plan {
        case "lifetime": return "Pro Seumur Hidup"
        case "pro": return "Pro"
        case "trial": return isPro ? "Uji Coba Pro" : "Gratis (uji coba berakhir)"
        default: return "Gratis"
        }
    }

    var waDisplay: String { wa.hasPrefix("62") ? "0" + wa.dropFirst(2) : wa }

    init?(json: [String: Any]) {
        guard let id = json["id"] as? String, let wa = json["wa"] as? String else { return nil }
        self.id = id
        self.wa = wa
        self.name = (json["name"] as? String) ?? ""
        self.plan = (json["plan"] as? String) ?? "free"
        self.planUntil = (json["plan_until"] as? String).flatMap(SyncService.parseDate)
        self.hasPass = (json["has_pass"] as? Bool) ?? true
        self.userType = json["user_type"] as? String
    }
}

struct DeviceInfo: Identifiable {
    let id = UUID()
    let label: String
    let platform: String
    let lastSeen: Date?
    let isThis: Bool
}

enum SyncError: Error {
    case network(String)
    case server(String)
    case sessionExpired
}

/// Sinkron offline-first: semua perubahan disimpan dulu di Mac,
/// lalu dikirim ke server begitu ada internet.
final class SyncService: ObservableObject {
    static let baseURL = URL(string: "https://flwajaadllviewenerya.supabase.co")!
    static let anonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImZsd2FqYWFkbGx2aWV3ZW5lcnlhIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTQ1ODAwNTQsImV4cCI6MjExMDE1NjA1NH0.4cbRXNNtyLJB22mT3U77Er2_ar1b6Bj33NgjzdyOJdU"

    enum Phase: Equatable {
        case idle, syncing, offline
        case error(String)
    }

    @Published private(set) var account: Account? {
        didSet {
            let d = UserDefaults.standard
            let pending = d.string(forKey: UserType.pendingKey) ?? ""
            if !pending.isEmpty, account?.userType == pending { d.removeObject(forKey: UserType.pendingKey) }
            let still = d.string(forKey: UserType.pendingKey) ?? ""
            if account == nil { d.removeObject(forKey: UserType.pendingKey); d.set("", forKey: UserType.key) }
            else { d.set(still.isEmpty ? (account?.userType ?? "") : still, forKey: UserType.key) }
            if !still.isEmpty, account != nil, account?.userType != still { DispatchQueue.main.async { self.pushUserType() } }
        }
    }
    private var pushingType = false

    /// Simpan pilihan "menggunakan Jagaku sebagai" (lokal dulu, lalu dikirim ke server).
    func setUserType(_ t: String) {
        guard UserType.roles(t) != nil else { return }
        let d = UserDefaults.standard
        d.set(t, forKey: UserType.key)
        if sessionKey != nil { d.set(t, forKey: UserType.pendingKey) }
        objectWillChange.send()
        pushUserType()
    }

    private func pushUserType() {
        guard !pushingType, let key = sessionKey,
              let t = UserDefaults.standard.string(forKey: UserType.pendingKey), !t.isEmpty else { return }
        pushingType = true
        rpc("pr_set_type", ["p_key": key, "p_type": t]) { [weak self] res in
            guard let self = self else { return }
            self.pushingType = false
            if case .success(let o) = res, (o["ok"] as? Bool) == true,
               let a = o["account"] as? [String: Any], let acc = Account(json: a) {
                self.account = acc; self.file.account = acc; self.saveFile()
            }
        }
    }
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var lastSync: Date?
    @Published private(set) var devices: [DeviceInfo] = []
    @Published private(set) var isOnline = true
    @Published private(set) var pendingCount = 0

    var isLoggedIn: Bool { account != nil && sessionKey != nil }
    var isPro: Bool { account?.isPro ?? false }

    /// Sesi untuk halaman web di dalam aplikasi, supaya tidak perlu masuk akun dua kali.
    func sesiWeb() -> [String: String]? {
        guard let a = account, let k = sessionKey else { return nil }
        return ["key": k, "name": a.name]
    }

    private struct FileState: Codable {
        var cursor: Int64 = 0
        var dataVersion: Int?
        var pending: [String: PendingChange] = [:]
        var account: Account?
        var lastSync: Date?
    }

    private let store: Store
    private let fileURL: URL
    private let keyURL: URL
    private var file = FileState()
    private let monitor = NWPathMonitor()
    private var timer: Timer?
    private var debounce: DispatchWorkItem?
    private var running = false
    private var again = false

    init(store: Store) {
        self.store = store
        fileURL = store.directory.appendingPathComponent("sync.json")
        keyURL = store.directory.appendingPathComponent(".session")
        if let d = try? Data(contentsOf: fileURL), let f = try? JSONDecoder().decode(FileState.self, from: d) {
            file = f
        }
        if sessionKey == nil { file.account = nil }
        // Versi 2: data gym ikut disinkron — ambil ulang semua dari server sekali.
        // Versi 3: belanja & pengeluaran ikut disinkron.
        if (file.dataVersion ?? 1) < 3 { file.cursor = 0; file.dataVersion = 3 }
        // Versi 4: tanggal mulai belanja, ambil ulang supaya ikut terbaca (kecuali ada perubahan yang belum terkirim).
        if (file.dataVersion ?? 1) < 4 { if file.pending["budget"] == nil { file.cursor = 0; store.config.budgetUpdatedAt = 0 }; file.dataVersion = 4 }
        account = file.account
        lastSync = file.lastSync
        pendingCount = file.pending.count

        store.onLocalChanges = { [weak self] ch in
            DispatchQueue.main.async { self?.enqueue(ch) }
        }
    }

    func start() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                guard let self = self else { return }
                let online = path.status == .satisfied
                let was = self.isOnline
                self.isOnline = online
                if !online {
                    if self.isLoggedIn { self.phase = .offline }
                } else {
                    if self.phase == .offline { self.phase = .idle }
                    if !was { self.syncNow() }
                }
            }
        }
        monitor.start(queue: DispatchQueue(label: "id.jaga.pengingat.net"))

        let t = Timer(timeInterval: 60, repeats: true) { [weak self] _ in self?.syncNow() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.syncNow()
            self?.refreshClasses(force: true)
        }
    }

    // MARK: Kunci sesi (disimpan di file khusus, izin 600)

    private var sessionKey: String? {
        guard let s = try? String(contentsOf: keyURL, encoding: .utf8) else { return nil }
        let k = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return k.count >= 32 ? k : nil
    }

    private func setSessionKey(_ k: String?) {
        if let k = k {
            try? k.write(to: keyURL, atomically: true, encoding: .utf8)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: keyURL.path)
        } else {
            try? FileManager.default.removeItem(at: keyURL)
        }
    }

    private static func newKey() -> String {
        var b = [UInt8](repeating: 0, count: 32)
        if SecRandomCopyBytes(kSecRandomDefault, b.count, &b) != errSecSuccess {
            for i in b.indices { b[i] = UInt8.random(in: 0...255) }
        }
        return b.map { String(format: "%02x", $0) }.joined()
    }

    private func saveFile() {
        if let d = try? JSONEncoder().encode(file) { try? d.write(to: fileURL, options: .atomic) }
        pendingCount = file.pending.count
    }

    // MARK: Masuk / keluar

    func sendCode(wa: String, done: @escaping (String?) -> Void) {
        var req = URLRequest(url: Self.baseURL.appendingPathComponent("functions/v1/jp-otp"))
        req.httpMethod = "POST"
        req.timeoutInterval = 25
        addHeaders(&req)
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["wa": wa])
        URLSession.shared.dataTask(with: req) { data, _, err in
            var msg: String?
            if let err = err {
                msg = "Tidak bisa terhubung ke internet. (\(err.localizedDescription))"
            } else if let d = data, let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] {
                if (o["ok"] as? Bool) != true { msg = (o["error"] as? String) ?? "Gagal mengirim kode." }
            } else {
                msg = "Jawaban server tidak dikenali."
            }
            DispatchQueue.main.async { done(msg) }
        }.resume()
    }

    func login(wa: String, code: String, done: @escaping (String?) -> Void) {
        let key = sessionKey ?? Self.newKey()
        setSessionKey(key)
        let dev = Host.current().localizedName ?? "Mac"
        rpc("pr_login", ["p_wa": wa, "p_otp": code.trimmingCharacters(in: .whitespaces), "p_key": key,
                         "p_dev": dev, "p_platform": "mac"]) { [weak self] res in
            guard let self = self else { return }
            switch res {
            case .success(let o):
                guard (o["ok"] as? Bool) == true, let a = o["account"] as? [String: Any], let acc = Account(json: a) else {
                    done((o["error"] as? String) ?? "Gagal masuk.")
                    return
                }
                self.account = acc
                self.file.account = acc
                self.file.cursor = 0
                self.file.pending = [:]
                for c in self.store.allAsChanges() { self.file.pending[c.id] = c }
                self.saveFile()
                self.phase = .idle
                done(nil)
                self.syncNow()
                self.refreshDevices()
            case .failure(let e):
                done(Self.describe(e))
            }
        }
    }

    // MARK: Daftar / masuk dengan kata sandi

    private func finishLogin(_ o: [String: Any], done: @escaping (String?) -> Void) {
        guard (o["ok"] as? Bool) == true, let a = o["account"] as? [String: Any], let acc = Account(json: a) else {
            done((o["error"] as? String) ?? "Gagal masuk.")
            return
        }
        account = acc
        file.account = acc
        file.cursor = 0
        file.pending = [:]
        for c in store.allAsChanges() { file.pending[c.id] = c }
        saveFile()
        phase = .idle
        done(nil)
        syncNow()
        refreshDevices()
    }

    func register(wa: String, name: String, password: String, type: String = "", done: @escaping (String?) -> Void) {
        let key = sessionKey ?? Self.newKey()
        setSessionKey(key)
        rpc("pr_register", ["p_wa": wa, "p_name": name, "p_pass": password, "p_key": key,
                            "p_dev": Host.current().localizedName ?? "Mac", "p_platform": "mac", "p_type": type]) { [weak self] res in
            switch res {
            case .success(let o): self?.finishLogin(o, done: done)
            case .failure(let e): done(Self.describe(e))
            }
        }
    }

    func loginPassword(wa: String, password: String, done: @escaping (String?) -> Void) {
        let key = sessionKey ?? Self.newKey()
        setSessionKey(key)
        rpc("pr_login_pass", ["p_wa": wa, "p_pass": password, "p_key": key,
                              "p_dev": Host.current().localizedName ?? "Mac", "p_platform": "mac"]) { [weak self] res in
            switch res {
            case .success(let o): self?.finishLogin(o, done: done)
            case .failure(let e): done(Self.describe(e))
            }
        }
    }

    func setPassword(old: String, new: String, done: @escaping (String?) -> Void) {
        guard let key = sessionKey else { done("Masuk akun dulu."); return }
        rpc("pr_set_pass", ["p_key": key, "p_old": old, "p_new": new]) { [weak self] res in
            switch res {
            case .success(let o):
                guard (o["ok"] as? Bool) == true else { done((o["error"] as? String) ?? "Gagal menyimpan."); return }
                if let a = o["account"] as? [String: Any], let acc = Account(json: a) {
                    self?.account = acc; self?.file.account = acc; self?.saveFile()
                }
                done(nil)
            case .failure(let e): done(Self.describe(e))
            }
        }
    }

    func logout() {
        if let key = sessionKey { rpc("pr_logout", ["p_key": key]) { _ in } }
        setSessionKey(nil)
        file = FileState()
        saveFile()
        account = nil
        devices = []
        lastSync = nil
        phase = .idle
    }

    func setName(_ name: String) {
        guard let key = sessionKey else { return }
        rpc("pr_set_name", ["p_key": key, "p_name": name]) { [weak self] res in
            if case .success(let o) = res, let a = o["account"] as? [String: Any], let acc = Account(json: a) {
                self?.account = acc
                self?.file.account = acc
                self?.saveFile()
            }
        }
    }

    func refreshDevices() {
        guard let key = sessionKey else { return }
        rpc("pr_me", ["p_key": key]) { [weak self] res in
            guard let self = self else { return }
            switch res {
            case .success(let o):
                if let a = o["account"] as? [String: Any], let acc = Account(json: a) {
                    self.account = acc; self.file.account = acc; self.saveFile()
                }
                let list = (o["devices"] as? [[String: Any]]) ?? []
                self.devices = list.map {
                    DeviceInfo(label: ($0["label"] as? String) ?? "Perangkat",
                               platform: ($0["platform"] as? String) ?? "",
                               lastSeen: ($0["last_seen"] as? String).flatMap(Self.parseDate),
                               isThis: ($0["this"] as? Bool) ?? false)
                }
            case .failure(.sessionExpired):
                self.handleExpired()
            case .failure:
                break
            }
        }
    }

    // MARK: Antrian & sinkron

    private func enqueue(_ changes: [PendingChange]) {
        guard isLoggedIn else { return }
        for c in changes {
            if let p = file.pending[c.id], p.updatedAt > c.updatedAt { continue }
            file.pending[c.id] = c
        }
        saveFile()
        debounce?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.syncNow() }
        debounce = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: w)
    }

    func syncNow() {
        guard let key = sessionKey, account != nil else { return }
        guard isOnline else { phase = .offline; return }
        if running { again = true; return }
        running = true
        phase = .syncing

        let batch = Array(file.pending.values.sorted { $0.updatedAt < $1.updatedAt }.prefix(400))
        let changes: [[String: Any]] = batch.map { p in
            let obj = (try? JSONSerialization.jsonObject(with: Data(p.json.utf8))) ?? [String: Any]()
            return ["id": p.id, "kind": p.kind, "deleted": p.deleted, "updated_at": NSNumber(value: p.updatedAt), "data": obj]
        }

        rpc("pr_sync", ["p_key": key, "p_changes": changes, "p_since": NSNumber(value: file.cursor)]) { [weak self] res in
            guard let self = self else { return }
            self.running = false
            switch res {
            case .success(let o):
                guard (o["ok"] as? Bool) == true else {
                    self.phase = .error((o["error"] as? String) ?? "Gagal sinkron.")
                    break
                }
                for p in batch {
                    if let cur = self.file.pending[p.id], cur.updatedAt == p.updatedAt { self.file.pending[p.id] = nil }
                }
                let items = ((o["items"] as? [[String: Any]]) ?? []).compactMap(RemoteItem.init)
                for it in items {
                    if let p = self.file.pending[it.id], p.updatedAt < it.updatedAt { self.file.pending[it.id] = nil }
                }
                self.store.applyRemote(items, skip: Set(self.file.pending.keys))
                if let c = o["cursor"] as? NSNumber { self.file.cursor = c.int64Value }
                if let a = o["account"] as? [String: Any], let acc = Account(json: a) {
                    self.account = acc
                    self.file.account = acc
                }
                self.file.lastSync = Date()
                self.lastSync = self.file.lastSync
                self.refreshClasses()
                self.phase = .idle
                self.saveFile()
                if (o["more"] as? Bool) == true || batch.count >= 400 { self.again = true }
            case .failure(.sessionExpired):
                self.handleExpired()
            case .failure(let e):
                self.phase = .error(Self.describe(e))
            }
            if self.again {
                self.again = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.syncNow() }
            }
        }
    }

    fileprivate func handleExpired() {
        setSessionKey(nil)
        account = nil
        file.account = nil
        file.pending = [:]
        file.cursor = 0
        saveFile()
        phase = .error("Sesi berakhir. Silakan masuk lagi.")
    }

    // MARK: Kelas sekolah (kode kelas)

    private var classFetchedAt: [String: Date] = [:]

    /// Gabung jadwal kelas dari kode (tidak perlu login)
    func joinClass(code: String, done: @escaping (String?) -> Void) {
        let c = code.trimmingCharacters(in: .whitespaces).uppercased()
        rpc("pr_class_get", ["p_code": c]) { [weak self] res in
            guard let self = self else { return }
            switch res {
            case .success(let o):
                guard (o["ok"] as? Bool) == true else { done((o["error"] as? String) ?? "Kode tidak ditemukan."); return }
                var prof = SchoolProfile(name: (o["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Kelas \(c)")
                prof.classCode = c
                prof.className = [(o["name"] as? String) ?? "", (o["school"] as? String) ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
                prof.lessons = Self.decodeLessons(o["lessons"])
                self.store.config.schools.append(prof)
                self.classFetchedAt[c] = Date()
                done(nil)
            case .failure(let e):
                done(Self.describe(e))
            }
        }
    }

    /// Perbarui jadwal profil yang mengikuti kode kelas (maks. tiap 10 menit)
    func refreshClasses(force: Bool = false) {
        for prof in store.config.schools where prof.isFollowing {
            let c = prof.classCode
            if !force, let t = classFetchedAt[c], Date().timeIntervalSince(t) < 600 { continue }
            classFetchedAt[c] = Date()
            rpc("pr_class_get", ["p_code": c]) { [weak self] res in
                guard let self = self, case .success(let o) = res, (o["ok"] as? Bool) == true else { return }
                let lessons = Self.decodeLessons(o["lessons"])
                guard let i = self.store.config.schools.firstIndex(where: { $0.id == prof.id }) else { return }
                if self.store.config.schools[i].lessons != lessons { self.store.config.schools[i].lessons = lessons }
            }
        }
    }

    /// Bagikan jadwal profil sebagai kode kelas (perlu login)
    func shareClass(profileID: UUID, school: String, done: @escaping (String?, String?) -> Void) {
        guard let key = sessionKey else { done(nil, "Masuk akun dulu untuk membagikan jadwal."); return }
        guard let prof = store.config.schools.first(where: { $0.id == profileID }) else { return }
        let lessons = (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(prof.lessons))) ?? [Any]()
        rpc("pr_class_save", ["p_key": key, "p_code": prof.shareCode, "p_name": prof.name, "p_school": school, "p_lessons": lessons]) { [weak self] res in
            guard let self = self else { return }
            switch res {
            case .success(let o):
                guard (o["ok"] as? Bool) == true, let code = o["code"] as? String else {
                    done(nil, (o["error"] as? String) ?? "Gagal membagikan."); return
                }
                if let i = self.store.config.schools.firstIndex(where: { $0.id == profileID }), self.store.config.schools[i].shareCode != code {
                    self.store.config.schools[i].shareCode = code
                }
                done(code, nil)
            case .failure(.sessionExpired):
                self.handleExpired(); done(nil, "Sesi berakhir. Silakan masuk lagi.")
            case .failure(let e):
                done(nil, Self.describe(e))
            }
        }
    }

    static func decodeLessons(_ any: Any?) -> [Lesson] {
        guard let arr = any, let d = try? JSONSerialization.data(withJSONObject: arr),
              let l = try? JSONDecoder().decode([Lesson].self, from: d) else { return [] }
        return l
    }

    // MARK: Keluarga & kelas

    struct LinkPerson: Identifiable {
        let id: String        // link id
        let name: String
        let role: String      // ortu | guru
        let detail: String
    }
    @Published private(set) var members: [LinkPerson] = []
    @Published private(set) var managers: [LinkPerson] = []

    func refreshLinks() {
        guard let key = sessionKey else { return }
        rpc("pr_links_mine", ["p_key": key]) { [weak self] res in
            guard let self = self, case .success(let o) = res else { return }
            self.members = ((o["members"] as? [[String: Any]]) ?? []).map {
                let open = ($0["hw_open"] as? NSNumber)?.intValue ?? 0, done = ($0["hw_done"] as? NSNumber)?.intValue ?? 0
                return LinkPerson(id: ($0["link_id"] as? String) ?? UUID().uuidString,
                                  name: (($0["label"] as? String).flatMap { $0.isEmpty ? nil : $0 }) ?? (($0["name"] as? String) ?? "Anggota"),
                                  role: ($0["role"] as? String) ?? "ortu",
                                  detail: "PR/ujian: \(open) belum, \(done) selesai")
            }
            self.managers = ((o["managers"] as? [[String: Any]]) ?? []).map {
                LinkPerson(id: ($0["link_id"] as? String) ?? UUID().uuidString, name: ($0["name"] as? String) ?? "Pengelola",
                           role: ($0["role"] as? String) ?? "ortu", detail: "")
            }
        }
    }

    func joinLink(code: String, done: @escaping (String) -> Void) {
        guard let key = sessionKey else { done("Masuk akun dulu."); return }
        rpc("pr_link_join", ["p_key": key, "p_code": code.trimmingCharacters(in: .whitespaces).uppercased()]) { [weak self] res in
            guard let self = self else { return }
            switch res {
            case .success(let o):
                guard (o["ok"] as? Bool) == true else { done((o["error"] as? String) ?? "Kode tidak valid."); return }
                var msg = "Tersambung dengan \((o["manager_name"] as? String) ?? "pengelola")."
                if let cls = o["class"] as? [String: Any], let c = cls["code"] as? String,
                   !self.store.config.schools.contains(where: { $0.classCode == c }) {
                    var prof = SchoolProfile(name: ((cls["name"] as? String).flatMap { $0.isEmpty ? nil : $0 }) ?? "Kelas \(c)")
                    prof.classCode = c
                    prof.lessons = Self.decodeLessons(cls["lessons"])
                    self.store.config.schools.append(prof)
                    msg += " Jadwal kelas sudah masuk ke menu Sekolah."
                }
                self.refreshLinks()
                done(msg)
            case .failure(let e): done(Self.describe(e))
            }
        }
    }

    func createInvite(role: String, done: @escaping (String?, String?) -> Void) {
        guard let key = sessionKey else { done(nil, "Masuk akun dulu."); return }
        let classCode = role == "guru" ? (store.config.schools.first { $0.role == "guru" && !$0.shareCode.isEmpty }?.shareCode ?? "") : ""
        rpc("pr_link_invite", ["p_key": key, "p_role": role, "p_label": "", "p_class_code": classCode]) { res in
            switch res {
            case .success(let o):
                if (o["ok"] as? Bool) == true, let c = o["code"] as? String { done(c, nil) } else { done(nil, (o["error"] as? String) ?? "Gagal membuat kode.") }
            case .failure(let e): done(nil, Self.describe(e))
            }
        }
    }

    func removeLink(_ id: String) {
        guard let key = sessionKey else { return }
        rpc("pr_link_remove", ["p_key": key, "p_link": id]) { [weak self] _ in self?.refreshLinks() }
    }

    // MARK: Upgrade / pembayaran

    struct Plan: Hashable {
        let plan: String
        let label: String
        let price: Int
    }
    struct PayInfo {
        var plans: [Plan] = []
        var payInfo = ""
        var ownerWA = ""
    }
    struct Payment: Identifiable {
        let id: String
        let code: String
        let planLabel: String
        let amount: Int
        let status: String
        let createdAt: Date?
    }

    static func parsePayInfo(_ o: [String: Any]?) -> PayInfo {
        var p = PayInfo()
        guard let o = o else { return p }
        p.plans = ((o["plans"] as? [[String: Any]]) ?? []).map {
            Plan(plan: ($0["plan"] as? String) ?? "", label: ($0["label"] as? String) ?? "",
                 price: ($0["price"] as? NSNumber)?.intValue ?? 0)
        }
        p.payInfo = (o["pay_info"] as? String) ?? ""
        p.ownerWA = (o["owner_wa"] as? String) ?? ""
        return p
    }

    static func parsePayment(_ x: [String: Any]) -> Payment {
        Payment(id: (x["id"] as? String) ?? UUID().uuidString, code: (x["code"] as? String) ?? "",
                planLabel: (x["plan_label"] as? String) ?? "", amount: (x["amount"] as? NSNumber)?.intValue ?? 0,
                status: (x["status"] as? String) ?? "", createdAt: (x["created_at"] as? String).flatMap(parseDate))
    }

    func payInfo(done: @escaping (PayInfo) -> Void) {
        rpc("pr_pay_info", [:]) { res in
            if case .success(let o) = res { done(Self.parsePayInfo(o)) } else { done(PayInfo()) }
        }
    }

    func requestUpgrade(plan: String, done: @escaping (Payment?, PayInfo, String?) -> Void) {
        guard let key = sessionKey else { done(nil, PayInfo(), "Masuk akun dulu."); return }
        rpc("pr_pay_request", ["p_key": key, "p_plan": plan]) { res in
            switch res {
            case .success(let o):
                guard (o["ok"] as? Bool) == true, let p = o["payment"] as? [String: Any] else {
                    done(nil, PayInfo(), (o["error"] as? String) ?? "Gagal membuat tagihan."); return
                }
                done(Self.parsePayment(p), Self.parsePayInfo(o["info"] as? [String: Any]), nil)
            case .failure(let e):
                done(nil, PayInfo(), Self.describe(e))
            }
        }
    }

    // MARK: HTTP

    private func addHeaders(_ req: inout URLRequest) {
        req.setValue(Self.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer " + Self.anonKey, forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    }

    private func rpc(_ fn: String, _ body: [String: Any], done: @escaping (Result<[String: Any], SyncError>) -> Void) {
        var req = URLRequest(url: Self.baseURL.appendingPathComponent("rest/v1/rpc/\(fn)"))
        req.httpMethod = "POST"
        req.timeoutInterval = 25
        addHeaders(&req)
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        URLSession.shared.dataTask(with: req) { data, resp, err in
            let result: Result<[String: Any], SyncError>
            if let err = err {
                result = .failure(.network(err.localizedDescription))
            } else {
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                let obj = data.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
                if code == 200, let o = obj {
                    result = .success(o)
                } else {
                    let msg = (obj?["message"] as? String) ?? "HTTP \(code)"
                    result = .failure(msg.contains("SESI_HABIS") ? .sessionExpired : .server(msg))
                }
            }
            DispatchQueue.main.async { done(result) }
        }.resume()
    }

    static func describe(_ e: SyncError) -> String {
        switch e {
        case .network: return "Tidak ada internet. Perubahan disimpan dan dikirim otomatis nanti."
        case .server(let m): return "Server: \(m)"
        case .sessionExpired: return "Sesi berakhir. Silakan masuk lagi."
        }
    }

    static func parseDate(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        let plain = s.replacingOccurrences(of: "\\.\\d+", with: "", options: .regularExpression)
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: plain)
    }
}
