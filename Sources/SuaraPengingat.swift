import AppKit

/// Suara orang untuk pengingat: tiap jadwal punya kalimatnya sendiri, diulang beberapa kali.
/// Rekamannya ada di Resources/bunyi/pengingat (m4a).
enum SuaraPengingat {
    static let kunci = "pengingat.suara", kunciKali = "pengingat.kali"
    static var nyala: Bool { UserDefaults.standard.object(forKey: kunci) as? Bool ?? true }
    static var kali: Int { min(5, max(1, UserDefaults.standard.object(forKey: kunciKali) as? Int ?? 3)) }

    static func berkas(_ nama: String) -> URL? {
        let dir = WidgetAssets.directory.map { URL(fileURLWithPath: $0) } ?? Bundle.main.resourceURL
        guard let u = dir?.appendingPathComponent("bunyi/pengingat/\(nama).m4a"), FileManager.default.fileExists(atPath: u.path) else { return nil }
        return u
    }

    /// Kalimat yang cocok untuk satu pengingat. `hari` = semua agenda hari itu, `subuh` = waktu Subuh hari itu.
    static func untuk(_ i: AgendaItem, hari: [AgendaItem], subuh: Date?) -> [String] {
        guard i.kind == .reminder else {
            // azan tetap azan; kalau bunyinya bukan rekaman azan, baru diucapkan
            return i.kind == .prayer && i.id.hasPrefix("p-") && !i.id.hasPrefix("p-buka") && !i.sound.hasPrefix("/") && i.title.hasPrefix("Waktunya") ? ["sholat-masuk"] : []
        }
        let t = i.title.lowercased()
        func ada(_ k: String...) -> Bool { k.contains { t.contains($0) } }
        if ada("jangan tidur") { return ["jangan-tidur-lagi"] }
        if ada("bangun") { return [subuh.map { $0 > i.date } ?? false ? "bangun" : "bangun-b"] + (ada("timbang") ? ["timbang"] : []) }
        if ada("lingkar pinggang") { return ["ukur-pinggang"] }
        if ada("timbang") { return ["timbang"] }
        if ada("matahari") { return ["matahari"] }
        if ada("siap-siap tidur", "siap tidur") { return ["siap-tidur"] }
        if t.hasPrefix("tidur") { return ["tidur"] }
        if ada("stop kopi") { return ["stop-kopi"] }
        if ada("minum air", "minum putih") || t == "minum" {
            let m = hari.filter { $0.kind == .reminder && ($0.title.lowercased().contains("minum air") || $0.title.lowercased() == "minum") }.sorted { $0.date < $1.date }
            let n = m.firstIndex { $0.id == i.id } ?? 0
            if n > 0, n == m.count - 1, Calendar.current.component(.hour, from: i.date) >= 18 { return ["minum-5"] }
            return ["minum-\(n % 4 + 1)"]
        }
        if ada("bayar") { return ["bayar"] }
        if ada("whey") { return [ada("setelah gym") ? "whey-gym" : "whey"] }
        if ada("siap-siap gym", "siap gym") { return ["gym-siap"] }
        if ada("kenalan alat") { return ["gym-kenalan"] }
        if ada("lari") { return ["lari"] }
        if t.hasPrefix("gym") {
            for h in ["a", "b", "c", "d"] where t.hasPrefix("gym · \(h) ") { return ["gym-" + h] }
            return ["gym-berangkat"]
        }
        if ada("sarapan") { return ["sarapan"] }
        if ada("makan siang") { return ["makan-siang"] }
        if ada("makan malam") { return ["makan-malam"] }
        if ada("camilan") { return ["camilan"] }
        if ada("belanja segar") { return ["belanja-segar"] }
        if ada("belanja") { return ["belanja-mingguan"] }
        if ada("mulai kerja") { return ["mulai-kerja"] }
        if ada("hubungi coffee", "kirim pesan ke coffee", "wa coffee") { return ["hubungi-toko"] }
        if ada("coffee shop", "keliling toko") { return ["coffee-shop"] }
        if ada("berangkat") { return ["berangkat"] }
        if ada("tugas") { return ["tugas"] }
        return ["umum-1"]
    }

    struct Tambahan { let date: Date, judul: String, rinci: String, simbol: String, klip: [String] }

    /// Peringatan sebelum waktunya: 5 menit sebelum sholat, persiapan gym, persiapan berangkat, dan hari libur latihan.
    static func tambahan(_ hari: [AgendaItem], sholat: [(PrayerName, Date)], sudahAda: Bool) -> [Tambahan] {
        var o: [Tambahan] = []
        let cal = Calendar.current, ing = hari.filter { $0.kind == .reminder }, jam = DateFormatter(); jam.dateFormat = "HH.mm"
        let bangun = ing.first { $0.title.lowercased().contains("bangun") }?.date
        if !sudahAda {
            for (n, t) in sholat where n != .terbit {
                let d = t.addingTimeInterval(-300)
                if let b = bangun, d < b { continue }   // jangan membangunkan sebelum jam bangun
                if n == .dzuhur, cal.component(.weekday, from: t) == 6 {
                    o.append(Tambahan(date: t.addingTimeInterval(-2700), judul: "Siap-siap sholat Jumat", rinci: "Dzuhur \(jam.string(from: t))", simbol: "moon.stars", klip: ["jumat-siap"])); continue
                }
                o.append(Tambahan(date: d, judul: "5 menit lagi \(n.rawValue)", rinci: "Masuk waktu \(jam.string(from: t))", simbol: "moon.stars", klip: ["\(n.rawValue.lowercased())-5menit"]))
            }
        }
        let gym = ing.filter { $0.title.hasPrefix("Gym ·") && !$0.title.contains("Lari") || $0.title == "Kenalan alat gym" }
        if let g = gym.first {
            if !ing.contains(where: { $0.title.lowercased().contains("siap-siap gym") }) {
                o.append(Tambahan(date: g.date.addingTimeInterval(-1800), judul: "30 menit lagi gym", rinci: "Siapkan baju, handuk, dan botol minum", simbol: "dumbbell", klip: ["gym-siap"]))
            }
            o.append(Tambahan(date: g.date.addingTimeInterval(-600), judul: "Berangkat ke gym", rinci: "Mulai \(jam.string(from: g.date))", simbol: "dumbbell", klip: ["gym-berangkat"]))
        }
        for b in ing where b.title.lowercased().contains("berangkat") && !b.title.lowercased().contains("gym") {
            o.append(Tambahan(date: b.date.addingTimeInterval(-1800), judul: "30 menit lagi berangkat", rinci: b.title, simbol: "figure.walk", klip: ["siap-30menit"]))
            o.append(Tambahan(date: b.date.addingTimeInterval(-600), judul: "10 menit lagi berangkat", rinci: b.title, simbol: "figure.walk", klip: ["siap-10menit"]))
        }
        return o.sorted { $0.date < $1.date }
    }

    /// Hari tanpa gym dan lari, padahal minggu itu ada jadwal latihan
    static func liburLatihan(_ hari: [AgendaItem], _ c: AppConfig, _ day: Date) -> Tambahan? {
        guard c.reminders.contains(where: { $0.enabled && $0.title.hasPrefix("Gym ·") }), !hari.contains(where: { $0.title.hasPrefix("Gym ·") || $0.title == "Kenalan alat gym" }),
              let d = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: day) else { return nil }
        return Tambahan(date: d, judul: "Hari ini libur latihan", rinci: "Otot tumbuh waktu kamu istirahat", simbol: "bed.double", klip: ["istirahat-olahraga"])
    }
}

/// Memutar bunyi pembuka sekali, lalu kalimatnya beberapa kali dengan jeda.
final class PutarSuara {
    private let klip: [NSSound], kali: Int, pembuka: NSSound?
    private var timer: Timer?, kini: NSSound?
    private(set) var jalan = false, sudah = 0
    private static let jedaKlip = 0.35, jedaUlang = 1.4, lamaPembuka = 1.2
    static var volume: Float { Float(max(0.75, Bunyi.volume)) }

    init?(_ nama: [String], kali: Int = SuaraPengingat.kali, pembuka: NSSound? = NSSound(named: "Glass")) {
        klip = nama.compactMap { SuaraPengingat.berkas($0).flatMap { NSSound(contentsOf: $0, byReference: false) } }
        self.kali = kali; self.pembuka = pembuka
        if klip.isEmpty { return nil }
    }

    var lama: TimeInterval {
        let satu = klip.reduce(0) { $0 + $1.duration } + Double(klip.count - 1) * Self.jedaKlip
        return (pembuka == nil ? 0 : Self.lamaPembuka) + satu * Double(kali) + Double(kali - 1) * Self.jedaUlang
    }

    func mulai() {
        jalan = true
        guard let p = pembuka else { return langkah(0) }
        p.volume = Self.volume; p.play(); kini = p
        nanti(Self.lamaPembuka) { [weak self] in self?.langkah(0) }
    }

    private func langkah(_ n: Int) {
        guard jalan else { return }
        guard n < klip.count * kali else { jalan = false; kini = nil; return }
        // kamu sedang bicara ke Jagaku: tunggu sebentar, jangan menimpa
        if VoiceAssistant.shared.phase == .listening { return nanti(1) { [weak self] in self?.langkah(n) } }
        let s = klip[n % klip.count], akhir = n % klip.count == klip.count - 1
        kini?.stop(); s.stop(); s.currentTime = 0; s.volume = Self.volume; s.play(); kini = s
        if akhir { sudah += 1 }
        nanti(s.duration + (akhir ? Self.jedaUlang : Self.jedaKlip)) { [weak self] in self?.langkah(n + 1) }
    }

    private func nanti(_ d: TimeInterval, _ f: @escaping () -> Void) {
        timer?.invalidate()
        let t = Timer(timeInterval: d, repeats: false) { _ in f() }
        RunLoop.main.add(t, forMode: .common); timer = t
    }

    func berhenti() { jalan = false; timer?.invalidate(); timer = nil; kini?.stop(); kini = nil }
}
