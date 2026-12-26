import Foundation

/// Contoh gerakan gym: mencocokkan nama gerakan di program dengan ilustrasi dan petunjuknya.
struct Gerakan: Equatable, Identifiable {
    var slug: String, nama: String, otot: String, ototLain: String, alat: String
    var petunjuk: [String]
    var id: String { slug }

    private static let kamusOtot = ["Core": "perut", "Glutes": "bokong", "Quads": "paha depan", "Chest": "dada", "Shoulders": "bahu", "Back": "punggung", "Triceps": "trisep", "Hamstrings": "paha belakang", "Lats": "sayap punggung",
        "Legs": "kaki", "Biceps": "bisep", "Upper Back": "punggung atas", "Calves": "betis", "Forearms": "lengan bawah", "Rear Delts": "bahu belakang", "Posterior Chain": "badan bagian belakang", "Mobility": "kelenturan",
        "Lower Back": "punggung bawah", "Adductors": "paha dalam", "Hips": "pinggul", "Groin": "paha dalam", "Grip": "genggaman", "Cardio": "jantung dan napas"]
    private static let kamusAlat = ["Bodyweight": "tanpa alat", "Machine": "mesin", "Barbell": "barbel", "Cable": "kabel", "Resistance Band": "karet", "Cardio": "kardio", "Pull-up Bar": "palang", "Wall": "dinding", "Towel": "handuk",
        "Plate": "piringan beban", "Kettlebell": "kettlebell", "Doorway": "pintu", "Box": "kotak", "Bench": "bangku", "Chair": "kursi", "Stability Ball": "bola", "Dumbbell": "dumbbell"]

    static let semua: [Gerakan] = {
        var p: [String: [String]] = [:]
        for l in GerakanData.petunjuk.split(separator: "\n") { let x = l.split(separator: "|").map(String.init); if x.count == 4 { p[x[0]] = Array(x[1...]) } }
        return GerakanData.daftar.split(separator: "\n").compactMap { l in
            let x = l.split(separator: "|", omittingEmptySubsequences: false).map(String.init); guard x.count == 5 else { return nil }
            return Gerakan(slug: x[0], nama: x[1], otot: kamusOtot[x[2]] ?? x[2].lowercased(), ototLain: x[3].split(separator: ",").map { kamusOtot[String($0)] ?? $0.lowercased() }.joined(separator: ", "),
                           alat: kamusAlat[x[4]] ?? x[4].lowercased(), petunjuk: p[x[0]] ?? [])
        }
    }()
    private static let peta = Dictionary(uniqueKeysWithValues: semua.map { ($0.slug, $0) })

    /// Nama yang biasa ditulis orang → ilustrasi yang paling pas
    private static let alias: [String: String] = ["chest press": "machine-chest-press", "chest press machine": "machine-chest-press", "shoulder press": "seated-dumbbell-press", "seated shoulder press": "seated-dumbbell-press",
        "dumbbell shoulder press": "seated-dumbbell-press", "shoulder press machine": "machine-shoulder-press", "military press": "overhead-press", "ohp": "overhead-press", "triceps cable pushdown": "tricep-pushdown", "cable pushdown": "tricep-pushdown",
        "pushdown": "tricep-pushdown", "seated cable row": "seated-row", "cable row": "seated-row", "row": "seated-row", "rowing": "rowing", "dumbbell biceps curl": "bicep-curl", "dumbbell curl": "bicep-curl", "curl": "bicep-curl", "bisep curl": "bicep-curl",
        "barbell squat": "squat", "back squat": "squat", "rdl": "romanian-deadlift", "dumbbell rdl": "dumbbell-romanian-deadlift", "lunges": "forward-lunge", "lunge": "forward-lunge", "leg raise": "lying-leg-raise", "leg raises": "lying-leg-raise",
        "calf raises": "calf-raise", "lateral raises": "lateral-raise", "side raise": "lateral-raise", "sit up": "crunch", "situp": "crunch", "pushup": "push-up", "benchpress": "bench-press", "legpress": "leg-press", "facepull": "face-pull", "deadbug": "dead-bug", "pullup": "pull-up", "pec fly": "pec-deck", "chest fly": "pec-deck", "butterfly": "pec-deck",
        "lari": "running", "lari santai": "running", "lari sore": "running", "jogging": "running", "jalan": "walking", "jalan santai": "walking", "pemanasan jalan": "walking", "pendinginan jalan": "walking", "treadmill": "treadmill-incline-walk",
        "sepeda": "cycling", "sepeda statis": "cycling", "lompat tali": "jump-rope", "skipping": "jump-rope", "renang": "swimming", "peregangan": "hamstring-stretch", "stretching": "hamstring-stretch", "back extension": "back-extension", "abduktor": "hip-abduction-machine", "adduktor": "hip-adduction-machine"]

    /// "Plank 20–40 detik" → "plank"; "Biceps curl (menit)" → "bicep curl"
    static func rapikan(_ s: String) -> String {
        var t = " " + s.lowercased().replacingOccurrences(of: #"\([^)]*\)"#, with: " ", options: .regularExpression) + " "
        t = t.replacingOccurrences(of: #"\d+(\s*[–-]\s*\d+)?\s*(menit|detik|kg|x|rep|reps|set)?"#, with: " ", options: .regularExpression)
        t = t.replacingOccurrences(of: #"[^a-z]+"#, with: " ", options: .regularExpression)
        for (a, b) in [("biceps", "bicep"), ("triceps", "tricep"), ("bisep", "bicep"), ("trisep", "tricep"), ("dumbell", "dumbbell"), ("dumbel", "dumbbell"), ("barbel ", "barbell "), ("pull down", "pulldown"), ("push down", "pushdown"), ("mesin", "machine"), ("db ", "dumbbell ")] {
            t = t.replacingOccurrences(of: " " + a, with: " " + b)
        }
        return t.split(separator: " ").joined(separator: " ")
    }
    static func satu(_ nama: String) -> Gerakan? {
        let q = rapikan(nama); guard !q.isEmpty else { return nil }
        if let g = peta[q.replacingOccurrences(of: " ", with: "-")] { return g }
        for (a, s) in alias where rapikan(a) == q { return peta[s] }
        // kata yang sama paling banyak; semua kata inti nama ilustrasi harus tersebut supaya tidak salah gambar
        let k = Set(q.split(separator: " ").map(String.init))
        var baik: (Gerakan, Double)?
        for g in semua {
            let w = Set(g.slug.split(separator: "-").map(String.init)), sama = w.intersection(k).count
            guard sama == w.count, w.count > 1 || k.count <= 2 else { continue }
            let n = Double(sama) / Double(k.count) + Double(w.count) * 0.01
            if baik == nil || n > baik!.1 { baik = (g, n) }
        }
        if let b = baik, b.1 >= 0.5 { return b.0 }
        for (a, s) in alias.sorted(by: { $0.key.count > $1.key.count }) where a.count > 3 && (" " + q + " ").contains(" " + rapikan(a) + " ") { return peta[s] }
        return nil
    }
    /// "Leg press / goblet squat" berisi dua pilihan gerakan
    static func cari(_ nama: String) -> [Gerakan] {
        var o: [Gerakan] = []
        for b in nama.components(separatedBy: CharacterSet(charactersIn: "/")) { if let g = satu(b), !o.contains(g) { o.append(g) } }
        return o
    }
}

extension AppCommand {
    /// Kartu berisi peragaan gerakan. Tiap baris: nama, takaran, "", slug, otot, alat, lalu petunjuk.
    static func kartuGerakan(_ judul: String, _ sub: String, _ ex: [GymExercise]) -> Kartu? {
        let b: [[String]] = ex.flatMap { e -> [[String]] in
            let g = Gerakan.cari(e.name), bagian = e.name.components(separatedBy: "/").map { $0.trimmingCharacters(in: .whitespaces) }
            let lama = e.name.range(of: #"\d+(\s*[–-]\s*\d+)?\s*(menit|detik)"#, options: .regularExpression).map { String(e.name[$0]) }
            let tk = e.reps <= 1 ? [e.sets > 1 ? "\(e.sets) set" : nil, lama].compactMap { $0 }.joined(separator: ", ") : "\(e.sets) × \(e.reps)" + (e.weight > 0 ? ", \(e.weight == e.weight.rounded() ? String(Int(e.weight)) : String(e.weight)) kg" : "")
            return g.enumerated().map { i, x in [g.count > 1 && bagian.count == g.count ? bagian[i].prefix(1).uppercased() + bagian[i].dropFirst() : e.name, tk, "", x.slug, x.otot, x.alat] + x.petunjuk }
        }
        return b.isEmpty ? nil : Kartu(judul: judul, sub: sub, jenis: "gerak", baris: b)
    }

    /// "contoh gerakan push", "cara lat pulldown", "peragakan latihan hari ini", "gambar gerakan legs"
    static func perintahGerakan(_ c: AppConfig, _ t: String, _ now: Date) -> Hasil? {
        let minta = ada(t, "contoh|contohnya|contohkan|contohin|cara|caranya|gimana caranya|peragakan|peragain|peraga|gambar|gambarnya|gerakan|gerakannya|teknik|pola")
        guard minta, !ada(t, "tambah|tambahkan|hapus|ganti|ubah|catat|jadi|sholat|salat|masak|shalat") else { return nil }
        let kataGym = ada(t, "gerakan|gerakannya|gym|latihan|pola|peragakan|peragain")
        var q = t.replacingOccurrences(of: #"\b(coba|tolong|dong|ya|kasih|lihat|liat|tampilkan|tampilin|kasi|tahu|contoh|contohnya|contohkan|contohin|cara|caranya|gimana|bagaimana|peragakan|peragain|peraga|gambar|gambarnya|gerakan|gerakannya|teknik|pola|latihan|gym|yang|benar|untuk|buat|melakukan|nya|day|aku|apa|aja|saja|semua|hari|ini|besok|dengan|dan)\b"#, with: " ", options: .regularExpression).split(separator: " ").joined(separator: " ")
        // salah dengar yang umum untuk nama program
        for (a, b) in [("tarik|narik", "pull"), ("dorong", "push"), ("kaki", "legs"), ("atas|badan atas", "upper"), ("pul|pool|pull|puul|pol|full(?! body)", "pull"), ("pus|puss|push|posh|puh|pusy", "push"), ("lek|leg|leks|lex", "legs"), ("aper|uper|apper", "upper"), ("lower|lowor|loer", "lower")] {
            q = q.replacingOccurrences(of: "^(\(a))$", with: b, options: .regularExpression)
        }
        // satu gerakan
        if !q.isEmpty {
            let punya = c.gymPlans.flatMap(\.exercises).first { Gerakan.rapikan($0.name) == Gerakan.rapikan(q) }
            let prog = c.gymPlans.first { p in let n = p.name.lowercased().split(separator: " ").map(String.init), w = q.split(separator: " ").map(String.init); return !w.isEmpty && w.allSatisfy { a in n.contains { mirip(a, $0) } } }
            if prog == nil || punya != nil, let g = Gerakan.satu(q) {
                let tk = c.gymPlans.flatMap(\.exercises).first { Gerakan.cari($0.name).contains(g) }
                var e = tk ?? GymExercise(); e.name = g.nama; if tk == nil { e.sets = 1; e.reps = 1; e.weight = 0 }
                if let k = kartuGerakan(g.nama, "Otot \(g.otot)", [e]) { return Hasil("Ini contoh \(g.nama).", lengkap: false, jawab: true, kartu: k) }
            }
            if let p = prog, let k = kartuGerakan(p.name, "Contoh gerakan", p.exercises) { return Hasil("Ini contoh gerakan \(p.name).", lengkap: true, jawab: true, kartu: k) }
            return nil
        }
        guard kataGym else { return nil }
        let cal = Calendar.current, awal = ada(t, "besok") ? 1 : 0
        for n in awal..<(awal + 7) {
            let d = cal.date(byAdding: .day, value: n, to: now)!, p = c.gymPlans.filter { $0.days.contains(cal.component(.weekday, from: d)) }
            if let k = kartuGerakan(p.map(\.name).joined(separator: " + "), n == 0 ? "Latihan hari ini" : "Latihan \(namaHari(cal.component(.weekday, from: d)))", p.flatMap(\.exercises)) {
                return Hasil("Ini contoh gerakannya.", lengkap: ada(t, "hari ini|besok"), jawab: true, kartu: k)
            }
        }
        guard ada(t, "contoh|contohnya|contohkan|contohin|cara|caranya|peragakan|peragain|gambar|teknik") else { return nil }
        return Hasil("Sebut nama gerakannya, misalnya contoh gerakan bench press.", jawab: true)
    }
}
