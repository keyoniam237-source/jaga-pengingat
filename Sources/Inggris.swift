import Foundation

/// Kata-kata bahasa Inggris untuk laporan pagi. Judul yang tidak dikenal dibiarkan seperti yang ditulis pengguna.
enum Inggris {
    static let hari = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    static let bulan = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    /// Frasa dulu (yang panjang di atas), lalu kata satu-satu
    private static let kamus: [(String, String)] = [
        ("bangun dan subuh", "wake up and Fajr prayer"), ("bangun subuh timbang", "wake up, Fajr prayer, and weigh in"), ("ukur lingkar pinggang", "measure your waist"), ("siap siap gym", "get ready for the gym"), ("setelah gym", "after the gym"), ("siap siap", "get ready for"), ("bersiap", "get ready"),
        ("lari sore", "evening run"), ("lari pagi", "morning run"), ("lari santai", "easy run"), ("jalan santai", "easy walk"), ("makan siang", "lunch"), ("makan malam", "dinner"), ("makan pagi", "breakfast"), ("minum air putih", "drink water"), ("minum air", "drink water"), ("minum obat", "take your medicine"), ("minum vitamin", "take your vitamins"),
        ("mulai kerja", "start work"), ("pulang kerja", "finish work"), ("selesai kerja", "finish work"), ("belanja mingguan", "weekly shopping"), ("belanja segar", "fresh food shopping"), ("belanja bulanan", "monthly shopping"), ("tidur siang", "nap"), ("rapat tim", "team meeting"),
        ("sholat subuh", "Fajr prayer"), ("sholat dzuhur", "Dhuhr prayer"), ("sholat ashar", "Asr prayer"), ("sholat maghrib", "Maghrib prayer"), ("sholat isya", "Isha prayer"), ("sholat jumat", "Friday prayer"), ("sholat tahajud", "Tahajjud prayer"), ("sholat dhuha", "Duha prayer"),
        ("sarapan", "breakfast"), ("camilan", "snack"), ("tidur", "bedtime"), ("bangun", "wake up"), ("mandi", "shower"), ("olahraga", "workout"), ("latihan", "workout"), ("belanja", "shopping"), ("rapat", "meeting"), ("kerja", "work"), ("kuliah", "class"), ("sekolah", "school"), ("belajar", "study"), ("istirahat", "rest"), ("mengaji", "Quran reading"), ("ngaji", "Quran reading"),
        ("berangkat", "leave"), ("pulang", "go home"), ("jemput", "pick up"), ("antar", "drop off"), ("bayar", "pay"), ("beli", "buy"), ("telepon", "call"), ("kirim", "send"), ("bersih bersih", "cleaning"), ("cuci baju", "laundry"), ("timbang", "weigh in"), ("lari", "run"), ("makan", "meal"), ("subuh", "Fajr"), ("dengan", "with"), ("dan", "and"), ("setelah", "after"), ("sebelum", "before"), ("di", "at"), ("ke", "to"), ("jam", "at")]

    static func judul(_ s: String) -> String {
        var t = s.replacingOccurrences(of: #"\([^)]*\)"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #",?\s*berangkat jam \d.*$"#, with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: #"\s*\b(hari )?(senin|selasa|rabu|kamis|jumat|sabtu|minggu|ahad)?\s*(tanggal )?\d{1,2} (januari|februari|maret|april|mei|juni|juli|agustus|september|oktober|november|desember)( \d{4})?\b"#, with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: #"[·:,\-]+"#, with: " ", options: .regularExpression)
        t = t.split(separator: " ").joined(separator: " ")
        if t.isEmpty { return s }
        // "Gym Push Day" → "push day workout"
        if let r = t.range(of: #"^(gym|latihan) (push|pull|legs?|upper|lower|full body)\b"#, options: [.regularExpression, .caseInsensitive]) {
            let p = t[r].split(separator: " ").dropFirst().joined(separator: " ").lowercased(); return (p == "leg" ? "legs" : p).prefix(1).uppercased() + p.dropFirst() + (p.hasPrefix("leg") ? "" : " day") + " workout"
        }
        if let r = t.range(of: #"^gym (?=lari|jalan)"#, options: [.regularExpression, .caseInsensitive]) { t.removeSubrange(r) }
        for (a, b) in kamus { t = t.replacingOccurrences(of: "(?<![\\p{L}])\(a)(?![\\p{L}])", with: b, options: [.regularExpression, .caseInsensitive]) }
        return t.prefix(1).uppercased() + t.dropFirst()
    }
    static func jam(_ m: Int) -> String {
        let h = m / 60, n = m % 60, j = h % 12 == 0 ? 12 : h % 12
        return (n == 0 ? "\(j)" : "\(j):" + (n < 10 ? "0" : "") + "\(n)") + (h < 12 ? " AM" : " PM")
    }
    static func cuaca(_ k: Int) -> String {
        switch k {
        case 0, 1: return "clear skies"
        case 2: return "partly cloudy"
        case 5, 10: return "haze"
        case 45: return "fog"
        case 60, 61, 80: return "light rain"
        case 63: return "moderate rain"
        case 65: return "heavy rain"
        case 17, 95...: return "thunderstorms"
        default: return "cloudy"
        }
    }
    /// "Hujan ringan siang dan sore" → "light rain, midday and late afternoon"
    static func cuaca(_ r: Cuaca.Ringkas) -> String {
        guard Cuaca.parah(r.kode) > 0 else { return cuaca(r.kode) }
        if r.ket.hasSuffix("sepanjang hari") { return cuaca(r.kode) + " throughout the day" }
        let w = r.ket.split(separator: " ").compactMap { ["pagi": "morning", "siang": "midday", "sore": "late afternoon", "malam": "evening", "dan": "and", "sampai": "to"][String($0)] }
        return cuaca(r.kode) + (w.isEmpty ? "" : ", " + w.joined(separator: " "))
    }
}
