import Foundation

enum Hijri {
    static let months = ["Muharram", "Safar", "Rabiul Awal", "Rabiul Akhir", "Jumadil Awal", "Jumadil Akhir",
                         "Rajab", "Sya'ban", "Ramadhan", "Syawal", "Dzulqa'dah", "Dzulhijjah"]

    static func components(for date: Date, offset: Int) -> (day: Int, month: Int, year: Int) {
        let shifted = Calendar.current.date(byAdding: .day, value: offset, to: date) ?? date
        var cal = Calendar(identifier: .islamicUmmAlQura)
        cal.timeZone = .current
        let c = cal.dateComponents([.day, .month, .year], from: shifted)
        let hitung = (day: c.day ?? 1, month: c.month ?? 1, year: c.year ?? 1)
        return offset == 0 ? resmi(shifted, hitung, cal) : hitung
    }

    /// Umm al-Qura bisa berbeda sehari dengan kalender pemerintah. Di sekitar awal bulan yang tanggal resminya diketahui, ikuti yang resmi,
    /// supaya kalender, kartu Lebaran, dan hari yang dilarang puasa selalu sama.
    private static func resmi(_ d: Date, _ h: (day: Int, month: Int, year: Int), _ islam: Calendar) -> (day: Int, month: Int, year: Int) {
        func sisa(_ a: Date) -> Int { HariPenting.sisa(d, a) }
        let awal = HariPenting.awalBulanResmi
        if let x = awal.last(where: { (0...29).contains(sisa($0.tgl)) }) {
            let n = sisa(x.tgl), berikut = awal.first { $0.tgl > x.tgl && HariPenting.sisa($0.tgl, x.tgl) <= 30 }
            // hari ke-30 hanya ada kalau bulan berikutnya belum masuk
            if n < 29 || berikut.map({ $0.tgl > d }) ?? (h.month == x.bulan) {
                let t = islam.dateComponents([.year], from: Calendar.current.date(byAdding: .day, value: 14, to: x.tgl) ?? d).year ?? h.year
                return (n + 1, x.bulan, t)
            }
            return h
        }
        // sehari dua hari sebelum awal resmi, hitungan sudah masuk bulan baru: masih akhir bulan sebelumnya
        if let x = awal.first(where: { (-2 ... -1).contains(sisa($0.tgl)) }), h.month == x.bulan { return (31 + sisa(x.tgl), x.bulan == 1 ? 12 : x.bulan - 1, x.bulan == 1 ? h.year - 1 : h.year) }
        return h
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
