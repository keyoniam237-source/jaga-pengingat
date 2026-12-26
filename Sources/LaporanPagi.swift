import Foundation
#if os(macOS)
import AppKit
import IOKit.pwr_mgt
#endif

// MARK: - Laporan pagi: isi hari ini, diucapkan asisten sambil layarnya tampil berurutan

extension AppCommand {
    static var laporanAktif: Bool { UserDefaults.standard.object(forKey: "laporan.aktif") as? Bool ?? true }
    static var laporanSuara: Bool { UserDefaults.standard.object(forKey: "laporan.suara") as? Bool ?? true }
    /// Menit sejak tengah malam
    static var laporanMenit: Int { UserDefaults.standard.object(forKey: "laporan.menit") as? Int ?? 390 }

    static func laporan(_ c: AppConfig, _ now: Date) -> Hasil {
        let cal = Calendar.current, kini = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now), k = keyFmt.string(from: now), wd = cal.component(.weekday, from: now)
        let h = kini / 60, salam = h < 11 ? "Selamat pagi" : h < 15 ? "Selamat siang" : h < 18 ? "Selamat sore" : "Selamat malam"
        let sapa = UserDefaults.standard.string(forKey: "voice.greeting") ?? "Halo Aim", nama = sapa.hasPrefix("Halo ") ? String(sapa.dropFirst(5)) : c.prayer.userName
        // jadwal, sholat, dan latihan yang belum lewat
        var x = isiHari(c, now).map { ($0.0, $0.1) }
        if c.prayer.enabled {
            let calc = PrayerCalculator(settings: c.prayer); var z = Calendar(identifier: .gregorian); z.timeZone = calc.timeZone
            for (n, d) in calc.times(for: now) where n != .terbit { x.append((z.component(.hour, from: d) * 60 + z.component(.minute, from: d), "Sholat \(n.rawValue)")) }
        }
        let gym = c.gymPlans.filter { $0.days.contains(wd) }
        // jam latihan mengikuti alarmnya kalau ada
        func jamGym(_ g: GymPlan) -> String? {
            let r = c.reminders.first { $0.enabled && $0.gymPlan == g.id.uuidString.lowercased() && ($0.date.map { $0 == k } ?? $0.days.contains(wd)) }
            let m = r.map { $0.hour * 60 + $0.minute } ?? g.hour * 60 + g.minute
            return m >= kini ? pukul(m / 60, m % 60) : nil
        }
        for g in gym where !c.reminders.contains(where: { $0.enabled && $0.gymPlan == g.id.uuidString.lowercased() }) { x.append((g.hour * 60 + g.minute, "Latihan \(g.name)")) }
        x = x.filter { $0.0 >= kini }.sorted { $0.0 < $1.0 }
        var s: [Kartu] = []
        if !x.isEmpty { s.append(Kartu(judul: "Agenda hari ini", sub: "\(x.count) kegiatan, mulai \(pukul(x[0].0 / 60, x[0].0 % 60))", jenis: "waktu", baris: x.enumerated().map { [$1.1, pukul($1.0 / 60, $1.0 % 60), $0 == 0 ? "on" : ""] })) }
        for g in gym where !g.exercises.isEmpty { s.append(Kartu(judul: g.name, sub: "Latihan hari ini" + (jamGym(g).map { " jam \($0)" } ?? ""), jenis: "harga", baris: g.exercises.map { [$0.name, "\($0.sets) × \($0.reps)", ""] })) }
        // cuaca hari ini dari BMKG, kalau prakiraannya sudah ada
        let cu = Cuaca.tersimpan(c.prayer).flatMap { Cuaca.ringkas($0, now, dari: now) }
        if cu != nil, let k = perintahCuaca(c, "cuaca hari ini", now)?.kartu { s.append(k) }
        // menu makan hari ini
        let mk = c.reminders.filter { r in r.enabled && !r.message.isEmpty && (r.date.map { $0 == k } ?? r.days.contains(wd)) && r.hour * 60 + r.minute >= kini && cocokPola(inti(r.title).lowercased(), "^(sarapan|makan|camilan|whey)") }.sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
        if !mk.isEmpty { s.append(Kartu(judul: "Menu hari ini", sub: "\(mk.count) kali makan", baris: mk.map { [$0.message, "\(inti($0.title)) \(pukul($0.hour, $0.minute))", ""] })) }
        // tugas: tenggat hari ini dan yang terlewat dulu, lalu yang tanpa tanggal
        let tg = c.todos.filter { !$0.isDone(today: k) && ($0.due.isEmpty || $0.due.prefix(10) <= k[...] || $0.daily) }.sorted { (($0.due.isEmpty ? 1 : 0), $0.due) < (($1.due.isEmpty ? 1 : 0), $1.due) }
        if !tg.isEmpty { s.append(Kartu(judul: "Tugas", sub: "\(tg.count) perlu diselesaikan", jenis: "teks", baris: tg.prefix(12).map { [$0.title, "", $0.important ? "on" : ""] })) }
        // belanja, kalau hari ini jadwalnya
        if let b = c.budget { for l in b.lists where l.day == wd && (l.mulai ?? "") <= k { let tk = b.ticks[Anggaran.kunci(l, now: now)] ?? [:]
            s.append(Kartu(judul: "Belanja hari ini", sub: Anggaran.rp(l.items.reduce(0) { $0 + $1.p }), jenis: "harga", baris: l.items.map { [$0.n, Anggaran.rp($0.p), tk[$0.id] != nil ? "cek" : ""] })) } }
        let pr = semuaTemuan(c, now).filter(\.penting).prefix(4)
        if !pr.isEmpty { s.append(Kartu(judul: "Perlu perhatian", sub: "Hasil analisis datamu", jenis: "rinci", baris: pr.map { [$0.alasan, $0.inti, "on"] })) }
        let t = cal.dateComponents([.day, .month], from: now), tgl = "\(namaHari(wd)), \(t.day!) \(nBulan[t.month! - 1].capitalized)"
        var r = Hasil("\(salam), \(nama). " + (x.isEmpty ? "Tidak ada agenda lagi hari ini." : "Hari ini ada \(x.count) kegiatan" + (gym.first.map { ", latihan \($0.name)" + (jamGym($0).map { " jam \($0)" } ?? "") } ?? "") + (tg.isEmpty ? "" : ", dan \(tg.count) tugas") + "."), lengkap: true, jawab: true,
                      kartu: Kartu(judul: "\(salam), \(nama)", sub: x.isEmpty ? "\(tgl), tidak ada agenda lagi" : "Ini adalah jadwal Anda hari ini"))
        r.susul = s
        if laporanSuara {
            // yang dibacakan hanya yang penting; minum air dan camilan cukup terlihat di layar
            let p = x.filter { !cocokPola($0.1.lowercased(), "minum|camilan|whey") }, jd = p.isEmpty ? x : p
            func jamUcap(_ m: Int) -> String { m % 60 == 0 ? "jam \(m / 60)" : "jam \(m / 60) lewat \(m % 60) menit" }
            var u = "\(salam), \(nama). Hari ini \(tgl). "
            if jd.isEmpty { u += "Tidak ada agenda lagi hari ini. " } else {
                u += "Ini adalah jadwal Anda hari ini. " + jd.prefix(12).map { "\(jamUcap($0.0)), \($0.1)" }.joined(separator: ". ") + ". "
                if jd.count > 12 { u += "Dan \(jd.count - 12) kegiatan lagi di layar. " }
            }
            if let w = cu { u += "Cuaca hari ini \(w.ket.lowercased()), \(w.min) sampai \(w.max) derajat. " }
            if let g = gym.first, !g.exercises.isEmpty { u += "Latihan hari ini \(g.name), \(g.exercises.count) gerakan. " }
            if !tg.isEmpty { u += "Ada \(tg.count) tugas" + (tg.first.map { ", yang pertama \(inti($0.title))" } ?? "") + ". " }
            if let f = pr.first { u += "Yang perlu diperhatikan, \(f.inti). " }
            // "Rp102.000" dibaca "102 ribu rupiah"
            u = u.replacingOccurrences(of: #"Rp(\d+)\.(\d)00\.000"#, with: "$1 koma $2 juta rupiah", options: .regularExpression)
                .replacingOccurrences(of: #"Rp(\d+)\.000\b"#, with: "$1 ribu rupiah", options: .regularExpression)
            r.ucap = u + "Selamat beraktivitas, \(nama)."
        }
        return r
    }

    /// "laporan pagi", "selamat pagi", "laporan pagi jam 7", "matikan laporan pagi"
    static func perintahLaporan(_ c: AppConfig, _ t: String, _ now: Date) -> Hasil? {
        let sebut = ada(t, "laporan|briefing|brifing|rangkuman") && ada(t, "pagi|harian|hari ini|hari|jadwal")
        if cocokPola(t, "^(selamat|met) (pagi|siang|sore|malam)( jaga| jagaku| jarvis)?$") { return laporan(c, now) }
        guard sebut else { return nil }
        if cocokPola(t, "^(matikan|matiin|nonaktifkan|hentikan|stop) ") { return Hasil("Oke, laporan pagi aku matikan.", lengkap: true, efek: { UserDefaults.standard.set(false, forKey: "laporan.aktif") }) }
        if let j = jam(t) {
            let m = (ada(t, "sore|malam") ? j.h : j.h % 24) * 60 + j.m
            return Hasil("Oke, laporan pagi tampil tiap hari jam \(pukul(m / 60, m % 60)).", lengkap: j.jelas, efek: { UserDefaults.standard.set(m, forKey: "laporan.menit"); UserDefaults.standard.set(true, forKey: "laporan.aktif") })
        }
        if cocokPola(t, "^(nyalakan|nyalain|aktifkan|hidupkan) ") { return Hasil("Oke, laporan pagi tampil tiap hari jam \(pukul(laporanMenit / 60, laporanMenit % 60)).", lengkap: true, efek: { UserDefaults.standard.set(true, forKey: "laporan.aktif") }) }
        return laporan(c, now)
    }
}

#if os(macOS)
/// Menampilkan laporan sekali sehari pada jamnya. Kalau Mac sedang tidur, ditampilkan begitu Mac dibuka (sampai 5 jam kemudian).
final class PenjagaLaporan {
    static let shared = PenjagaLaporan()
    private var jam: Timer?
    func mulai() {
        let t = Timer(timeInterval: 15, repeats: true) { [weak self] _ in self?.cek() }
        RunLoop.main.add(t, forMode: .common); jam = t
        for n in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self?.cek() } }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in self?.cek() }
    }
    static func waktunya(_ now: Date, menit: Int, terakhir: String?) -> Bool {
        let c = Calendar.current, m = c.component(.hour, from: now) * 60 + c.component(.minute, from: now)
        return m >= menit && m < menit + 300 && terakhir != AppCommand.keyFmt.string(from: now)
    }
    private func cek(_ now: Date = Date()) {
        let d = UserDefaults.standard
        guard AppCommand.laporanAktif, Self.waktunya(now, menit: AppCommand.laporanMenit, terakhir: d.string(forKey: "laporan.terakhir")) else { return }
        // jangan menyela alarm, percakapan, atau rekaman; dicoba lagi 15 detik kemudian
        guard !AppCommand.sedangBunyi(), VoiceAssistant.shared.phase == .idle else { return }
        d.set(AppCommand.keyFmt.string(from: now), forKey: "laporan.terakhir")
        tampil(now)
    }
    func tampil(_ now: Date = Date()) {
        var id: IOPMAssertionID = 0
        IOPMAssertionDeclareUserActivity("Laporan pagi Jagaku" as CFString, kIOPMUserActiveLocal, &id)   // layar yang padam dinyalakan
        Diagnosa.catat("laporan pagi")
        AppCommand.bukaHalaman?("utama")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { VoiceAssistant.shared.sampaikan(AppCommand.laporan(Store.shared.config, now), ulang: true) }
    }
}
#endif
