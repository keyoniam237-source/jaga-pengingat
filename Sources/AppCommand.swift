import Foundation

// MARK: - Perintah suara untuk isi Jagaku sendiri
// Contoh: "Halo Jagaku, buatkan jadwal tanggal 25 jam 10 pagi untuk rapat klien,
//          terus pindahkan ke tugas karena penting."
// Dikerjakan langsung di aplikasi (tanpa internet), lalu jawabannya dibacakan.

enum AppCommand {
    /// Jadwal terakhir yang dibuat lewat suara, untuk perintah "pindahkan jadwal tadi ke tugas".
    static var lastReminderID: UUID?

    private static let months = ["januari", "februari", "maret", "april", "mei", "juni", "juli",
                                 "agustus", "september", "oktober", "november", "desember"]
    private static let weekdays = ["minggu": 1, "ahad": 1, "senin": 2, "selasa": 3, "rabu": 4, "kamis": 5, "jumat": 6, "jum'at": 6, "sabtu": 7]

    private static func fmt(_ f: String) -> DateFormatter {
        let d = DateFormatter(); d.locale = Locale(identifier: "id_ID"); d.calendar = Calendar(identifier: .gregorian); d.dateFormat = f; return d
    }
    static let keyFmt = fmt("yyyy-MM-dd")
    private static let sayFmt = fmt("EEEE, d MMMM")

    /// Ambil ejaan asli (huruf besar) dari kalimat yang diucapkan.
    private static func asli(_ s: String, in raw: String) -> String {
        if let r = raw.range(of: s, options: .caseInsensitive) { let x = String(raw[r]); return x.prefix(1).uppercased() + x.dropFirst() }
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    static func handle(_ raw: String, now: Date = Date()) -> String? {
        let t = " " + raw.lowercased()
            .replacingOccurrences(of: "jum'at", with: "jumat")
            .replacingOccurrences(of: "to-do", with: "todo")
            .replacingOccurrences(of: "to do", with: "todo") + " "
        func has(_ w: [String]) -> Bool { w.contains { t.contains($0) } }

        let wantsSchedule = has(["jadwal", "pengingat", "alarm", "ingatkan", "ingetin", "agenda"]) &&
            has(["buat", "bikin", "tambah", "pasang", "pengen ada", "ingin ada", "mau ada", "ingatkan", "ingetin", "jadwalkan", "catat"])
        let toTask = has([" tugas", "todo"]) && has(["pindah", "masukkan", "masukin", "masukan", "jadikan", "jadiin", "taruh", "simpan", "tambahkan ke", "tambahin ke"])
        let addTask = !wantsSchedule && !toTask && has([" tugas", "todo"]) && has(["tambah", "buat", "bikin", "catat"])
        let important = has(["penting", "prioritas", "urgent"])

        if wantsSchedule {
            guard let when = parseTime(t) else {
                return "Jamnya belum kutangkap. Coba sebut lagi, misalnya: jadwal tanggal 25 jam 10 pagi untuk rapat."
            }
            let day = parseDay(t, now: now) ?? now
            let title = parseTitle(t).map { asli($0, in: raw) } ?? "Jadwal"
            let cal = Calendar.current
            var r = Reminder(hour: when.h, minute: when.m, emoji: important ? "⭐️" : "📌", title: title,
                             days: [cal.component(.weekday, from: day)])
            r.date = keyFmt.string(from: day)
            let store = Store.shared
            store.config.reminders.append(r)
            lastReminderID = r.id
            var say = "Siap. Jadwal \(title) aku pasang \(sayFmt.string(from: day)) jam \(String(format: "%02d.%02d", when.h, when.m))"
            if toTask {
                addTodo(title, due: "\(r.date!) \(r.timeText)", important: important)
                say += ", dan sudah aku masukkan ke Tugas" + (important ? " sebagai tugas penting." : ".")
            } else { say += "." }
            return say
        }

        if toTask {
            let store = Store.shared
            guard let id = lastReminderID ?? store.config.reminders.last(where: { $0.date != nil })?.id,
                  let r = store.config.reminders.first(where: { $0.id == id }) else {
                return "Jadwal mana yang mau dipindahkan ke tugas? Sebutkan dulu jadwalnya."
            }
            addTodo(r.title, due: r.date.map { "\($0) \(r.timeText)" } ?? "", important: important)
            return "Oke, \(r.title) sudah masuk ke Tugas" + (important ? " sebagai tugas penting." : ".") + " Alarmnya tetap menyala."
        }

        if addTask {
            var title = t
            for w in ["tolong", "tambahkan", "tambahin", "tambah", "buatkan", "buatin", "buat", "bikinin", "bikin", "catat",
                      "tugas baru", "todo baru", " tugas", "todo", "dong", "ya ", "halo jagaku", "hai jaga", "jagaku", "penting", "karena", "yang"] {
                title = title.replacingOccurrences(of: w, with: " ")
            }
            for w in ["besok", "lusa", "hari ini"] { title = title.replacingOccurrences(of: w, with: " ") }
            while let r = title.range(of: #"(tanggal\s+\d{1,2}(\s+[a-z]+)?|(jam|pukul)\s+\S+(\s+(pagi|siang|sore|malam))?)"#, options: .regularExpression) { title.removeSubrange(r) }
            title = clean(title)
            guard !title.isEmpty else { return "Tugasnya apa? Sebutkan judulnya." }
            let day = parseDay(t, now: now)
            let tm = parseTime(t)
            var due = ""
            if let d = day { due = keyFmt.string(from: d) + (tm.map { String(format: " %02d:%02d", $0.h, $0.m) } ?? "") }
            title = asli(title, in: raw)
            addTodo(title, due: due, important: important)
            return "Sudah aku tambahkan ke Tugas: \(title)" + (important ? ", ditandai penting." : ".")
        }
        return nil
    }

    private static func addTodo(_ title: String, due: String, important: Bool) {
        var td = TodoItem(title: title)
        td.important = important
        td.due = due
        Store.shared.config.todos.insert(td, at: 0)
    }

    // MARK: Pengurai tanggal, jam, judul

    static func parseDay(_ t: String, now: Date) -> Date? {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        if t.contains("lusa") { return cal.date(byAdding: .day, value: 2, to: today) }
        if t.contains("besok") { return cal.date(byAdding: .day, value: 1, to: today) }
        if t.contains("hari ini") || t.contains("nanti ") { return today }
        if let m = t.range(of: #"tanggal\s+(\d{1,2})(\s+([a-z]+))?"#, options: .regularExpression) {
            let parts = t[m].split(separator: " ").map(String.init)
            guard parts.count >= 2, let d = Int(parts[1]), (1...31).contains(d) else { return nil }
            var comp = cal.dateComponents([.year, .month], from: today)
            if parts.count >= 3, let mi = months.firstIndex(where: { parts[2].hasPrefix(String($0.prefix(3))) }) {
                comp.month = mi + 1
                comp.day = d
                if let x = cal.date(from: comp), x < today { comp.year! += 1 }
            } else {
                comp.day = d
                if let x = cal.date(from: comp), x < today { comp.month! += 1 }
            }
            return cal.date(from: comp)
        }
        for (name, wd) in weekdays where t.contains("hari \(name)") || t.contains(" \(name) depan") || t.contains(" \(name) ini") || t.contains("pada \(name)") {
            var x = today
            for _ in 0..<7 { if cal.component(.weekday, from: x) == wd && x > today || cal.component(.weekday, from: x) == wd && t.contains(" \(name) ini") { break }
                             x = cal.date(byAdding: .day, value: 1, to: x)! }
            if t.contains(" \(name) depan") && cal.dateComponents([.day], from: today, to: x).day! < 7 && cal.component(.weekday, from: x) == wd { return x }
            return x
        }
        return nil
    }

    static func parseTime(_ t: String) -> (h: Int, m: Int)? {
        let ns = t as NSString
        guard let re = try? NSRegularExpression(pattern: #"(?:jam|pukul)\s+(setengah\s+)?(\d{1,2})(?:[.:](\d{2})|\s+lewat\s+(\d{1,2})(?:\s+menit)?|\s+kurang\s+(\d{1,2})(?:\s+menit)?)?"#),
              let m = re.firstMatch(in: t, range: NSRange(location: 0, length: ns.length)) else { return nil }
        func g(_ i: Int) -> String? { m.range(at: i).location == NSNotFound ? nil : ns.substring(with: m.range(at: i)) }
        guard var h = Int(g(2) ?? "") else { return nil }
        var mi = Int(g(3) ?? "") ?? Int(g(4) ?? "") ?? 0
        if g(1) != nil { h -= 1; mi = 30 }
        if let k = Int(g(5) ?? "") { h -= 1; mi = 60 - k }
        if h < 0 { h += 24 }
        let after = ns.substring(from: m.range.location + m.range.length)
        let word = after.split(separator: " ").first.map(String.init) ?? ""
        if ["sore", "malam"].contains(word) && h < 12 { h += 12 }
        if word == "siang" && h < 5 { h += 12 }
        if word == "malam" && h == 24 { h = 0 }
        guard (0...23).contains(h), (0...59).contains(mi) else { return nil }
        return (h, mi)
    }

    static func parseTitle(_ t: String) -> String? {
        for key in ["judulnya ", "namanya ", "acaranya ", "untuk acara ", "buat acara ", "untuk ", "buat "] {
            var from = t.startIndex
            while let r = t.range(of: " " + key, range: from..<t.endIndex) {
                var rest = String(t[r.upperBound...])
                for stop in [" terus ", " lalu ", " kemudian ", " dan untuk ", " dan tolong ", " tolong ", " karena ", " soalnya ",
                             " jam ", " pukul ", " tanggal ", " besok", " lusa", " di hari "] {
                    if let s = rest.range(of: stop) { rest = String(rest[..<s.lowerBound]) }
                }
                let c = clean(rest)
                let bad = ["hari itu", "hari ini", "jadwal", "tugas", "saya", "aku", "itu", "tanggal"]
                if !c.isEmpty, !bad.contains(c), !c.hasPrefix("jadwal ") { return c.prefix(1).uppercased() + c.dropFirst() }
                from = r.upperBound
            }
        }
        return nil
    }

    private static func clean(_ s: String) -> String {
        s.components(separatedBy: CharacterSet(charactersIn: ",.!?")).joined()
            .split(separator: " ").filter { !["dong", "ya", "yah", "deh", "nya", "ini"].contains(String($0)) }
            .joined(separator: " ").trimmingCharacters(in: .whitespaces)
    }
}
