import Foundation
import SQLite3

struct MirroredNotification {
    let bundleID: String
    let title: String
    let subtitle: String
    let body: String
}

/// Membaca database Pusat Notifikasi macOS (butuh Full Disk Access)
/// dan meneruskan setiap notifikasi baru ke Touch Bar.
final class NotificationWatcher: ObservableObject {
    enum Status: Equatable {
        case off
        case ok
        case noAccess(String)
    }

    @Published private(set) var status: Status = .off
    var onNotification: ((MirroredNotification) -> Void)?

    private var timer: Timer?
    private var lastRecID: Int64 = -1
    private let ownBundleID = (Bundle.main.bundleIdentifier ?? "").lowercased()

    func setEnabled(_ on: Bool) {
        if on {
            guard timer == nil else { return }
            lastRecID = -1
            poll()
            let t = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in self?.poll() }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        } else {
            timer?.invalidate()
            timer = nil
            if status != .off { status = .off }
        }
    }

    static func candidatePaths() -> [String] {
        var paths = [NSHomeDirectory() + "/Library/Group Containers/group.com.apple.usernoted/db2/db"]
        var buf = [CChar](repeating: 0, count: 1024)
        if confstr(_CS_DARWIN_USER_DIR, &buf, buf.count) > 0 {
            paths.append(String(cString: buf) + "com.apple.notificationcenter/db2/db")
        }
        return paths
    }

    private func poll() {
        var lastError = "Database notifikasi belum bisa dibaca. Beri izin Full Disk Access lalu buka ulang aplikasi."
        for path in Self.candidatePaths() {
            if let err = readDatabase(at: path) {
                lastError = err
                // fallback: salin ke folder sementara (untuk mode WAL read-only)
                if let copy = copyToTemp(path), readDatabase(at: copy) == nil {
                    setStatus(.ok); return
                }
                continue
            }
            setStatus(.ok)
            return
        }
        setStatus(.noAccess(lastError))
    }

    private func setStatus(_ s: Status) { if status != s { status = s } }

    /// nil = sukses, String = pesan error
    private func readDatabase(at path: String) -> String? {
        var db: OpaquePointer?
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            let msg = db.map { String(cString: sqlite3_errmsg($0)) } ?? "tidak bisa membuka"
            sqlite3_close(db)
            return msg
        }
        defer { sqlite3_close(db) }

        // 1) ambil rec_id terbesar
        var maxStmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT IFNULL(MAX(rec_id),0) FROM record", -1, &maxStmt, nil) == SQLITE_OK else {
            return String(cString: sqlite3_errmsg(db))
        }
        var maxID: Int64 = 0
        if sqlite3_step(maxStmt) == SQLITE_ROW { maxID = sqlite3_column_int64(maxStmt, 0) }
        sqlite3_finalize(maxStmt)

        if lastRecID < 0 || maxID < lastRecID {
            lastRecID = maxID      // start: abaikan notifikasi lama
            return nil
        }
        if maxID == lastRecID { return nil }

        // 2) ambil yang baru
        let sql = """
        SELECT r.rec_id, IFNULL(a.identifier,''), r.data
        FROM record r LEFT JOIN app a ON a.app_id = r.app_id
        WHERE r.rec_id > ? ORDER BY r.rec_id ASC LIMIT 20
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return String(cString: sqlite3_errmsg(db))
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, lastRecID)

        var found: [MirroredNotification] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let rec = sqlite3_column_int64(stmt, 0)
            lastRecID = max(lastRecID, rec)
            let bundle = sqlite3_column_text(stmt, 1).map { String(cString: $0) } ?? ""
            guard let blob = sqlite3_column_blob(stmt, 2) else { continue }
            let data = Data(bytes: blob, count: Int(sqlite3_column_bytes(stmt, 2)))
            if let n = Self.parse(data, bundle: bundle) { found.append(n) }
        }
        for n in found where n.bundleID.lowercased() != ownBundleID {
            onNotification?(n)
        }
        return nil
    }

    private func copyToTemp(_ path: String) -> String? {
        let fm = FileManager.default
        let dir = NSTemporaryDirectory() + "jaga-touchbar-db/"
        try? fm.removeItem(atPath: dir)
        try? fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
        guard (try? fm.copyItem(atPath: path, toPath: dir + "db")) != nil else { return nil }
        for ext in ["-wal", "-shm"] where fm.fileExists(atPath: path + ext) {
            try? fm.copyItem(atPath: path + ext, toPath: dir + "db" + ext)
        }
        return dir + "db"
    }

    static func parse(_ data: Data, bundle: String) -> MirroredNotification? {
        guard let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let plist = obj as? [String: Any] else { return nil }
        let req = plist["req"] as? [String: Any] ?? [:]
        let title = (req["titl"] as? String) ?? ""
        let sub = (req["subt"] as? String) ?? ""
        let body = (req["body"] as? String) ?? ""
        if title.isEmpty && body.isEmpty && sub.isEmpty { return nil }
        let app = (plist["app"] as? String) ?? ""
        return MirroredNotification(bundleID: app.isEmpty ? bundle : app,
                                    title: title, subtitle: sub, body: body)
    }
}
