import Foundation

/// Catatan harian di Mac ini: kegiatan yang sudah dilakukan dan air yang sudah diminum. Mulai dari kosong lagi tiap hari.
enum Misi {
    static let perubahan = Notification.Name("jagaMisi")
    private static let laci = "misi.harian"
    struct Catatan: Codable { var tgl = ""; var selesai: [String] = []; var air: [String: Int] = [:]; var riwayat: [[String: Int]] = [] }
    private static var ingatan: Catatan?

    static func catatan(_ now: Date) -> Catatan {
        let k = AppCommand.keyFmt.string(from: now)
        if ingatan == nil, let d = UserDefaults.standard.data(forKey: laci) { ingatan = try? JSONDecoder().decode(Catatan.self, from: d) }
        if let c = ingatan, c.tgl == k { return c }
        return Catatan(tgl: k)
    }
    static func simpan(_ c: Catatan) {
        ingatan = c; if let d = try? JSONEncoder().encode(c) { UserDefaults.standard.set(d, forKey: laci) }
        NotificationCenter.default.post(name: perubahan, object: nil)
    }

    // MARK: Air minum

    struct Gelas: Equatable { var id: String; var menit: Int; var target: Int; var isi: Int; var penuh: Bool { isi >= target } }
    static func soalAir(_ r: Reminder) -> Bool {
        AppCommand.cocokPola(r.title.lowercased(), #"\bminum\b"#) && !AppCommand.cocokPola(r.title.lowercased(), "obat|vitamin|jamu|kopi|teh|susu|suplemen|whey")
    }
    /// "300 ml", "0,5 liter", "2 gelas"; tanpa ukuran dianggap segelas 250 ml
    static func ml(_ s: String) -> Int? {
        let t = s.lowercased()
        if let g = AppCommand.grup(t, #"(\d+)\s*(?:ml|mili\w*|cc)\b"#), let n = Int(g[1] ?? "") { return n }
        if let g = AppCommand.grup(t, #"(\d+(?:[.,]\d+)?)\s*(?:liter|ltr|l)\b"#), let n = Double((g[1] ?? "").replacingOccurrences(of: ",", with: ".")) { return Int(n * 1000) }
        if let g = AppCommand.grup(t, #"(\d+)\s*gelas\b"#), let n = Int(g[1] ?? "") { return n * 250 }
        return nil
    }
    private static func hariIni(_ c: AppConfig, _ now: Date) -> [Reminder] {
        let wd = Calendar.current.component(.weekday, from: now), k = AppCommand.keyFmt.string(from: now)
        return c.reminders.filter { $0.enabled && ($0.date.map { $0 == k } ?? $0.days.contains(wd)) }.sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
    }
    static func gelas(_ c: AppConfig, _ now: Date) -> [Gelas] {
        let a = catatan(now).air
        return hariIni(c, now).filter(soalAir).map { r in
            let id = r.id.uuidString.lowercased(); return Gelas(id: id, menit: r.hour * 60 + r.minute, target: max(50, ml(r.message) ?? ml(r.title) ?? 250), isi: a[id] ?? 0) }
    }
    static func kini(_ now: Date) -> Int { let c = Calendar.current; return c.component(.hour, from: now) * 60 + c.component(.minute, from: now) }
    /// Gelas yang sedang diisi: jadwal terdekat yang sudah waktunya dan belum penuh, lalu jadwal berikutnya.
    static func aktif(_ g: [Gelas], _ menit: Int) -> Gelas? { g.last { !$0.penuh && $0.menit <= menit + 30 } ?? g.first { !$0.penuh } }

    /// nil = habiskan gelas yang sekarang. Kelebihannya mengalir ke gelas berikutnya.
    static func minum(_ c: AppConfig, _ n: Int?, _ now: Date) {
        var x = catatan(now), g = gelas(c, now), sisa = n ?? .max, catat: [String: Int] = [:]
        while sisa > 0, let a = aktif(g, kini(now)), let i = g.firstIndex(of: a) {
            let m = min(sisa, a.target - a.isi); g[i].isi += m; catat[a.id, default: 0] += m
            if n == nil { break }; sisa -= m
        }
        guard !catat.isEmpty else { return }
        for (k, v) in catat { x.air[k, default: 0] += v }
        x.riwayat = Array((x.riwayat + [catat]).suffix(20)); simpan(x); Bunyi.air.main()
    }
    static func batalMinum(_ now: Date) {
        var x = catatan(now); guard let a = x.riwayat.popLast() else { return }
        for (k, v) in a { x.air[k] = max(0, (x.air[k] ?? 0) - v) }; simpan(x)
    }
    /// Dari gambar gelas di halaman Jadwal: penuh, atau dikosongkan lagi
    static func isiPenuh(_ r: Reminder, _ now: Date) {
        var x = catatan(now); let id = r.id.uuidString.lowercased(), t = max(50, ml(r.message) ?? ml(r.title) ?? 250), a = x.air[id] ?? 0
        x.air[id] = a >= t ? 0 : t; x.riwayat = a >= t ? x.riwayat.filter { $0[id] == nil } : x.riwayat + [[id: t - a]]; simpan(x)
        (a >= t ? Bunyi.klik : .air).main()
    }

    // MARK: Misi hari ini

    struct Butir { var kunci: String; var judul: String; var menit: Int?; var jenis: String; var selesai: Bool }
    static func daftar(_ c: AppConfig, _ now: Date) -> [Butir] {
        let cat = catatan(now), s = Set(cat.selesai), k = AppCommand.keyFmt.string(from: now), wd = Calendar.current.component(.weekday, from: now), log = c.gymLogs.filter { $0.type == "workout" && $0.date == k }
        var o: [Butir] = []
        let air = Dictionary(uniqueKeysWithValues: gelas(c, now).map { ($0.id, $0) })
        func gymSelesai(_ id: String) -> Bool { s.contains("gym-" + id) || log.contains { $0.planId?.lowercased() == id } }
        for r in hariIni(c, now) {
            let id = r.id.uuidString.lowercased(), m = r.hour * 60 + r.minute
            if let g = air[id] { o.append(Butir(kunci: id, judul: "\(AppCommand.inti(r.title)) \(g.target) ml", menit: m, jenis: "minum", selesai: g.penuh)) }
            else if let p = r.gymPlan?.lowercased() { o.append(Butir(kunci: "gym-" + p, judul: AppCommand.inti(r.title), menit: m, jenis: "gym", selesai: gymSelesai(p))) }
            else { o.append(Butir(kunci: id, judul: AppCommand.inti(r.title), menit: m, jenis: "jadwal", selesai: s.contains(id))) }
        }
        for g in c.gymPlans where g.days.contains(wd) { let id = g.id.uuidString.lowercased()
            if !o.contains(where: { $0.kunci == "gym-" + id }) { o.append(Butir(kunci: "gym-" + id, judul: "Gym \(g.name)", menit: g.hour * 60 + g.minute, jenis: "gym", selesai: gymSelesai(id))) } }
        if c.prayer.enabled {
            let calc = PrayerCalculator(settings: c.prayer); var z = Calendar(identifier: .gregorian); z.timeZone = calc.timeZone
            for (n, d) in calc.times(for: now) where n != .terbit { o.append(Butir(kunci: "sholat-" + n.rawValue, judul: "Sholat \(n.rawValue)", menit: z.component(.hour, from: d) * 60 + z.component(.minute, from: d), jenis: "sholat", selesai: s.contains("sholat-" + n.rawValue))) }
        }
        o.sort { ($0.menit ?? 0) < ($1.menit ?? 0) }
        // tugas yang memang untuk hari ini: harian, atau tenggatnya sudah sampai
        for t in c.todos where t.daily || (!t.due.isEmpty && t.due.prefix(10) <= k[...] && (!t.done || t.due.hasPrefix(k))) {
            o.append(Butir(kunci: "tugas-" + t.id.uuidString.lowercased(), judul: t.title, menit: nil, jenis: "tugas", selesai: t.isDone(today: k))) }
        return o
    }
    static func tandai(_ kunci: String, _ v: Bool, _ now: Date) {
        var x = catatan(now); x.selesai.removeAll { $0 == kunci }; if v { x.selesai.append(kunci) }; simpan(x)
    }
    /// Alarm "r-<id>-<tanggal>" → misi yang bisa dicentang; nil kalau bukan jadwal hari ini atau sudah selesai
    static func kunciAlarm(_ id: String, _ c: AppConfig, _ now: Date) -> String? {
        guard let r = c.reminders.first(where: { id.lowercased().hasPrefix("r-\($0.id.uuidString.lowercased())") }) else { return nil }
        let k = r.gymPlan.map { "gym-" + $0.lowercased() } ?? r.id.uuidString.lowercased()
        return daftar(c, now).contains { $0.kunci == k && !$0.selesai } ? k : nil
    }
    static func beres(_ kunci: String, _ c: AppConfig, _ now: Date) {
        guard let b = daftar(c, now).first(where: { $0.kunci == kunci }), !b.selesai else { return }
        if b.jenis == "minum", let r = c.reminders.first(where: { $0.id.uuidString.lowercased() == kunci }) { isiPenuh(r, now) } else { tandai(kunci, true, now) }
    }
    static func hitung(_ d: [Butir]) -> (selesai: Int, semua: Int) { (d.filter(\.selesai).count, d.count) }

    /// Untuk layar bola
    static func layar(_ c: AppConfig, _ now: Date) -> [String: Any] {
        let g = gelas(c, now), d = daftar(c, now), n = hitung(d), m = kini(now)
        func beres(_ j: String) -> Bool { let x = d.filter { $0.jenis == j && ($0.menit ?? 0) <= m }; return !x.isEmpty && x.allSatisfy(\.selesai) }
        func tuntas(_ j: String) -> Bool { let x = d.filter { $0.jenis == j }; return !x.isEmpty && x.allSatisfy(\.selesai) }
        return ["selesai": n.selesai, "semua": n.semua, "aktif": aktif(g, m)?.id ?? "",
                "gelas": g.map { ["id": $0.id, "jam": AppCommand.pukul($0.menit / 60, $0.menit % 60), "menit": $0.menit, "target": $0.target, "isi": $0.isi] as [String: Any] },
                "daftar": d.map { ["k": $0.kunci, "judul": $0.judul, "jam": $0.menit.map { AppCommand.pukul($0 / 60, $0 % 60) } ?? "", "menit": $0.menit ?? -1, "jenis": $0.jenis, "ok": $0.selesai] as [String: Any] },
                "beres": ["jadwal": beres("jadwal"), "tugas": !c.todos.isEmpty && c.todos.allSatisfy { $0.isDone(today: AppCommand.keyFmt.string(from: now)) }, "sholat": beres("sholat"), "latihan": beres("gym")],
                // semuanya untuk hari ini selesai, termasuk yang jamnya belum lewat: ikonnya jadi emas
                "tuntas": ["tugas": !c.todos.isEmpty && c.todos.allSatisfy { $0.isDone(today: AppCommand.keyFmt.string(from: now)) }, "sholat": tuntas("sholat"), "latihan": tuntas("gym")]]
    }
}

extension AppCommand {
    static func kartuSelesai(_ judul: String, _ c: AppConfig, _ now: Date, tambah: Int = 1) -> Kartu {
        let n = Misi.hitung(Misi.daftar(c, now)), s = min(n.semua, n.selesai + tambah)
        return Kartu(judul: judul, sub: n.semua == 0 ? "Misi selesai" : s >= n.semua ? "Semua misi hari ini selesai" : "\(s) dari \(n.semua) misi hari ini", jenis: "selesai", baris: [["\(s)", "\(max(1, n.semua))", ""]])
    }
    private static func kartuGelas(_ c: AppConfig, _ now: Date) -> Kartu {
        let g = Misi.gelas(c, now), a = g.reduce(0) { $0 + min($1.isi, $1.target) }, b = g.reduce(0) { $0 + $1.target }
        func ribuan(_ n: Int) -> String { n < 1000 ? "\(n)" : "\(n / 1000)." + String(format: "%03d", n % 1000) }
        return Kartu(judul: "Minum air", sub: "\(ribuan(a)) dari \(ribuan(b)) ml hari ini", jenis: "gelas", baris: g.map { [pukul($0.menit / 60, $0.menit % 60), "\($0.isi) dari \($0.target) ml", ""] })
    }

    /// "sudah minum", "minum 150 ml", "jadwal minum", "sudah sholat isya", "gym selesai", "misi hari ini"
    static func perintahMisi(_ c: AppConfig, _ t: String, _ now: Date) -> Hasil? {
        guard !ada(t, "ingatkan|ingetin|ingatin|tambah|tambahkan|tambahin|ubah|ganti|geser|pindah|hapus|jadwalkan|matikan|nyalakan|buat|bikin|besok|lusa|kemarin|tiap|setiap|kenapa|kapan|gimana|bagaimana|beli|habiskan|bayar|dibeli|belanja") else { return nil }
        // ---- air minum
        if ada(t, "minum|diminum|air|gelas"), !ada(t, "obat|vitamin|jamu|kopi|teh|susu|suplemen|whey|makan|sholat|kolam|wudhu") {
            let g = Misi.gelas(c, now); let n = Misi.ml(t)
            if cocokPola(t, #"^(batal|batalkan|salah|nggak jadi|gak jadi|kurangi) .*minum|^(aku )?belum minum"#) {
                return Hasil("Oke, catatan minum yang terakhir aku batalkan.", lengkap: true, jawab: true, kartu: g.isEmpty ? nil : kartuGelas(c, now), efek: { Misi.batalMinum(now) })
            }
            let sudah = ada(t, "sudah|udah|barusan|habis|abis|selesai|catat|tadi|baru") || (n != nil && cocokPola(t, "^(aku |saya )?minum")) || ada(t, "segelas|setengah gelas")
            if sudah, ada(t, "minum|diminum|segelas|gelas"), !ada(t, "berapa|apa|belum") {
                guard !g.isEmpty else { return Hasil("Belum ada jadwal minum. Bilang: ingatkan minum air 300 ml jam 11.", jawab: true) }
                guard let a = Misi.aktif(g, Misi.kini(now)) else { return Hasil("Semua gelas hari ini sudah penuh.", lengkap: true, jawab: true, kartu: kartuGelas(c, now)) }
                let angka = grup(t, #"minum(?: air)?(?: putih)? (\d{2,4})$"#).flatMap { Int($0[1] ?? "") }
                let m = ada(t, "setengah gelas|setengah") ? a.target / 2 : n ?? angka
                let jadi = min(a.target, a.isi + (m ?? a.target))
                return Hasil(jadi >= a.target ? "Gelas jam \(pukul(a.menit / 60, a.menit % 60)) penuh, \(a.target) ml." : "Dicatat. Gelas jam \(pukul(a.menit / 60, a.menit % 60)) terisi \(jadi) dari \(a.target) ml.", lengkap: n != nil, jawab: true, kartu: kartuGelas(c, now), efek: { Misi.minum(c, m, now) })
            }
            if !g.isEmpty, cocokPola(t, #"^(lihat |tampilkan |buka )?(jadwal |target |catatan |progres )?(minum|air minum|minum air|gelas)( air| putih| hari ini| ku| nya)*$|(berapa|kurang).*minum|minum.*(berapa|kurang)"#) {
                let a = g.reduce(0) { $0 + min($1.isi, $1.target) }, b = g.reduce(0) { $0 + $1.target }
                return Hasil(a >= b ? "Minum hari ini sudah cukup, \(b) ml." : "Sudah minum \(a) dari \(b) ml, kurang \(b - a) ml.", jawab: true, kartu: kartuGelas(c, now))
            }
        }
        let d = Misi.daftar(c, now)
        if cocokPola(t, #"^(lihat |tampilkan |buka )?(daftar |cek )?(misi|mission|checklist|ceklis|cek list)( hari ini| aku| ku| harian| apa aja| apa saja)*$|^(aku |hari ini )*(sudah|udah) (ngapain|ngerjain apa|melakukan apa)"#) {
            guard !d.isEmpty else { return Hasil("Belum ada misi hari ini.", jawab: true) }
            let n = Misi.hitung(d); return Hasil("\(n.selesai) dari \(n.semua) misi hari ini selesai.", jawab: true, kartu: Kartu(judul: "Misi hari ini", sub: "\(n.selesai) dari \(n.semua) selesai", jenis: "misi", baris: d.map { [$0.judul, $0.menit.map { pukul($0 / 60, $0 % 60) } ?? "", $0.selesai ? "cek" : ""] }))
        }
        // ---- "sudah …" / "… selesai" / "belum …"
        guard !ada(t, "apa|berapa|belum ya|pengeluaran|budget|timer|alarm|stopwatch") else { return nil }
        let belum = cocokPola(t, #"^(aku |saya )?(ternyata )?belum |^(batal|batalkan) (centang|selesai) "#)
        guard belum || cocokPola(t, #"^(aku |saya |barusan |tadi )*(sudah|udah|selesai|abis|habis|barusan|centang|tandai|beres|kelar) .+"#) || cocokPola(t, #".+ (sudah |udah )?(selesai|beres|kelar|dilakukan|sudah|udah|kulakukan|dikerjakan)$"#) else { return nil }
        let q = kata(buang(t, #"(^|\s)(aku|saya|tadi|barusan|ternyata|sudah|udah|belum|abis|habis|selesai|beres|kelar|centang|tandai|batal|batalkan|dilakukan|kulakukan|dikerjakan|hari|ini|nya|jadwal|misi)(?=\s|$)"#))
        guard !q.isEmpty else { return nil }
        let m = Misi.kini(now), sm = d.filter { $0.jenis != "tugas" && $0.jenis != "minum" }, x0 = sm.filter { $0.selesai == belum }
        func dekat(_ y: [Misi.Butir]) -> Misi.Butir? { y.last { ($0.menit ?? 0) <= m + 20 } ?? (belum ? y.last : y.first) }
        var b: Misi.Butir?
        for x in [x0, sm] where b == nil {
            let sholat = q.contains { ["sholat", "salat", "shalat", "solat"].contains($0) }
            if let p = PrayerName.allCases.first(where: { n in n != .terbit && ada(t, n == .dzuhur ? "dzuhur|zuhur|dhuhur|duhur|lohor" : n == .isya ? "isya|isa" : n == .ashar ? "ashar|asar" : n == .maghrib ? "maghrib|magrib" : "subuh") }) { b = d.first { $0.kunci == "sholat-" + p.rawValue } }
            else if sholat { b = dekat(x.filter { $0.jenis == "sholat" }) }
            else if q.count == 1, ["gym", "latihan", "olahraga", "workout", "ngegym", "nge"].contains(q[0]) { b = dekat(x.filter { $0.jenis == "gym" }) }
            else {
                // semua kata yang disebut harus ada di judulnya
                let y = terbaik(x.filter { z in let w = kata(z.judul); return q.filter { a in w.contains { mirip(a, $0) } }.count * 2 > q.count }, q) { $0.judul }; b = dekat(y)
            }
        }
        guard let f = b else { return nil }
        if f.selesai != belum { return Hasil("\(f.judul) \(belum ? "memang belum dicentang" : "sudah dicentang").", lengkap: true, jawab: true, kartu: belum ? nil : kartuSelesai(f.judul, c, now, tambah: 0)) }
        if belum { return Hasil("Oke, centang \(f.judul) aku lepas.", lengkap: true, efek: { Misi.tandai(f.kunci, false, now) }) }
        return Hasil("Misi selesai, \(f.judul).", lengkap: q.count > 1, jawab: true, kartu: kartuSelesai(f.judul, c, now), efek: { Misi.tandai(f.kunci, true, now) })
    }
}
