import Foundation

/// Angka yang bisa datang sebagai number, string ("70,5") atau kosong dari web.
func flexNum<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ k: K) -> Double {
    if let d = try? c.decodeIfPresent(Double.self, forKey: k) { return d }
    if let s = try? c.decodeIfPresent(String.self, forKey: k) { return Double(s.replacingOccurrences(of: ",", with: ".")) ?? 0 }
    return 0
}

struct GymExercise: Codable, Equatable, Identifiable {
    var id = UUID().uuidString.lowercased()
    var name = ""
    var sets = 3
    var reps = 10
    var weight: Double = 0
    init(name: String = "", sets: Int = 3, reps: Int = 10, weight: Double = 0) { self.name = name; self.sets = sets; self.reps = reps; self.weight = weight }
    enum CodingKeys: String, CodingKey { case id, name, sets, reps, weight }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = c.v(.id, UUID().uuidString.lowercased()); name = c.v(.name, "")
        sets = max(1, Int(flexNum(c, .sets))); reps = max(1, Int(flexNum(c, .reps))); weight = flexNum(c, .weight)
        if sets == 1 && flexNum(c, .sets) == 0 { sets = 3 }
        if reps == 1 && flexNum(c, .reps) == 0 { reps = 10 }
    }
    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(name, forKey: .name); try c.encode(sets, forKey: .sets); try c.encode(reps, forKey: .reps)
        if weight > 0 { try c.encode(weight, forKey: .weight) } else { try c.encode("", forKey: .weight) }
    }
}

struct GymPlan: Syncable, Identifiable {
    var id = UUID()
    var name = ""
    /// jenis: Full body, Push, Lari / kardio, Rest / pemulihan, dst. (kosong = bebas)
    var type = ""
    var days: [Int] = [2, 4, 6]
    var hour = 17
    var minute = 0
    var remind = true
    var remId: String?
    var exercises: [GymExercise] = []
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    init() { createdAt = Store.nowMs() }
    enum CodingKeys: String, CodingKey { case id, name, type, days, hour, minute, remind, remId, exercises, createdAt, updatedAt }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = c.v(.id, UUID()); name = c.v(.name, "Latihan"); type = c.v(.type, ""); days = c.v(.days, [2, 4, 6])
        hour = min(23, max(0, c.v(.hour, 17))); minute = min(59, max(0, c.v(.minute, 0)))
        remind = c.v(.remind, true); remId = try? c.decodeIfPresent(String.self, forKey: .remId)
        exercises = c.v(.exercises, []); createdAt = c.v(.createdAt, 0); updatedAt = c.v(.updatedAt, 0)
    }
    var timeText: String { String(format: "%02d:%02d", hour, minute) }
}

struct GymSet: Codable, Equatable {
    var r = 0
    var w: Double = 0
    init(r: Int, w: Double) { self.r = r; self.w = w }
    enum CodingKeys: String, CodingKey { case r, w }
    init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self); r = Int(flexNum(c, .r)); w = flexNum(c, .w) }
}
struct GymLogExercise: Codable, Equatable {
    var name = ""
    var sets: [GymSet] = []
    var note: String?
    init(name: String, sets: [GymSet]) { self.name = name; self.sets = sets }
    enum CodingKeys: String, CodingKey { case name, sets, note }
    init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self); name = c.v(.name, ""); sets = c.v(.sets, []); note = try? c.decodeIfPresent(String.self, forKey: .note) }
}

/// Catatan latihan (type "workout") atau ukuran badan (type "body").
struct GymLog: Syncable, Identifiable {
    var id = UUID()
    var type = "workout"
    var date = Store.todayKey
    var at: Int64 = Store.nowMs()
    var planId: String?
    var planName: String?
    var ex: [GymLogExercise] = []
    var weight: Double = 0
    var waist: Double = 0
    var neck: Double = 0
    var hip: Double = 0
    /// durasi latihan (menit) & rasa latihan, diisi dari HP
    var dur: Int = 0
    var feel: String?
    var updatedAt: Int64 = 0
    init() {}
    enum CodingKeys: String, CodingKey { case id, type, date, at, planId, planName, ex, weight, waist, neck, hip, dur, feel, updatedAt }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = c.v(.id, UUID()); type = c.v(.type, "workout"); date = c.v(.date, Store.todayKey); at = Int64(flexNum(c, .at))
        planId = try? c.decodeIfPresent(String.self, forKey: .planId); planName = try? c.decodeIfPresent(String.self, forKey: .planName)
        ex = c.v(.ex, []); weight = flexNum(c, .weight); waist = flexNum(c, .waist); neck = flexNum(c, .neck); hip = flexNum(c, .hip)
        dur = Int(flexNum(c, .dur)); feel = try? c.decodeIfPresent(String.self, forKey: .feel)
        updatedAt = c.v(.updatedAt, 0)
    }
    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(id.uuidString.lowercased(), forKey: .id); try c.encode(type, forKey: .type); try c.encode(date, forKey: .date); try c.encode(at, forKey: .at)
        try c.encode(updatedAt, forKey: .updatedAt)
        if type == "workout" {
            try c.encodeIfPresent(planId, forKey: .planId); try c.encodeIfPresent(planName, forKey: .planName); try c.encode(ex, forKey: .ex)
            if dur > 0 { try c.encode(dur, forKey: .dur) }
            try c.encodeIfPresent(feel, forKey: .feel)
        } else {
            for (k, v) in [(CodingKeys.weight, weight), (.waist, waist), (.neck, neck), (.hip, hip)] {
                if v > 0 { try c.encode(v, forKey: k) } else { try c.encode("", forKey: k) }
            }
        }
    }
    var volume: Double { ex.reduce(0) { $0 + $1.sets.reduce(0) { $0 + Double($1.r) * $1.w } } }
}

/// Data badan (setting "body"), sama dengan versi HP.
struct BodyProfile: Codable, Equatable {
    var sex = "l"
    var birthYear = 0
    var height: Double = 0
    var activity: Double = 1.375
    var goal = "jaga"
    init() {}
    enum CodingKeys: String, CodingKey { case sex, birthYear, height, activity, goal }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        sex = c.v(.sex, "l"); birthYear = Int(flexNum(c, .birthYear)); height = flexNum(c, .height)
        let a = flexNum(c, .activity); activity = a > 0 ? a : 1.375; goal = c.v(.goal, "jaga")
    }
    var isSet: Bool { height > 0 && birthYear > 0 }
    var age: Int { birthYear > 0 ? Calendar.current.component(.year, from: Date()) - birthYear : 0 }
}

/// Hitungan badan (rumus sama dengan versi HP).
struct BodyCalc {
    var w = 0.0, h = 0.0, age = 0, male = true, waist = 0.0, neck = 0.0, hip = 0.0
    var bmi: Double?, bmiCat: String?, ideal: (Double, Double)?
    var fat: Double?, fatCat: String?, fatKg: Double?, lean: Double?
    var bmr: Double?, tdee: Double?, target: Double?, protein: Double?, water: Double?, dW: Double?
    var goal = "jaga"

    static func navyFat(male: Bool, h: Double, waist: Double, neck: Double, hip: Double) -> Double? {
        guard h > 0, waist > 0, neck > 0 else { return nil }
        var f = 0.0
        if male, waist > neck { f = 495 / (1.0324 - 0.19077 * log10(waist - neck) + 0.15456 * log10(h)) - 450 }
        if !male, hip > 0, waist + hip > neck { f = 495 / (1.29579 - 0.35004 * log10(waist + hip - neck) + 0.22100 * log10(h)) - 450 }
        return f > 2 && f < 70 ? f : nil
    }

    init(profile b: BodyProfile?, logs: [GymLog]) {
        let body = logs.filter { $0.type == "body" }.sorted { ($0.date, $0.at) < ($1.date, $1.at) }
        func last(_ k: KeyPath<GymLog, Double>) -> Double { body.last(where: { $0[keyPath: k] > 0 })?[keyPath: k] ?? 0 }
        w = last(\.weight); waist = last(\.waist); neck = last(\.neck); hip = last(\.hip)
        h = b?.height ?? 0; age = b?.age ?? 0; male = (b?.sex ?? "l") != "p"; goal = b?.goal ?? "jaga"
        if w > 0, h > 0 {
            let m = h / 100, x = w / (m * m); bmi = x
            bmiCat = x < 18.5 ? "Kurus" : x < 25 ? "Normal" : x < 27 ? "Gemuk" : "Obesitas"
            ideal = (18.5 * m * m, 24.9 * m * m)
        }
        if let f = BodyCalc.navyFat(male: male, h: h, waist: waist, neck: neck, hip: hip) {
            fat = f
            let c: [Double] = male ? [6, 14, 18, 25] : [14, 21, 25, 32]
            fatCat = f < c[0] ? "Sangat rendah" : f < c[1] ? "Atletis" : f < c[2] ? "Bugar" : f < c[3] ? "Rata-rata" : "Tinggi"
            if w > 0 { fatKg = w * f / 100; lean = w - w * f / 100 }
        }
        if w > 0, h > 0, age > 0 {
            let base = lean.map { 370 + 21.6 * $0 } ?? (10 * w + 6.25 * h - 5 * Double(age) + (male ? 5 : -161))
            bmr = base
            let t = base * (b?.activity ?? 1.375); tdee = t
            target = goal == "turun" ? max(base, t * 0.85) : goal == "naik" ? t * 1.1 : t
        }
        if w > 0 { protein = w * (goal == "jaga" ? 1.4 : 1.8); water = w * 35 / 1000 }
        let ws = body.filter { $0.weight > 0 }
        if ws.count > 1 { dW = ws.last!.weight - ws.first!.weight }
    }
}

/// Perkiraan 1RM (Epley)
func e1rm(_ w: Double, _ r: Int) -> Double { r > 0 && w > 0 ? (r == 1 ? w : w * (1 + Double(r) / 30)) : 0 }
