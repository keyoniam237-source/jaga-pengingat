import Foundation

struct AgendaItem: Identifiable {
    enum Kind { case reminder, prayer, puasa }
    let id: String
    let date: Date
    let kind: Kind
    let emoji: String
    let title: String
    let detail: String
    let note: String
    let sound: String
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

    private static let dayKey: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyyMMdd"; return f
    }()

    init(store: Store) { self.store = store }

    func start() {
        lastCheck = Date()
        let t = Timer(timeInterval: 5, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        let now = Date()
        for item in agenda(for: now)
        where item.date > lastCheck && item.date <= now && now.timeIntervalSince(item.date) < 180 {
            onFire?(item)
        }
        lastCheck = now
    }

    // MARK: Agenda satu hari

    func agenda(for day: Date) -> [AgendaItem] {
        let cfg = store.config
        let cal = Calendar.current
        let weekday = cal.component(.weekday, from: day)
        let key = Self.dayKey.string(from: day)
        var items: [AgendaItem] = []

        for r in cfg.reminders where r.enabled && r.days.contains(weekday) {
            if let d = cal.date(bySettingHour: r.hour, minute: r.minute, second: 0, of: day) {
                items.append(r.agendaItem(on: d, key: key))
            }
        }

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
                                        detail: "Maghrib \(fmt.string(from: t)) \(p.zoneLabel) · \(p.city) · Selamat berbuka 🤲",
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
            let h = Hijri.components(for: tomorrow, offset: p.hijriOffset)
            if h.month != 9 && !Hijri.isForbiddenFast(h) {
                let wd = cal.component(.weekday, from: tomorrow)
                var reasons: [String] = []
                if wd == 2 { reasons.append("Senin") }
                if wd == 5 { reasons.append("Kamis") }
                if (13...15).contains(h.day) { reasons.append("Ayyamul Bidh") }
                if h.month == 12 && h.day == 9 { reasons.append("Arafah") }
                if h.month == 1 && h.day == 9 { reasons.append("Tasu'a") }
                if h.month == 1 && h.day == 10 { reasons.append("Asyura") }
                if !reasons.isEmpty {
                    items.append(AgendaItem(id: "f-\(key)", date: eve, kind: .puasa, emoji: "🌙",
                                            title: "Besok puasa \(reasons.joined(separator: " & "))",
                                            detail: "Jangan lupa niat, dan atur alarm sahur ya", note: "", sound: "Purr"))
                }
            }
        }
        return items.sorted { $0.date < $1.date }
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
        let ajakan = who.isEmpty ? "Yuk sholat \(label) dulu 🤲" : "Yuk sholat \(label) dulu, \(who) 🤲"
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
