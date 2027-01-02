import AppKit

struct AgendaItem: Identifiable {
    enum Kind { case reminder, prayer, puasa, school }
    let id: String
    let date: Date
    let kind: Kind
    let emoji: String
    let title: String
    let detail: String
    let note: String
    let sound: String

    /// Maskot Mr Jaga untuk pengingat PR / ujian
    var mascot: String? {
        if id.hasPrefix("hw-pr") { return "pr" }
        if id.hasPrefix("hw-uj") { return "ujian" }
        return nil
    }

    /// Ikon garis (SF Symbol) untuk tampilan outline
    var symbol: String {
        switch kind {
        case .reminder: return AlarmStyle.icon(emoji)
        case .prayer: return id.hasPrefix("p-buka") ? "sunset" : "moon.stars"
        case .puasa: return id.hasPrefix("p-sahur") ? "cup.and.saucer" : "moon"
        case .school:
            if id.hasPrefix("sb-") { return "backpack" }
            if id.hasPrefix("hw-uj") { return "testtube.2" }
            if id.hasPrefix("hw-pr") { return "doc.text" }
            return emoji == "guru" ? "graduationcap" : "book"
        }
    }
}

extension Reminder {
    func agendaItem(on date: Date, key: String = "tes") -> AgendaItem {
        AgendaItem(id: "r-\(id)-\(key)", date: date, kind: .reminder, emoji: emoji,
                   title: title, detail: message, note: note, sound: sound)
    }
}

/// Mengecek jadwal setiap 5 detik dan memicu alarm saat waktunya.
final class Scheduler {
    private let store: Store
    private var timer: Timer?
    private var lastCheck = Date()
    var onFire: ((AgendaItem) -> Void)?
    /// Peringatan suara sebelum waktunya (5 menit sebelum sholat, persiapan gym)
    var onSuara: ((SuaraPengingat.Tambahan) -> Void)?

    private static let dayKey: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyyMMdd"; return f
    }()

    init(store: Store) { self.store = store }

    func start() {
        lastCheck = Date()
        let t = Timer(timeInterval: 5, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        // Begitu Mac bangun dari tidur, langsung cek azan yang baru lewat.
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self?.tick() }
        }
        Azan.jaga(store.config.prayer.enabled)
    }

    /// Waktu sholat masih dibunyikan kalau baru lewat 10 menit (mis. Mac baru bangun); lainnya 3 menit.
    private static func batas(_ i: AgendaItem) -> TimeInterval { i.kind == .prayer ? 600 : 180 }

    private func tick() {
        Azan.jaga(store.config.prayer.enabled)
        let now = Date()
        for item in agenda(for: now)
        where item.date > lastCheck && item.date <= now && now.timeIntervalSince(item.date) < Self.batas(item) {
            onFire?(item)
        }
        if SuaraPengingat.nyala {
            for x in tambahan(for: now) where x.date > lastCheck && x.date <= now && now.timeIntervalSince(x.date) < 90 { onSuara?(x) }
        }
        lastCheck = now
    }

    func tambahan(for day: Date) -> [SuaraPengingat.Tambahan] {
        let p = store.config.prayer, a = agenda(for: day)
        return SuaraPengingat.tambahan(a, sholat: p.enabled ? PrayerCalculator(settings: p).times(for: day) : [], sudahAda: p.minutesBefore > 0)
            + [SuaraPengingat.liburLatihan(a, store.config, day)].compactMap { $0 }
    }

    func suara(_ i: AgendaItem) -> [String] {
        let p = store.config.prayer
        return SuaraPengingat.untuk(i, hari: agenda(for: i.date), subuh: p.enabled ? PrayerCalculator(settings: p).times(for: i.date).first { $0.0 == .subuh }?.1 : nil)
    }

    // MARK: Agenda satu hari

    func agenda(for day: Date) -> [AgendaItem] {
        let cfg = store.config
        let cal = Calendar.current
        let weekday = cal.component(.weekday, from: day)
        let key = Self.dayKey.string(from: day)
        var items: [AgendaItem] = []

        let tanggal = Store.dayFormatter.string(from: day)   // r.date memakai format yyyy-MM-dd
        for r in cfg.reminders where r.enabled && (r.date.map { $0 == tanggal } ?? r.days.contains(weekday)) {
            if let d = cal.date(bySettingHour: r.hour, minute: r.minute, second: 0, of: day) {
                items.append(r.agendaItem(on: d, key: key))
            }
        }

        items += schoolItems(for: day, cfg: cfg, key: key)

        let p = cfg.prayer
        guard p.enabled else { return items.sorted { $0.date < $1.date } }

        let calc = PrayerCalculator(settings: p)
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        fmt.timeZone = calc.timeZone
        let times = calc.times(for: day)
        let hToday = Hijri.components(for: day, offset: p.hijriOffset)
        let ramadhan = p.ramadhanMode && hToday.month == 9

        for (name, t) in times where name != .terbit {
            if ramadhan && name == .maghrib {
                items.append(AgendaItem(id: "p-buka-\(key)", date: t, kind: .prayer, emoji: "🌅",
                                        title: "Waktunya berbuka puasa",
                                        detail: "Maghrib \(fmt.string(from: t)) \(p.zoneLabel) · \(p.city) · Selamat berbuka",
                                        note: "", sound: p.sound))
                continue
            }
            items.append(Self.prayerItem(name: name, time: t, settings: p, formatter: fmt, key: key))
        }

        // Mode Ramadhan: sahur & imsak
        if ramadhan, let subuh = times.first(where: { $0.0 == .subuh })?.1 {
            let s = fmt.string(from: subuh)
            items.append(AgendaItem(id: "p-sahur-\(key)", date: subuh.addingTimeInterval(-Double(p.sahurMinutes) * 60),
                                    kind: .puasa, emoji: "🍽️", title: "Waktunya sahur",
                                    detail: "Subuh pukul \(s) \(p.zoneLabel) · semoga puasanya lancar", note: "", sound: "Hero"))
            items.append(AgendaItem(id: "p-imsak-\(key)", date: subuh.addingTimeInterval(-600),
                                    kind: .puasa, emoji: "🌙", title: "Imsak",
                                    detail: "10 menit lagi Subuh (\(s) \(p.zoneLabel))", note: "", sound: "Purr"))
        }

        // Pengingat puasa sunnah (malam sebelumnya)
        if p.puasaSunnah,
           let eve = cal.date(bySettingHour: min(23, max(0, p.eveningHour)), minute: 0, second: 0, of: day),
           let tomorrow = cal.date(byAdding: .day, value: 1, to: day) {
            let reasons = Self.puasaSunnah(tomorrow, offset: p.hijriOffset)
            if !reasons.isEmpty {
                items.append(AgendaItem(id: "f-\(key)", date: eve, kind: .puasa, emoji: "🌙",
                                        title: "Besok puasa \(reasons.joined(separator: " & "))",
                                        detail: "Jangan lupa niat, dan atur alarm sahur ya", note: "", sound: "Purr"))
            }
        }
        return items.sorted { $0.date < $1.date }
    }

    /// Alasan puasa sunnah di tanggal itu; kosong kalau tidak ada, sedang Ramadhan, atau haram berpuasa
    static func puasaSunnah(_ d: Date, offset: Int) -> [String] {
        let h = Hijri.components(for: d, offset: offset), wd = Calendar.current.component(.weekday, from: d)
        guard h.month != 9, !Hijri.isForbiddenFast(h) else { return [] }
        return [(wd == 2, "Senin"), (wd == 5, "Kamis"), ((13...15).contains(h.day), "Ayyamul Bidh"), (h.month == 12 && h.day == 9, "Arafah"),
                (h.month == 1 && h.day == 9, "Tasu'a"), (h.month == 1 && h.day == 10, "Asyura")].filter { $0.0 }.map { $0.1 }
    }

    // MARK: Sekolah

    private func schoolItems(for day: Date, cfg: AppConfig, key: String) -> [AgendaItem] {
        let cal = Calendar.current
        let weekday = cal.component(.weekday, from: day)
        let start = cal.startOfDay(for: day)
        var out: [AgendaItem] = []
        guard let tomorrow = cal.date(byAdding: .day, value: 1, to: day) else { return out }
        let tWeekday = cal.component(.weekday, from: tomorrow)
        let tKey = Store.dayFormatter.string(from: tomorrow)

        for prof in cfg.schools where prof.enabled && UserType.allows(prof.role) {
            let guru = prof.role == "guru"
            for l in prof.lessons where l.day == weekday {
                guard let m = l.startMinutes, !l.subject.isEmpty else { continue }
                let begin = start.addingTimeInterval(Double(m) * 60)
                var parts: [String] = [prof.name]
                if !l.room.isEmpty { parts.append("Ruang \(l.room)") }
                if !l.teacher.isEmpty { parts.append(l.teacher) }
                if !l.books.isEmpty { parts.append("Bawa: \(l.books)") }
                let title = guru ? "Mengajar \(l.subject) · \(l.start)" : "\(l.subject) mulai \(l.start)"
                out.append(AgendaItem(id: "s-\(prof.id)-\(l.id)-\(key)",
                                      date: begin.addingTimeInterval(-Double(max(0, prof.remindMinutes)) * 60),
                                      kind: .school, emoji: guru ? "guru" : "murid", title: title,
                                      detail: parts.joined(separator: " · "), note: "", sound: "Ping"))
            }
            // malam sebelumnya: bawaan + PR/ujian besok
            guard prof.bringReminder else { continue }
            let tomorrowLessons = prof.lessons.filter { $0.day == tWeekday && !$0.subject.isEmpty }
                .sorted { ($0.startMinutes ?? 0) < ($1.startMinutes ?? 0) }
            guard !tomorrowLessons.isEmpty else { continue }
            var subjects: [String] = []
            for l in tomorrowLessons where !subjects.contains(l.subject) { subjects.append(l.subject) }
            var books: [String] = []
            for l in tomorrowLessons {
                for b in l.books.split(separator: ",") {
                    let t = b.trimmingCharacters(in: .whitespaces)
                    if !t.isEmpty && !books.contains(t) { books.append(t) }
                }
            }
            var detail: [String] = []
            if !subjects.isEmpty { detail.append("Pelajaran: " + subjects.joined(separator: ", ")) }
            if !books.isEmpty { detail.append("Bawa: " + books.joined(separator: ", ")) }
            let eve = start.addingTimeInterval(Double(min(23, max(0, prof.bringHour))) * 3600)
            out.append(AgendaItem(id: "sb-\(prof.id)-\(key)", date: eve, kind: .school, emoji: "",
                                  title: "\(prof.name): siapkan untuk besok", detail: detail.joined(separator: " · "),
                                  note: "", sound: "Glass"))
        }
        out += homeworkItems(for: day, cfg: cfg, key: key)
        return out
    }

    /// Pengingat PR & ujian: H-3 & H-1 ujian, pagi hari ujian, PR sehari sebelum & pagi harinya
    private func homeworkItems(for day: Date, cfg: AppConfig, key: String) -> [AgendaItem] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: day)
        func dayKey(_ add: Int) -> String {
            Store.dayFormatter.string(from: cal.date(byAdding: .day, value: add, to: day) ?? day)
        }
        let today = dayKey(0), tomorrow = dayKey(1), in3 = dayKey(3)
        let profiles = Dictionary(cfg.schools.map { ($0.id.uuidString.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })
        var out: [AgendaItem] = []
        func at(_ h: Int, _ m: Int = 0) -> Date { start.addingTimeInterval(Double(h * 3600 + m * 60)) }

        for h in cfg.homework where !h.done {
            guard let prof = profiles[h.profileId.lowercased()], prof.enabled, UserType.allows(prof.role) else { continue }
            let eve = min(23, max(1, prof.bringHour))
            let what = h.title.isEmpty ? "" : " · \(h.title)"
            let subj = h.subject.isEmpty ? (h.kind == "ujian" ? "ujian" : h.kindLabel) : h.subject
            let lbl = h.kindLabel, jam = h.dueTime.isEmpty ? "" : " pukul \(h.dueTime)"
            if h.kind == "ujian" {
                if h.due == in3 {
                    out.append(AgendaItem(id: "hw-uj3-\(h.id)-\(key)", date: at(eve), kind: .school, emoji: "",
                                          title: "3 hari lagi ujian \(subj)",
                                          detail: "\(prof.name)\(what) · mulai cicil belajar 20 menit hari ini", note: "", sound: "Glass"))
                }
                if h.due == tomorrow {
                    out.append(AgendaItem(id: "hw-uj1-\(h.id)-\(key)", date: at(eve), kind: .school, emoji: "",
                                          title: "Besok ujian \(subj)",
                                          detail: "\(prof.name)\(what) · belajar 30 menit malam ini, lalu tidur cukup", note: "", sound: "Glass"))
                }
                if h.due == today {
                    out.append(AgendaItem(id: "hw-uj0-\(h.id)-\(key)", date: at(6), kind: .school, emoji: "",
                                          title: "Hari ini ujian \(subj)",
                                          detail: "\(prof.name)\(what) · sarapan dulu & bawa alat tulis. Semangat!", note: "", sound: "Glass"))
                }
            } else {
                if h.due == tomorrow {
                    out.append(AgendaItem(id: "hw-pr1-\(h.id)-\(key)", date: at(max(0, eve - 1)), kind: .school, emoji: "",
                                          title: "\(lbl) \(subj) dikumpulkan besok\(jam)",
                                          detail: "\(prof.name)\(what) · yuk kerjakan sekarang", note: "", sound: "Glass"))
                }
                if h.due == today {
                    out.append(AgendaItem(id: "hw-pr0-\(h.id)-\(key)", date: at(6, 15), kind: .school, emoji: "",
                                          title: "\(lbl) \(subj) dikumpulkan hari ini\(jam)",
                                          detail: "\(prof.name)\(what) · jangan lupa dimasukkan ke tas", note: "", sound: "Glass"))
                }
            }
        }
        return out
    }

    static func prayerItem(name: PrayerName, time t: Date, settings p: PrayerSettings,
                           formatter fmt: DateFormatter, key: String) -> AgendaItem {
        let fire = t.addingTimeInterval(-Double(p.minutesBefore) * 60)
        let isJumat = name == .dzuhur && Calendar.current.component(.weekday, from: t) == 6
        let label = isJumat ? "Jumat" : name.rawValue
        let title = p.minutesBefore > 0
            ? "\(p.minutesBefore) menit lagi Sholat \(label)"
            : "Waktunya Sholat \(label)"
        let who = p.userName.trimmingCharacters(in: .whitespaces)
        let ajakan = who.isEmpty ? "Yuk sholat \(label) dulu" : "Yuk sholat \(label) dulu, \(who)"
        let detail = "\(fmt.string(from: t)) \(p.zoneLabel) · \(p.city) · \(ajakan)"
        return AgendaItem(id: "p-\(name.rawValue)-\(key)", date: fire, kind: .prayer, emoji: "🕌",
                          title: title, detail: detail, note: "", sound: p.sound)
    }

    func nextItem(after now: Date = Date()) -> AgendaItem? {
        if let n = agenda(for: now).first(where: { $0.date > now }) { return n }
        guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now) else { return nil }
        return agenda(for: tomorrow).first
    }

    /// Waktu sholat berikutnya (untuk hitung mundur)
    func nextPrayer(after now: Date = Date()) -> (name: String, date: Date)? {
        let p = store.config.prayer
        guard p.enabled else { return nil }
        let calc = PrayerCalculator(settings: p)
        for offset in 0...1 {
            guard let d = Calendar.current.date(byAdding: .day, value: offset, to: now) else { continue }
            if let n = calc.times(for: d).first(where: { $0.0 != .terbit && $0.1 > now }) {
                let isJumat = n.0 == .dzuhur && Calendar.current.component(.weekday, from: n.1) == 6
                return (isJumat ? "Jumat" : n.0.rawValue, n.1)
            }
        }
        return nil
    }

    static func countdown(to date: Date, from now: Date = Date()) -> String {
        let s = max(0, Int(date.timeIntervalSince(now)))
        let h = s / 3600, m = (s % 3600) / 60
        if h > 0 { return "\(h)j \(m)m" }
        if m > 0 { return "\(m)m" }
        return "\(s)d"
    }
}
