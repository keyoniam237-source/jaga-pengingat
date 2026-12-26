import Foundation

// Decoding yang toleran: field yang tidak ada memakai nilai bawaan,
// supaya data dari versi lama / web app tidak membuat aplikasi gagal membaca.
extension KeyedDecodingContainer {
    func v<T: Decodable>(_ key: Key, _ def: T) -> T {
        (try? decodeIfPresent(T.self, forKey: key)) ?? def
    }
}

/// Data yang ikut disinkron per item
protocol Syncable: Codable, Equatable {
    var id: UUID { get set }
    var updatedAt: Int64 { get set }
}
extension Syncable {
    func sameContent(_ o: Self) -> Bool { var a = self; a.updatedAt = o.updatedAt; return a == o }
}

// MARK: - Pengingat / jadwal

struct Reminder: Syncable, Identifiable {
    var id = UUID()
    var enabled = true
    var hour = 8
    var minute = 0
    var emoji = "⏰"
    var title = "Pengingat baru"
    var message = ""
    var note = ""
    /// Calendar weekday: 1 = Minggu ... 7 = Sabtu
    var days: [Int] = [1, 2, 3, 4, 5, 6, 7]
    var sound = "Glass"
    /// diisi bila alarm ini milik program gym
    var gymPlan: String?
    /// yyyy-MM-dd: jadwal sekali saja di tanggal ini (dibuat lewat suara / dasbor)
    var date: String?
    var updatedAt: Int64 = 0

    init() {}
    init(id: UUID = UUID(), hour: Int, minute: Int, emoji: String, title: String,
         message: String = "", note: String = "", days: [Int] = [1, 2, 3, 4, 5, 6, 7]) {
        self.id = id; self.hour = hour; self.minute = minute; self.emoji = emoji
        self.title = title; self.message = message; self.note = note; self.days = days
    }

    enum CodingKeys: String, CodingKey {
        case id, enabled, hour, minute, emoji, title, message, note, days, sound, updatedAt, gymPlan, date
    }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        gymPlan = try? c.decodeIfPresent(String.self, forKey: .gymPlan)
        date = try? c.decodeIfPresent(String.self, forKey: .date)
        id = c.v(.id, UUID()); enabled = c.v(.enabled, true)
        hour = min(23, max(0, c.v(.hour, 8))); minute = min(59, max(0, c.v(.minute, 0)))
        emoji = c.v(.emoji, "⏰"); title = c.v(.title, "Pengingat"); message = c.v(.message, "")
        note = c.v(.note, ""); days = c.v(.days, [1, 2, 3, 4, 5, 6, 7]); sound = c.v(.sound, "Glass")
        updatedAt = c.v(.updatedAt, 0)
    }

    var timeText: String { String(format: "%02d:%02d", hour, minute) }
}

// MARK: - To-do

struct TodoItem: Syncable, Identifiable {
    var id = UUID()
    var title = ""
    var done = false
    /// true = muncul lagi setiap hari (centang di-reset tiap hari)
    var daily = false
    var doneDay = ""
    /// ditandai penting (bintang)
    var important = false
    /// "yyyy-MM-dd" atau "yyyy-MM-dd HH:mm"
    var due = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0

    init(title: String, daily: Bool = false) {
        self.title = title; self.daily = daily; self.createdAt = Store.nowMs()
    }
    enum CodingKeys: String, CodingKey { case id, title, done, daily, doneDay, important, due, createdAt, updatedAt }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = c.v(.id, UUID()); title = c.v(.title, ""); done = c.v(.done, false)
        daily = c.v(.daily, false); doneDay = c.v(.doneDay, ""); createdAt = c.v(.createdAt, 0)
        important = c.v(.important, false); due = c.v(.due, "")
        updatedAt = c.v(.updatedAt, 0)
    }

    func isDone(today: String) -> Bool { daily ? doneDay == today : done }
    mutating func toggle(today: String) {
        if daily { doneDay = (doneDay == today) ? "" : today } else { done.toggle() }
    }
}

// MARK: - Sekolah

/// Jenis pengguna akun: "wali" (guru/wali murid), "pelajar", "pekerja". Kosong = tampilkan semua.
enum UserType {
    static let key = "jagakuUserType"
    static let pendingKey = "jagakuUserTypePending"
    static let options: [(id: String, label: String, icon: String)] = [
        ("wali", "Guru / wali murid", "graduationcap"), ("pelajar", "Pelajar", "backpack"), ("pekerja", "Pekerja", "briefcase")]
    static var current: String { UserDefaults.standard.string(forKey: key) ?? "" }
    static func roles(_ t: String) -> [String]? { ["wali": ["guru", "murid"], "pelajar": ["murid"], "pekerja": ["kerja"]][t] }
    static func allows(_ role: String, type t: String = current) -> Bool {
        guard let r = roles(t) else { return true }
        return r.contains(role.isEmpty ? "murid" : role)
    }
    static func allows(_ h: Homework, in schools: [SchoolProfile]) -> Bool {
        guard let p = schools.first(where: { $0.id.uuidString.lowercased() == h.profileId.lowercased() }) else { return true }
        return allows(p.role)
    }
}

struct Lesson: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    /// Calendar weekday: 1 = Minggu ... 7 = Sabtu
    var day = 2
    var start = "07:00"
    var end = "07:40"
    var subject = ""
    var teacher = ""
    var room = ""
    var books = ""

    init(day: Int, start: String = "07:00", end: String = "07:40", subject: String = "") {
        self.day = day; self.start = start; self.end = end; self.subject = subject
    }
    enum CodingKeys: String, CodingKey { case id, day, start, end, subject, teacher, room, books }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        day = c.v(.day, 2); start = c.v(.start, "07:00"); end = c.v(.end, "07:40")
        subject = c.v(.subject, ""); teacher = c.v(.teacher, ""); room = c.v(.room, ""); books = c.v(.books, "")
        let raw: String = c.v(.id, "")
        id = raw.isEmpty ? "\(day)-\(start)-\(subject)" : raw
    }

    static func minutes(_ s: String) -> Int? {
        let p = s.split(separator: ":")
        guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]), (0...23).contains(h), (0...59).contains(m) else { return nil }
        return h * 60 + m
    }
    var startMinutes: Int? { Lesson.minutes(start) }
}

struct SchoolProfile: Syncable, Identifiable {
    var id = UUID()
    var name = "Profil baru"
    var emoji = "🎒"
    /// murid | guru
    var role = "murid"
    var enabled = true
    var remindMinutes = 5
    var bringReminder = true
    var bringHour = 19
    var lessons: [Lesson] = []
    /// mengikuti jadwal kelas dari kode (jadwal diatur sekolah)
    var classCode = ""
    var className = ""
    /// kode milik sendiri bila jadwal ini dibagikan
    var shareCode = ""
    /// kirim pengingat PR/ujian lewat WhatsApp (Pro)
    var waReminder = false
    var waNumber = ""
    /// notifikasi HP saat pelajaran mulai/selesai (diatur dari versi HP)
    var lessonPush = true
    var updatedAt: Int64 = 0

    init(name: String, role: String = "murid") { self.name = name; self.role = role }
    enum CodingKeys: String, CodingKey {
        case id, name, emoji, role, enabled, remindMinutes, bringReminder, bringHour, lessons, classCode, className, shareCode
        case waReminder, waNumber, lessonPush, updatedAt
    }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = c.v(.id, UUID()); name = c.v(.name, "Profil"); emoji = c.v(.emoji, "🎒"); role = c.v(.role, "murid")
        enabled = c.v(.enabled, true); remindMinutes = c.v(.remindMinutes, 5); bringReminder = c.v(.bringReminder, true)
        bringHour = c.v(.bringHour, 19); lessons = c.v(.lessons, []); classCode = c.v(.classCode, "")
        className = c.v(.className, ""); shareCode = c.v(.shareCode, "")
        waReminder = c.v(.waReminder, false); waNumber = c.v(.waNumber, ""); updatedAt = c.v(.updatedAt, 0)
        lessonPush = c.v(.lessonPush, true)
    }
    var isFollowing: Bool { !classCode.isEmpty }
    var subjects: [String] {
        var seen = Set<String>(); var out: [String] = []
        for l in lessons where !l.subject.isEmpty && !seen.contains(l.subject) { seen.insert(l.subject); out.append(l.subject) }
        return out
    }
}

struct Homework: Syncable, Identifiable {
    var id = UUID()
    var profileId = ""
    var subject = ""
    var title = ""
    /// pr | tugas | latihan | ujian
    var kind = "pr"
    /// yyyy-MM-dd
    var due = ""
    var done = false
    /// nama guru bila tugas dikirim guru ke semua murid
    var fromTeacher = ""
    // Dari versi HP: guru mapel, jam & cara kumpul, asal pelajaran, nilai.
    var teacher = ""
    var dueTime = ""
    var submitVia = ""
    var lessonId = ""
    var fromDate = ""
    var score: Double? = nil
    var scoreNote = ""
    var gradedAt: Int64 = 0
    var gradedBy = ""
    var updatedAt: Int64 = 0

    /// Label jenis untuk tampilan
    var kindLabel: String { ["pr": "PR", "tugas": "Tugas", "latihan": "Latihan", "ujian": "Ujian", "laporan": "Laporan", "rapat": "Rapat", "followup": "Follow-up"][kind] ?? "PR" }

    init(profileId: String, subject: String, title: String, kind: String, due: String) {
        self.profileId = profileId; self.subject = subject; self.title = title; self.kind = kind; self.due = due
    }
    enum CodingKeys: String, CodingKey { case id, profileId, subject, title, kind, due, done, fromTeacher, teacher, dueTime, submitVia, lessonId, fromDate, score, scoreNote, gradedAt, gradedBy, updatedAt }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = c.v(.id, UUID()); profileId = c.v(.profileId, ""); subject = c.v(.subject, ""); title = c.v(.title, "")
        kind = c.v(.kind, "pr"); due = c.v(.due, ""); done = c.v(.done, false)
        fromTeacher = c.v(.fromTeacher, ""); updatedAt = c.v(.updatedAt, 0)
        teacher = c.v(.teacher, ""); dueTime = c.v(.dueTime, ""); submitVia = c.v(.submitVia, "")
        lessonId = c.v(.lessonId, ""); fromDate = c.v(.fromDate, "")
        score = (try? c.decodeIfPresent(Double.self, forKey: .score)) ?? nil
        scoreNote = c.v(.scoreNote, ""); gradedAt = c.v(.gradedAt, 0); gradedBy = c.v(.gradedBy, "")
    }
}

// MARK: - Sholat & puasa

struct CityPreset: Identifiable, Hashable {
    let name: String
    let lat: Double
    let lon: Double
    let tz: Double
    let label: String
    var id: String { name }

    /// Kota terdekat dari koordinat (untuk mode lokasi otomatis)
    static func nearest(lat: Double, lon: Double) -> (city: CityPreset, km: Double) {
        var best = all[0], bestKm = Double.greatestFiniteMagnitude
        for c in all {
            let km = distanceKm(lat, lon, c.lat, c.lon)
            if km < bestKm { best = c; bestKm = km }
        }
        return (best, bestKm)
    }

    static func distanceKm(_ a1: Double, _ o1: Double, _ a2: Double, _ o2: Double) -> Double {
        let r = Double.pi / 180
        let dLat = (a2 - a1) * r, dLon = (o2 - o1) * r
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(a1 * r) * cos(a2 * r) * sin(dLon / 2) * sin(dLon / 2)
        return 6371 * 2 * atan2(sqrt(h), sqrt(1 - h))
    }

    static let all: [CityPreset] = [
        .init(name: "Banda Aceh", lat: 5.5483, lon: 95.3238, tz: 7, label: "WIB"),
        .init(name: "Lhokseumawe", lat: 5.1801, lon: 97.1507, tz: 7, label: "WIB"),
        .init(name: "Medan", lat: 3.5952, lon: 98.6722, tz: 7, label: "WIB"),
        .init(name: "Pematangsiantar", lat: 2.9595, lon: 99.0687, tz: 7, label: "WIB"),
        .init(name: "Padang", lat: -0.9471, lon: 100.4172, tz: 7, label: "WIB"),
        .init(name: "Bukittinggi", lat: -0.3055, lon: 100.3692, tz: 7, label: "WIB"),
        .init(name: "Pekanbaru", lat: 0.5071, lon: 101.4478, tz: 7, label: "WIB"),
        .init(name: "Dumai", lat: 1.6656, lon: 101.4476, tz: 7, label: "WIB"),
        .init(name: "Batam", lat: 1.0456, lon: 104.0305, tz: 7, label: "WIB"),
        .init(name: "Tanjung Pinang", lat: 0.9186, lon: 104.4554, tz: 7, label: "WIB"),
        .init(name: "Jambi", lat: -1.6101, lon: 103.6131, tz: 7, label: "WIB"),
        .init(name: "Palembang", lat: -2.9761, lon: 104.7754, tz: 7, label: "WIB"),
        .init(name: "Bengkulu", lat: -3.8004, lon: 102.2655, tz: 7, label: "WIB"),
        .init(name: "Bandar Lampung", lat: -5.3971, lon: 105.2668, tz: 7, label: "WIB"),
        .init(name: "Pangkal Pinang", lat: -2.1291, lon: 106.1138, tz: 7, label: "WIB"),
        .init(name: "Serang", lat: -6.12, lon: 106.1503, tz: 7, label: "WIB"),
        .init(name: "Tangerang", lat: -6.1781, lon: 106.63, tz: 7, label: "WIB"),
        .init(name: "Jakarta", lat: -6.2088, lon: 106.8456, tz: 7, label: "WIB"),
        .init(name: "Bekasi", lat: -6.2383, lon: 106.9756, tz: 7, label: "WIB"),
        .init(name: "Depok", lat: -6.4025, lon: 106.7942, tz: 7, label: "WIB"),
        .init(name: "Bogor", lat: -6.5971, lon: 106.806, tz: 7, label: "WIB"),
        .init(name: "Sukabumi", lat: -6.9277, lon: 106.93, tz: 7, label: "WIB"),
        .init(name: "Bandung", lat: -6.9175, lon: 107.6191, tz: 7, label: "WIB"),
        .init(name: "Cirebon", lat: -6.732, lon: 108.5523, tz: 7, label: "WIB"),
        .init(name: "Tasikmalaya", lat: -7.3274, lon: 108.2207, tz: 7, label: "WIB"),
        .init(name: "Tegal", lat: -6.8694, lon: 109.1402, tz: 7, label: "WIB"),
        .init(name: "Purwokerto", lat: -7.4245, lon: 109.2302, tz: 7, label: "WIB"),
        .init(name: "Semarang", lat: -6.9667, lon: 110.4167, tz: 7, label: "WIB"),
        .init(name: "Solo", lat: -7.5755, lon: 110.8243, tz: 7, label: "WIB"),
        .init(name: "Yogyakarta", lat: -7.7956, lon: 110.3695, tz: 7, label: "WIB"),
        .init(name: "Magelang", lat: -7.4797, lon: 110.2177, tz: 7, label: "WIB"),
        .init(name: "Kudus", lat: -6.8048, lon: 110.8405, tz: 7, label: "WIB"),
        .init(name: "Madiun", lat: -7.6298, lon: 111.5239, tz: 7, label: "WIB"),
        .init(name: "Kediri", lat: -7.848, lon: 112.0178, tz: 7, label: "WIB"),
        .init(name: "Surabaya", lat: -7.2575, lon: 112.7521, tz: 7, label: "WIB"),
        .init(name: "Malang", lat: -7.9797, lon: 112.6304, tz: 7, label: "WIB"),
        .init(name: "Jember", lat: -8.1845, lon: 113.6681, tz: 7, label: "WIB"),
        .init(name: "Banyuwangi", lat: -8.2192, lon: 114.3691, tz: 7, label: "WIB"),
        .init(name: "Pontianak", lat: -0.0263, lon: 109.3425, tz: 7, label: "WIB"),
        .init(name: "Singkawang", lat: 0.906, lon: 108.9849, tz: 7, label: "WIB"),
        .init(name: "Palangka Raya", lat: -2.2161, lon: 113.9135, tz: 7, label: "WIB"),
        .init(name: "Denpasar (Bali)", lat: -8.6705, lon: 115.2126, tz: 8, label: "WITA"),
        .init(name: "Ubud", lat: -8.5069, lon: 115.2625, tz: 8, label: "WITA"),
        .init(name: "Singaraja", lat: -8.112, lon: 115.0882, tz: 8, label: "WITA"),
        .init(name: "Mataram (Lombok)", lat: -8.5833, lon: 116.1167, tz: 8, label: "WITA"),
        .init(name: "Sumbawa Besar", lat: -8.5, lon: 117.4167, tz: 8, label: "WITA"),
        .init(name: "Bima", lat: -8.4606, lon: 118.727, tz: 8, label: "WITA"),
        .init(name: "Labuan Bajo", lat: -8.4964, lon: 119.8877, tz: 8, label: "WITA"),
        .init(name: "Kupang", lat: -10.1772, lon: 123.607, tz: 8, label: "WITA"),
        .init(name: "Banjarmasin", lat: -3.3186, lon: 114.5944, tz: 8, label: "WITA"),
        .init(name: "Balikpapan", lat: -1.2379, lon: 116.8529, tz: 8, label: "WITA"),
        .init(name: "Samarinda", lat: -0.5022, lon: 117.1536, tz: 8, label: "WITA"),
        .init(name: "Tarakan", lat: 3.3, lon: 117.6333, tz: 8, label: "WITA"),
        .init(name: "Makassar", lat: -5.1477, lon: 119.4327, tz: 8, label: "WITA"),
        .init(name: "Parepare", lat: -4.0135, lon: 119.6255, tz: 8, label: "WITA"),
        .init(name: "Mamuju", lat: -2.6748, lon: 118.8885, tz: 8, label: "WITA"),
        .init(name: "Palu", lat: -0.8917, lon: 119.8707, tz: 8, label: "WITA"),
        .init(name: "Kendari", lat: -3.9985, lon: 122.513, tz: 8, label: "WITA"),
        .init(name: "Gorontalo", lat: 0.5435, lon: 123.0568, tz: 8, label: "WITA"),
        .init(name: "Manado", lat: 1.4748, lon: 124.8421, tz: 8, label: "WITA"),
        .init(name: "Ambon", lat: -3.6954, lon: 128.1814, tz: 9, label: "WIT"),
        .init(name: "Ternate", lat: 0.7893, lon: 127.3842, tz: 9, label: "WIT"),
        .init(name: "Sorong", lat: -0.8762, lon: 131.2558, tz: 9, label: "WIT"),
        .init(name: "Manokwari", lat: -0.8615, lon: 134.062, tz: 9, label: "WIT"),
        .init(name: "Timika", lat: -4.5468, lon: 136.8883, tz: 9, label: "WIT"),
        .init(name: "Jayapura", lat: -2.5337, lon: 140.7181, tz: 9, label: "WIT"),
        .init(name: "Merauke", lat: -8.4932, lon: 140.4018, tz: 9, label: "WIT")
    ]
}

struct PrayerSettings: Codable, Equatable {
    var enabled = true
    var city = "Jakarta"
    var latitude = -6.2088
    var longitude = 106.8456
    var timezone: Double = 7
    var zoneLabel = "WIB"
    var userName = ""
    var minutesBefore = 0
    var sound = "Glass"
    /// Kemenag RI: Subuh 20°, Isya 18°, ihtiyat +2 menit
    var fajrAngle: Double = 20
    var ishaAngle: Double = 18
    var ihtiyat = 2
    // Puasa
    var puasaSunnah = true
    var ramadhanMode = true
    var sahurMinutes = 60
    var eveningHour = 20
    /// Koreksi tanggal Hijriah (-2…+2) agar sama dengan kalender Kemenag
    var hijriOffset = 0
    /// Ikuti lokasi terkini perangkat
    var autoLocation = false
    var locationAt: Int64 = 0

    init() {}
    enum CodingKeys: String, CodingKey {
        case enabled, city, latitude, longitude, timezone, zoneLabel, userName, minutesBefore, sound
        case fajrAngle, ishaAngle, ihtiyat, puasaSunnah, ramadhanMode, sahurMinutes, eveningHour, hijriOffset
        case autoLocation, locationAt
    }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        let x = PrayerSettings()
        enabled = c.v(.enabled, x.enabled); city = c.v(.city, x.city)
        latitude = c.v(.latitude, x.latitude); longitude = c.v(.longitude, x.longitude)
        timezone = c.v(.timezone, x.timezone); zoneLabel = c.v(.zoneLabel, x.zoneLabel)
        userName = c.v(.userName, x.userName); minutesBefore = c.v(.minutesBefore, x.minutesBefore)
        sound = c.v(.sound, x.sound); fajrAngle = c.v(.fajrAngle, x.fajrAngle)
        ishaAngle = c.v(.ishaAngle, x.ishaAngle); ihtiyat = c.v(.ihtiyat, x.ihtiyat)
        puasaSunnah = c.v(.puasaSunnah, x.puasaSunnah); ramadhanMode = c.v(.ramadhanMode, x.ramadhanMode)
        sahurMinutes = c.v(.sahurMinutes, x.sahurMinutes); eveningHour = c.v(.eveningHour, x.eveningHour)
        hijriOffset = c.v(.hijriOffset, x.hijriOffset)
        autoLocation = c.v(.autoLocation, false); locationAt = c.v(.locationAt, 0)
    }
}

// MARK: - Notifikasi & umum (khusus perangkat ini, tidak disinkron)

struct NotificationSettings: Codable, Equatable {
    var enabled = true
    var displaySeconds: Double = 8
    var playSound = false
    var excluded = ""

    init() {}
    enum CodingKeys: String, CodingKey { case enabled, displaySeconds, playSound, excluded }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        enabled = c.v(.enabled, true); displaySeconds = c.v(.displaySeconds, 8)
        playSound = c.v(.playSound, false); excluded = c.v(.excluded, "")
    }
}

struct GeneralSettings: Codable, Equatable {
    var showInDock = true
    var openWindowOnLaunch = true
    var screenBanner = false
    var bannerWidth: Double = 860
    var alarmSeconds: Double = 60
    var focusMinutes = 25
    var breakMinutes = 5
    var tasbihFree = false
    /// widget di desktop (seperti widget Kalender/Cuaca)
    var widgetPrayer = true
    var widgetToday = true
    /// auto | jaga | hijau | ungu | bata | kaca
    var widgetTheme = "auto"
    var widgetPrayerScale: Double = 1.0
    var widgetTodayScale: Double = 1.0
    var widgetAnimate = true

    init() {}
    enum CodingKeys: String, CodingKey {
        case showInDock, openWindowOnLaunch, screenBanner, bannerWidth, alarmSeconds, focusMinutes, breakMinutes, tasbihFree
        case widgetPrayer, widgetToday, widgetTheme, widgetPrayerScale, widgetTodayScale, widgetAnimate
    }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        let x = GeneralSettings()
        showInDock = c.v(.showInDock, x.showInDock); openWindowOnLaunch = c.v(.openWindowOnLaunch, x.openWindowOnLaunch)
        screenBanner = c.v(.screenBanner, x.screenBanner); bannerWidth = c.v(.bannerWidth, x.bannerWidth)
        alarmSeconds = c.v(.alarmSeconds, x.alarmSeconds); focusMinutes = c.v(.focusMinutes, x.focusMinutes)
        breakMinutes = c.v(.breakMinutes, x.breakMinutes); tasbihFree = c.v(.tasbihFree, x.tasbihFree)
        widgetPrayer = c.v(.widgetPrayer, x.widgetPrayer); widgetToday = c.v(.widgetToday, x.widgetToday)
        widgetTheme = c.v(.widgetTheme, x.widgetTheme); widgetAnimate = c.v(.widgetAnimate, x.widgetAnimate)
        widgetPrayerScale = c.v(.widgetPrayerScale, x.widgetPrayerScale); widgetTodayScale = c.v(.widgetTodayScale, x.widgetTodayScale)
    }
}

// MARK: - Konfigurasi utuh

struct AppConfig: Codable {
    var reminders: [Reminder] = AppConfig.sampleReminders
    var todos: [TodoItem] = []
    var schools: [SchoolProfile] = []
    var homework: [Homework] = []
    var prayer = PrayerSettings()
    var prayerUpdatedAt: Int64 = 0
    var gymPlans: [GymPlan] = []
    var gymLogs: [GymLog] = []
    var body = BodyProfile()
    var bodyUpdatedAt: Int64 = 0
    /// Belanja & pengeluaran dari Jagaku Web. nil = belum pernah terambil dari server.
    var budget: Anggaran?
    var budgetUpdatedAt: Int64 = 0
    var notifications = NotificationSettings()
    var general = GeneralSettings()

    init() {}
    enum CodingKeys: String, CodingKey {
        case reminders, todos, schools, homework, prayer, prayerUpdatedAt, notifications, general
        case gymPlans, gymLogs, body, bodyUpdatedAt, budget, budgetUpdatedAt
        case bannerWidth, alarmSeconds   // dari versi 1
    }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        reminders = c.v(.reminders, [])
        todos = c.v(.todos, [])
        schools = c.v(.schools, [])
        homework = c.v(.homework, [])
        prayer = c.v(.prayer, PrayerSettings())
        prayerUpdatedAt = c.v(.prayerUpdatedAt, 0)
        gymPlans = c.v(.gymPlans, []); gymLogs = c.v(.gymLogs, [])
        body = c.v(.body, BodyProfile()); bodyUpdatedAt = c.v(.bodyUpdatedAt, 0)
        budget = try? c.decodeIfPresent(Anggaran.self, forKey: .budget); budgetUpdatedAt = c.v(.budgetUpdatedAt, 0)
        notifications = c.v(.notifications, NotificationSettings())
        var g = c.v(.general, GeneralSettings())
        if (try? c.decodeIfPresent(GeneralSettings.self, forKey: .general)) == nil {
            g.bannerWidth = c.v(.bannerWidth, g.bannerWidth)
            g.alarmSeconds = c.v(.alarmSeconds, g.alarmSeconds)
        }
        general = g
    }
    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(reminders, forKey: .reminders)
        try c.encode(todos, forKey: .todos)
        try c.encode(schools, forKey: .schools)
        try c.encode(homework, forKey: .homework)
        try c.encode(prayer, forKey: .prayer)
        try c.encode(prayerUpdatedAt, forKey: .prayerUpdatedAt)
        try c.encodeIfPresent(budget, forKey: .budget); try c.encode(budgetUpdatedAt, forKey: .budgetUpdatedAt)
        try c.encode(gymPlans, forKey: .gymPlans); try c.encode(gymLogs, forKey: .gymLogs)
        try c.encode(body, forKey: .body); try c.encode(bodyUpdatedAt, forKey: .bodyUpdatedAt)
        try c.encode(notifications, forKey: .notifications)
        try c.encode(general, forKey: .general)
    }

    // ID tetap, supaya contoh bawaan tidak dobel saat sinkron antar perangkat
    static let sampleReminders: [Reminder] = [
        Reminder(id: UUID(uuidString: "0A6A0000-0000-4000-8000-000000000001")!, hour: 8, minute: 30,
                 emoji: "💼", title: "Mulai kerja", message: "Cek pesanan & jadwal tim hari ini", days: [2, 3, 4, 5, 6]),
        Reminder(id: UUID(uuidString: "0A6A0000-0000-4000-8000-000000000002")!, hour: 21, minute: 0,
                 emoji: "📝", title: "Rekap harian", message: "Catat yang sudah selesai hari ini", note: "Siapkan to-do besok"),
    ]
}
