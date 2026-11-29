import Foundation

extension Notification.Name {
    static let jagaConfigChanged = Notification.Name("JagaConfigChanged")
}

/// Satu perubahan lokal yang menunggu dikirim ke server.
struct PendingChange: Codable {
    var id: String
    var kind: String       // reminder | todo | setting
    var json: String       // isi data (JSON)
    var deleted: Bool
    var updatedAt: Int64
}

/// Satu baris data dari server.
struct RemoteItem {
    let id: String
    let kind: String
    let data: Data
    let deleted: Bool
    let updatedAt: Int64

    init?(_ d: [String: Any]) {
        guard let id = d["id"] as? String, let kind = d["kind"] as? String else { return nil }
        self.id = id
        self.kind = kind
        self.deleted = (d["deleted"] as? Bool) ?? false
        self.updatedAt = (d["updated_at"] as? NSNumber)?.int64Value ?? 0
        self.data = (try? JSONSerialization.data(withJSONObject: d["data"] ?? [String: Any]())) ?? Data("{}".utf8)
    }
}

final class Store: ObservableObject {
    static let shared = Store()

    @Published var config: AppConfig {
        didSet {
            guard !inDidSet else { return }
            inDidSet = true
            defer { inDidSet = false }
            if !applyingRemote { trackChanges(old: oldValue) }
            save()
            NotificationCenter.default.post(name: .jagaConfigChanged, object: nil)
        }
    }

    /// Dipanggil setiap ada perubahan lokal (untuk antrian sinkron).
    var onLocalChanges: (([PendingChange]) -> Void)?

    let directory: URL
    let fileURL: URL
    private var applyingRemote = false
    private var inDidSet = false

    static func nowMs() -> Int64 { Int64(Date().timeIntervalSince1970 * 1000) }

    static let dayFormatter: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f
    }()
    static var todayKey: String { dayFormatter.string(from: Date()) }

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        directory = base.appendingPathComponent("JagaTouchBar", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent("config.json")

        if let data = try? Data(contentsOf: fileURL) {
            if let cfg = try? JSONDecoder().decode(AppConfig.self, from: data) {
                config = cfg
            } else {
                try? data.write(to: directory.appendingPathComponent("config.rusak.bak.json"))
                config = AppConfig()
            }
        } else {
            config = AppConfig()
        }
        save()
    }

    func save() {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(config) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    static func json<T: Encodable>(_ v: T) -> String {
        guard let d = try? JSONEncoder().encode(v) else { return "{}" }
        return String(data: d, encoding: .utf8) ?? "{}"
    }

    // MARK: Deteksi perubahan lokal

    private func trackChanges(old: AppConfig) {
        let now = Store.nowMs()
        var cfg = config
        var changes: [PendingChange] = []

        let oldR = Dictionary(old.reminders.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for i in cfg.reminders.indices {
            if let o = oldR[cfg.reminders[i].id], o.sameContent(cfg.reminders[i]) { continue }
            cfg.reminders[i].updatedAt = now
            changes.append(PendingChange(id: cfg.reminders[i].id.uuidString.lowercased(), kind: "reminder",
                                         json: Store.json(cfg.reminders[i]), deleted: false, updatedAt: now))
        }
        let newR = Set(cfg.reminders.map { $0.id })
        for o in old.reminders where !newR.contains(o.id) {
            changes.append(PendingChange(id: o.id.uuidString.lowercased(), kind: "reminder", json: "{}", deleted: true, updatedAt: now))
        }

        let oldT = Dictionary(old.todos.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for i in cfg.todos.indices {
            if let o = oldT[cfg.todos[i].id], o.sameContent(cfg.todos[i]) { continue }
            cfg.todos[i].updatedAt = now
            changes.append(PendingChange(id: cfg.todos[i].id.uuidString.lowercased(), kind: "todo",
                                         json: Store.json(cfg.todos[i]), deleted: false, updatedAt: now))
        }
        let newT = Set(cfg.todos.map { $0.id })
        for o in old.todos where !newT.contains(o.id) {
            changes.append(PendingChange(id: o.id.uuidString.lowercased(), kind: "todo", json: "{}", deleted: true, updatedAt: now))
        }

        if old.prayer != cfg.prayer {
            cfg.prayerUpdatedAt = now
            changes.append(PendingChange(id: "prayer", kind: "setting", json: Store.json(cfg.prayer), deleted: false, updatedAt: now))
        }

        guard !changes.isEmpty else { return }
        config = cfg
        onLocalChanges?(changes)
    }

    /// Semua data lokal sebagai perubahan (dipakai saat pertama kali masuk akun).
    func allAsChanges() -> [PendingChange] {
        var out: [PendingChange] = []
        for r in config.reminders {
            out.append(PendingChange(id: r.id.uuidString.lowercased(), kind: "reminder", json: Store.json(r),
                                     deleted: false, updatedAt: max(r.updatedAt, 1)))
        }
        for t in config.todos {
            out.append(PendingChange(id: t.id.uuidString.lowercased(), kind: "todo", json: Store.json(t),
                                     deleted: false, updatedAt: max(t.updatedAt, 1)))
        }
        out.append(PendingChange(id: "prayer", kind: "setting", json: Store.json(config.prayer),
                                 deleted: false, updatedAt: max(config.prayerUpdatedAt, 1)))
        return out
    }

    // MARK: Terapkan data dari server (aturan: yang terakhir diubah menang)

    func applyRemote(_ items: [RemoteItem], skip: Set<String>) {
        var cfg = config
        var changed = false
        let dec = JSONDecoder()

        for it in items where !skip.contains(it.id) {
            switch it.kind {
            case "reminder":
                guard let uuid = UUID(uuidString: it.id) else { continue }
                let idx = cfg.reminders.firstIndex { $0.id == uuid }
                if it.deleted {
                    if let i = idx, cfg.reminders[i].updatedAt <= it.updatedAt { cfg.reminders.remove(at: i); changed = true }
                    continue
                }
                guard var r = try? dec.decode(Reminder.self, from: it.data) else { continue }
                r.id = uuid
                r.updatedAt = it.updatedAt
                if let i = idx {
                    if cfg.reminders[i].updatedAt < it.updatedAt { cfg.reminders[i] = r; changed = true }
                } else {
                    cfg.reminders.append(r); changed = true
                }
            case "todo":
                guard let uuid = UUID(uuidString: it.id) else { continue }
                let idx = cfg.todos.firstIndex { $0.id == uuid }
                if it.deleted {
                    if let i = idx, cfg.todos[i].updatedAt <= it.updatedAt { cfg.todos.remove(at: i); changed = true }
                    continue
                }
                guard var t = try? dec.decode(TodoItem.self, from: it.data) else { continue }
                t.id = uuid
                t.updatedAt = it.updatedAt
                if let i = idx {
                    if cfg.todos[i].updatedAt < it.updatedAt { cfg.todos[i] = t; changed = true }
                } else {
                    cfg.todos.append(t); changed = true
                }
            case "setting":
                if it.id == "prayer", !it.deleted, it.updatedAt > cfg.prayerUpdatedAt,
                   let p = try? dec.decode(PrayerSettings.self, from: it.data) {
                    cfg.prayer = p
                    cfg.prayerUpdatedAt = it.updatedAt
                    changed = true
                }
            default:
                continue
            }
        }

        if changed {
            applyingRemote = true
            config = cfg
            applyingRemote = false
        }
    }
}
