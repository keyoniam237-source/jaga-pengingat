import Foundation
import Network
import Security

struct Account: Codable, Equatable {
    var id: String
    var wa: String
    var name: String
    var plan: String
    var planUntil: Date?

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

    @Published private(set) var account: Account?
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var lastSync: Date?
    @Published private(set) var devices: [DeviceInfo] = []
    @Published private(set) var isOnline = true
    @Published private(set) var pendingCount = 0

    var isLoggedIn: Bool { account != nil && sessionKey != nil }
    var isPro: Bool { account?.isPro ?? false }

    private struct FileState: Codable {
        var cursor: Int64 = 0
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
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.syncNow() }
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

    private func handleExpired() {
        setSessionKey(nil)
        account = nil
        file.account = nil
        file.pending = [:]
        file.cursor = 0
        saveFile()
        phase = .error("Sesi berakhir. Silakan masuk lagi.")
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
