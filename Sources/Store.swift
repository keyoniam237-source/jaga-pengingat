import Foundation

extension Notification.Name {
    static let jagaConfigChanged = Notification.Name("JagaConfigChanged")
    static let jagaBukaBelanja = Notification.Name("JagaBukaBelanja")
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

    private func track<T: Syncable>(_ old: [T], _ new: inout [T], kind: String, now: Int64, into changes: inout [PendingChange]) {
        let oldMap = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for i in new.indices {
            if let o = oldMap[new[i].id], o.sameContent(new[i]) { continue }
            new[i].updatedAt = now
            changes.append(PendingChange(id: new[i].id.uuidString.lowercased(), kind: kind,
                                         json: Store.json(new[i]), deleted: false, updatedAt: now))
        }
        let ids = Set(new.map { $0.id })
        for o in old where !ids.contains(o.id) {
            changes.append(PendingChange(id: o.id.uuidString.lowercased(), kind: kind, json: "{}", deleted: true, updatedAt: now))
        }
    }

    private func trackChanges(old: AppConfig) {
        let now = Store.nowMs()
        var cfg = config
        var changes: [PendingChange] = []
        track(old.reminders, &cfg.reminders, kind: "reminder", now: now, into: &changes)
        track(old.todos, &cfg.todos, kind: "todo", now: now, into: &changes)
        track(old.schools, &cfg.schools, kind: "school", now: now, into: &changes)
        track(old.homework, &cfg.homework, kind: "homework", now: now, into: &changes)
        track(old.gymPlans, &cfg.gymPlans, kind: "gym", now: now, into: &changes)
        track(old.gymLogs, &cfg.gymLogs, kind: "gymlog", now: now, into: &changes)
        if old.body != cfg.body {
            cfg.bodyUpdatedAt = now
            changes.append(PendingChange(id: "body", kind: "setting", json: Store.json(cfg.body), deleted: false, updatedAt: now))
        }
        if old.budget != cfg.budget, let b = cfg.budget {
            cfg.budgetUpdatedAt = now
            changes.append(PendingChange(id: "budget", kind: "setting", json: Store.json(b), deleted: false, updatedAt: now))
        }
        if old.prayer != cfg.prayer {
            cfg.prayerUpdatedAt = now
            changes.append(PendingChange(id: "prayer", kind: "setting", json: Store.json(cfg.prayer), deleted: false, updatedAt: now))
        }
        guard !changes.isEmpty else { return }
        config = cfg
        onLocalChanges?(changes)
    }

    private func asChanges<T: Syncable>(_ arr: [T], kind: String) -> [PendingChange] {
        arr.map { PendingChange(id: $0.id.uuidString.lowercased(), kind: kind, json: Store.json($0),
                                deleted: false, updatedAt: max($0.updatedAt, 1)) }
    }

    /// Semua data lokal sebagai perubahan (dipakai saat pertama kali masuk akun).
    func allAsChanges() -> [PendingChange] {
        var out = asChanges(config.reminders, kind: "reminder")
        out += asChanges(config.todos, kind: "todo")
        out += asChanges(config.schools, kind: "school")
        out += asChanges(config.homework, kind: "homework")
        out += asChanges(config.gymPlans, kind: "gym")
        out += asChanges(config.gymLogs, kind: "gymlog")
        if config.body.isSet {
            out.append(PendingChange(id: "body", kind: "setting", json: Store.json(config.body), deleted: false, updatedAt: max(config.bodyUpdatedAt, 1)))
        }
        if let b = config.budget {
            out.append(PendingChange(id: "budget", kind: "setting", json: Store.json(b), deleted: false, updatedAt: max(config.budgetUpdatedAt, 1)))
        }
        out.append(PendingChange(id: "prayer", kind: "setting", json: Store.json(config.prayer),
                                 deleted: false, updatedAt: max(config.prayerUpdatedAt, 1)))
        return out
    }

    // MARK: Terapkan data dari server (aturan: yang terakhir diubah menang)

    private func apply<T: Syncable>(_ it: RemoteItem, to arr: inout [T], dec: JSONDecoder) -> Bool {
        guard let uuid = UUID(uuidString: it.id) else { return false }
        let idx = arr.firstIndex { $0.id == uuid }
        if it.deleted {
            if let i = idx, arr[i].updatedAt <= it.updatedAt { arr.remove(at: i); return true }
            return false
        }
        guard var v = try? dec.decode(T.self, from: it.data) else { return false }
        v.id = uuid
        v.updatedAt = it.updatedAt
        if let i = idx {
            if arr[i].updatedAt < it.updatedAt { arr[i] = v; return true }
            return false
        }
        arr.append(v)
        return true
    }

    func applyRemote(_ items: [RemoteItem], skip: Set<String>) {
        var cfg = config
        var changed = false
        let dec = JSONDecoder()

        for it in items where !skip.contains(it.id) {
            switch it.kind {
            case "reminder": if apply(it, to: &cfg.reminders, dec: dec) { changed = true }
            case "todo": if apply(it, to: &cfg.todos, dec: dec) { changed = true }
            case "school": if apply(it, to: &cfg.schools, dec: dec) { changed = true }
            case "homework": if apply(it, to: &cfg.homework, dec: dec) { changed = true }
            case "gym": if apply(it, to: &cfg.gymPlans, dec: dec) { changed = true }
            case "gymlog": if apply(it, to: &cfg.gymLogs, dec: dec) { changed = true }
            case "setting":
                if it.id == "body", !it.deleted, it.updatedAt > cfg.bodyUpdatedAt,
                   let b = try? dec.decode(BodyProfile.self, from: it.data) {
                    cfg.body = b
                    cfg.bodyUpdatedAt = it.updatedAt
                    changed = true
                }
                if it.id == "budget", !it.deleted, it.updatedAt > cfg.budgetUpdatedAt {
                    cfg.budget = try? dec.decode(Anggaran.self, from: it.data)   // tidak terbaca = nil, supaya tidak pernah ditimpa
                    cfg.budgetUpdatedAt = it.updatedAt
                    changed = true
                }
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
