import Foundation

enum Hijri {
    static let months = ["Muharram", "Safar", "Rabiul Awal", "Rabiul Akhir", "Jumadil Awal", "Jumadil Akhir",
                         "Rajab", "Sya'ban", "Ramadhan", "Syawal", "Dzulqa'dah", "Dzulhijjah"]

    static func components(for date: Date, offset: Int) -> (day: Int, month: Int, year: Int) {
        let shifted = Calendar.current.date(byAdding: .day, value: offset, to: date) ?? date
        var cal = Calendar(identifier: .islamicUmmAlQura)
        cal.timeZone = .current
        let c = cal.dateComponents([.day, .month, .year], from: shifted)
        return (c.day ?? 1, c.month ?? 1, c.year ?? 1)
    }

    static func text(for date: Date, offset: Int) -> String {
        let h = components(for: date, offset: offset)
        let m = (1...12).contains(h.month) ? months[h.month - 1] : ""
        return "\(h.day) \(m) \(h.year) H"
    }

    /// Hari-hari yang dilarang berpuasa (Idul Fitri, Idul Adha, hari Tasyrik)
    static func isForbiddenFast(_ h: (day: Int, month: Int, year: Int)) -> Bool {
        (h.month == 10 && h.day == 1) || (h.month == 12 && (10...13).contains(h.day))
    }
}
