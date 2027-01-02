import Foundation

// MARK: - Hari besar Islam, tanggal merah, hitung mundur, waktu puasa, dan cek semua isi Jagaku
// Dijawab dari data di Mac ini, tanpa internet.

enum HariPenting {
    struct Besar { let nama: String, pola: String, bulan: Int, hari: Int, ket: String }
    /// Urutan penting: "lebaran haji" harus dicocokkan sebelum "lebaran".
    static let besar: [Besar] = [
        Besar(nama: "Idul Adha", pola: #"idh?ul ?adh?h?a|ied?ul ?adh?h?a|lebaran (haji|kurban|qurban)|hari raya (kurban|qurban|haji)|(hari )?(kurban|qurban)"#, bulan: 12, hari: 10, ket: "Hari raya kurban"),
        Besar(nama: "Nuzulul Quran", pola: "nuzul\\w*( quran)?", bulan: 9, hari: 17, ket: "17 Ramadhan"),
        Besar(nama: "Sepuluh malam terakhir", pola: #"lail?ah?tul ?[qk]adh?a?r|malam [qk]adar|(10|sepuluh) malam terakhir|malam ganjil|itikaf|iktikaf"#, bulan: 9, hari: 21, ket: "Lailatul Qadar dicari di malam ganjil"),
        Besar(nama: "Ramadhan", pola: #"r[ao]ma?dh?l?[ao]n|bulan puasa|puasa wajib"#, bulan: 9, hari: 1, ket: "Awal puasa"),
        Besar(nama: "Idul Fitri", pola: #"idh?ul ?fitri|ied?ul ?fitri|lebaran|hari raya|(1 )?syaw+al"#, bulan: 10, hari: 1, ket: "1 Syawal"),
        Besar(nama: "Hari Arafah", pola: "arafah|arofah|wukuf", bulan: 12, hari: 9, ket: "Puasa Arafah"),
        Besar(nama: "Hari Tarwiyah", pola: "tarwiyah?", bulan: 12, hari: 8, ket: "Puasa Tarwiyah"),
        Besar(nama: "Hari Tasyrik", pola: "tasy?rik", bulan: 12, hari: 11, ket: "Tidak boleh berpuasa sampai 13 Dzulhijjah"),
        Besar(nama: "Tasu'a", pola: "tasua", bulan: 1, hari: 9, ket: "Puasa Tasu'a"),
        Besar(nama: "Asyura", pola: "asy?ura|asy?uro", bulan: 1, hari: 10, ket: "Puasa Asyura"),
        Besar(nama: "Tahun Baru Islam", pola: #"tahun baru (islam|hijriah|hijriyah)|(1 )?muharr?am|(1 )?suro"#, bulan: 1, hari: 1, ket: "1 Muharram"),
        Besar(nama: "Maulid Nabi", pola: #"m[au]+l[iu]d( nabi)?|kelahiran nabi"#, bulan: 3, hari: 12, ket: "12 Rabiul Awal"),
        Besar(nama: "Isra Mi'raj", pola: #"isr[ao]( ?m?i?[kq]?raj| mi ?[kq]?raj)?|mi[kq]?raj"#, bulan: 7, hari: 27, ket: "27 Rajab"),
        Besar(nama: "Nisfu Sya'ban", pola: #"nis[fp]u( sy?a?ban)?"#, bulan: 8, hari: 15, ket: "15 Sya'ban"),
    ]
    /// Awal bulan menurut pemerintah (SKB 3 Menteri 2027 dan Kalender Hijriah Indonesia Kemenag). Yang tidak ada di sini dihitung dengan kalender Umm al-Qura.
    static let awalResmi: [Int: [String]] = [7: ["2026-12-10", "2027-11-30"], 9: ["2027-02-08"], 10: ["2027-03-10"], 12: ["2027-05-08"], 1: ["2027-06-06"], 3: ["2027-08-04"]]
    static let awalBulanResmi: [(bulan: Int, tgl: Date)] = awalResmi.flatMap { b, t in t.map { (bulan: b, tgl: tgl($0)) } }.sorted { $0.tgl < $1.tgl }
    /// Libur nasional dan cuti bersama (SKB 3 Menteri, 15 September 2026). c = cuti bersama
    static let libur: [(tgl: String, nama: String, pola: String, c: Bool)] = [
        ("2027-01-01", "Tahun Baru 2027", "tahun baru( masehi)?", false), ("2027-01-05", "Isra Mi'raj 1448 H", "", false), ("2027-02-05", "Cuti bersama Imlek", "", true), ("2027-02-06", "Imlek 2578", "imlek|sincia|tahun baru (cina|china|tionghoa)", false),
        ("2027-03-08", "Nyepi", "nyepi", false), ("2027-03-09", "Cuti bersama Idul Fitri", "", true), ("2027-03-10", "Idul Fitri 1448 H", "", false), ("2027-03-11", "Idul Fitri 1448 H hari kedua", "", false),
        ("2027-03-12", "Cuti bersama Idul Fitri", "", true), ("2027-03-15", "Cuti bersama Idul Fitri", "", true), ("2027-03-25", "Cuti bersama Wafat Yesus Kristus", "", true), ("2027-03-26", "Wafat Yesus Kristus", "jumat agung|wafat (yesus|isa)\\w*", false),
        ("2027-03-28", "Paskah", "paskah", false), ("2027-05-01", "Hari Buruh", "hari buruh|may day", false), ("2027-05-06", "Kenaikan Yesus Kristus", "kenaikan (yesus|isa)\\w*", false), ("2027-05-17", "Idul Adha 1448 H", "", false),
        ("2027-05-18", "Cuti bersama Idul Adha", "", true), ("2027-05-19", "Cuti bersama Waisak", "", true), ("2027-05-20", "Waisak 2571", "waisak|waisyak", false), ("2027-06-01", "Hari Lahir Pancasila", "(hari )?(lahir )?pancasila", false),
        ("2027-06-06", "Tahun Baru Islam 1449 H", "", false), ("2027-08-15", "Maulid Nabi", "", false), ("2027-08-17", "Hari Kemerdekaan", "kemerdekaan|17 agustus|tujuh belasan|agustusan", false),
        ("2027-12-24", "Cuti bersama Natal", "", true), ("2027-12-25", "Natal", "natal|natalan", false), ("2027-12-26", "Isra Mi'raj 1449 H", "", false),
    ]

    static func tgl(_ s: String) -> Date { AppCommand.keyFmt.date(from: s).map { Calendar.current.startOfDay(for: $0) } ?? .distantPast }
    static func sisa(_ d: Date, _ now: Date) -> Int { let c = Calendar.current; return c.dateComponents([.day], from: c.startOfDay(for: now), to: c.startOfDay(for: d)).day ?? 0 }
    static func lagi(_ n: Int) -> String { n == 0 ? "Hari ini" : n == 1 ? "Besok" : "\(n) hari lagi" }
    static func tulis(_ d: Date, _ now: Date, hari: Bool = true) -> String {
        let c = Calendar.current.dateComponents([.weekday, .day, .month, .year], from: d)
        return (hari ? AppCommand.namaHari(c.weekday!) + ", " : "") + "\(c.day!) \(AppCommand.nBulan[c.month! - 1].capitalized)" + (c.year! == Calendar.current.component(.year, from: now) ? "" : " \(c.year!)")
    }

    /// Tanggal berikutnya untuk satu hari di bulan Hijriah, termasuk hari ini. resmi = mengikuti tanggal pemerintah
    static func berikut(_ bulan: Int, _ hari: Int, _ now: Date, _ off: Int) -> (tgl: Date, tahun: Int, resmi: Bool)? {
        let cal = Calendar.current, awal = cal.startOfDay(for: now)
        let r = (awalResmi[bulan] ?? []).compactMap { cal.date(byAdding: .day, value: hari - 1, to: tgl($0)) }
        var hitung: Date?
        for n in 0..<400 {
            let d = cal.date(byAdding: .day, value: n, to: awal)!, h = Hijri.components(for: d, offset: off)
            if h.month == bulan, h.day == hari, !r.contains(where: { abs(sisa($0, d)) <= 3 }) { hitung = d; break }   // selisih sehari dua hari: pakai yang resmi
        }
        let p = r.filter { $0 >= awal }.min()
        guard let d = [p, hitung].compactMap({ $0 }).min() else { return nil }
        let tengah = cal.date(byAdding: .day, value: 15 - hari, to: d)!
        return (d, Hijri.components(for: tengah, offset: off).year, d == p)
    }
    /// Hari ke berapa Ramadhan; nil kalau bukan bulan puasa
    static func hariRamadhan(_ now: Date, _ off: Int) -> Int? {
        let cal = Calendar.current, awal = cal.startOfDay(for: now)
        for s in awalResmi[9] ?? [] { let m = tgl(s); if let a = (awalResmi[10] ?? []).map(tgl).filter({ $0 > m }).min(), m <= awal, awal < a { return sisa(awal, m) + 1 } }
        let h = Hijri.components(for: awal, offset: off)
        return h.month == 9 && !(awalResmi[9] ?? []).contains { abs(sisa(tgl($0), awal)) < 40 } ? h.day : nil
    }

    struct Waktu { var imsak: String, subuh: String, terbit: String, dhuha: String, dzuhur: String, buka: String, isya: String, malam3: String }
    static func waktu(_ c: AppConfig, _ d: Date) -> Waktu? {
        let k = PrayerCalculator(settings: c.prayer); var z = Calendar(identifier: .gregorian); z.timeZone = k.timeZone
        let w = Dictionary(uniqueKeysWithValues: k.times(for: d)), b = Dictionary(uniqueKeysWithValues: k.times(for: z.date(byAdding: .day, value: 1, to: d)!))
        guard let s = w[.subuh], let t = w[.terbit], let z1 = w[.dzuhur], let m = w[.maghrib], let i = w[.isya], let s2 = b[.subuh] else { return nil }
        func j(_ x: Date) -> String { AppCommand.pukul(z.component(.hour, from: x), z.component(.minute, from: x)) }
        return Waktu(imsak: j(s.addingTimeInterval(-600)), subuh: j(s), terbit: j(t), dhuha: "\(j(t.addingTimeInterval(1200))) sampai \(j(z1.addingTimeInterval(-900)))", dzuhur: j(z1), buka: j(m), isya: j(i), malam3: j(m.addingTimeInterval(s2.timeIntervalSince(m) * 2 / 3)))
    }
    /// Arah kiblat dalam derajat dari utara, searah jarum jam
    static func kiblat(_ p: PrayerSettings) -> Double {
        let r = Double.pi / 180, a = p.latitude * r, b = 21.4225 * r, l = (39.8262 - p.longitude) * r
        let x = atan2(sin(l), cos(a) * tan(b) - sin(a) * cos(l)) / r; return x < 0 ? x + 360 : x
    }
    static func mata(_ d: Double) -> String { ["utara", "timur laut", "timur", "tenggara", "selatan", "barat daya", "barat", "barat laut"][Int((d / 45).rounded()) % 8] }
}

extension AppCommand {
    private static let isbat = "Perkiraan, resminya menunggu sidang isbat"

    static func kartuRamadhan(_ c: AppConfig, _ now: Date) -> Kartu? {
        typealias H = HariPenting
        let off = c.prayer.hijriOffset, cal = Calendar.current
        if let n = H.hariRamadhan(now, off), let w = H.waktu(c, now) {
            let f = H.berikut(10, 1, now, off)
            return Kartu(judul: "Ramadhan hari ke-\(n)", sub: f.map { "Idul Fitri \(H.lagi(H.sisa($0.tgl, now)).lowercased()), \(H.tulis($0.tgl, now))" } ?? "", jenis: "harga", baris: [["Imsak", w.imsak, ""], ["Subuh", w.subuh, ""], ["Buka puasa", w.buka, "on"], ["Isya dan tarawih", w.isya, ""], ["Sepertiga malam terakhir", w.malam3, ""]])
        }
        guard let r = H.berikut(9, 1, now, off) else { return nil }
        let malam = cal.date(byAdding: .day, value: -1, to: r.tgl)!, f = H.berikut(10, 1, r.tgl, off)
        var b = [["Tarawih pertama", "\(namaHari(cal.component(.weekday, from: malam))) malam, \(H.tulis(malam, now, hari: false))", ""], ["Puasa pertama", H.tulis(r.tgl, now), "on"]]
        if let w = H.waktu(c, r.tgl) { b.append(["Imsak dan buka hari pertama, \(c.prayer.city)", "\(w.imsak) dan \(w.buka)", ""]) }
        for (n, h) in [("Nuzulul Quran", 17), ("Mulai sepuluh malam terakhir", 21)] { b.append([n, H.tulis(cal.date(byAdding: .day, value: h - 1, to: r.tgl)!, now), ""]) }
        if let f = f { b.append(["Idul Fitri", H.tulis(f.tgl, now), ""]) }
        if cal.component(.year, from: r.tgl) == 2027 { b.append(["Idul Fitri versi Muhammadiyah", "Selasa, 9 Maret", ""]) }
        b.append([isbat, "", ""])
        return Kartu(judul: H.lagi(H.sisa(r.tgl, now)), sub: "Ramadhan \(r.tahun) H, \(H.tulis(r.tgl, now))", jenis: "harga", baris: b)
    }
    /// Semua hari besar Islam setahun ke depan, yang terdekat dulu
    static func kartuHariBesar(_ c: AppConfig, _ now: Date) -> Kartu {
        typealias H = HariPenting
        let b = H.besar.compactMap { x in H.berikut(x.bulan, x.hari, now, c.prayer.hijriOffset).map { (x, $0.tgl) } }.sorted { $0.1 < $1.1 }
        return Kartu(judul: "Hari besar Islam", sub: isbat, jenis: "harga", baris: b.enumerated().map { i, x in [x.0.nama, "\(H.tulis(x.1, now)), \(H.lagi(H.sisa(x.1, now)).lowercased())", i == 0 ? "on" : ""] })
    }
    static func kartuLibur(_ now: Date, bulan b: Date? = nil) -> Kartu {
        typealias H = HariPenting
        let awal = Calendar.current.startOfDay(for: now)
        let x = H.libur.filter { l in b.map { Calendar.current.isDate(H.tgl(l.tgl), equalTo: $0, toGranularity: .month) } ?? (H.tgl(l.tgl) >= awal) }
        let sub = b.map { Calendar.current.component(.month, from: $0) }.map { nBulan[$0 - 1].capitalized } ?? "Yang terdekat, menurut pemerintah"
        return Kartu(judul: "Tanggal merah", sub: x.isEmpty ? (b == nil ? "Daftar resmi di Jagaku baru sampai akhir 2027" : "\(sub) tidak ada") : sub, jenis: "harga", baris: x.prefix(14).enumerated().map { i, l in [l.nama, H.tulis(H.tgl(l.tgl), now) + (b == nil && i == 0 ? ", \(H.lagi(H.sisa(H.tgl(l.tgl), now)).lowercased())" : ""), l.c ? "" : "on"] })
    }

    /// Posisi terakhir di Al-Quran: surah, ayat, juz
    static func posisiQuran() -> (surah: String, ayat: Int, juz: Int)? {
        let p = Mushaf.posisi; guard p > 0, let s = Mushaf.surah.last(where: { $0.ayat <= p }) else { return nil }
        return (s.nama, p - s.ayat + 1, max(1, Mushaf.juz.filter { $0 <= p }.count))
    }

    /// Satu kartu berisi keadaan semua bagian Jagaku
    static func cekSemua(_ c: AppConfig, _ now: Date) -> Hasil {
        typealias H = HariPenting
        let k = keyFmt.string(from: now), ym = String(Anggaran.tgl(now).prefix(7)), wd = Calendar.current.component(.weekday, from: now), kini = Calendar.current.component(.hour, from: now) * 60 + Calendar.current.component(.minute, from: now)
        var b: [[String]] = []
        func t(_ n: String, _ v: String, _ on: Bool = false) { if !v.isEmpty { b.append([n, v, on ? "on" : ""]) } }
        let j = isiHari(c, now).first { $0.0 > kini }
        t("Jadwal berikutnya", j.map { "\($0.1) \(pukul($0.0 / 60, $0.0 % 60))" } ?? "hari ini selesai semua")
        if let s = sholatBerikut?() { let x = Calendar.current.dateComponents([.hour, .minute], from: s.date); t("Sholat berikutnya", "\(s.name) \(pukul(x.hour!, x.minute!))") }
        let m = Misi.hitung(Misi.daftar(c, now)); if m.semua > 0 { t("Misi hari ini", "\(m.selesai) dari \(m.semua) selesai") }
        let g = Misi.gelas(c, now); if !g.isEmpty { t("Minum air", "\(g.reduce(0) { $0 + min($1.isi, $1.target) }) dari \(g.reduce(0) { $0 + $1.target }) ml") }
        let n = c.todos.filter { !$0.isDone(today: k) }.count; t("Tugas", n == 0 ? "beres semua" : "\(n) belum selesai", n > 0)
        let p = tenggat(c, now); if !p.isEmpty { t("PR dan ujian", "\(p.count) belum selesai", true) }
        t("Gym hari ini", c.gymPlans.filter { $0.days.contains(wd) }.map { "\($0.name) \(pukul($0.hour, $0.minute))" }.joined(separator: ", ").isEmpty ? "libur" : c.gymPlans.filter { $0.days.contains(wd) }.map { "\($0.name) \(pukul($0.hour, $0.minute))" }.joined(separator: ", "))
        let bd = BodyCalc(profile: c.body, logs: c.gymLogs); if bd.w > 0 { t("Berat badan", "\(angkaId(bd.w)) kg") }
        if let u = c.budget {
            t("Keluar bulan ini", Anggaran.rp(u.keluar(ym).values.reduce(0, +)))
            if let l = u.lists.min(by: { Anggaran.tanggal($0, now: now) < Anggaran.tanggal($1, now: now) }) { t("Belanja berikutnya", "\(l.name), \(sebutHari(Anggaran.tanggal(l, now: now), now: now))") }
        }
        if let s = Cuaca.tersimpan(c.prayer), let r = Cuaca.ringkas(s, now) { t("Cuaca \(s.kota)", "\(r.ket.lowercased()), \(r.min) sampai \(r.max) derajat") }
        if let q = posisiQuran() { t("Quran terakhir", "\(q.surah) ayat \(q.ayat), juz \(q.juz)") }
        if let z = isiAplikasi?("tasbih", now) { t("Dzikir hari ini", z.judul) }
        if let d = H.hariRamadhan(now, c.prayer.hijriOffset) { t("Ramadhan", "hari ke-\(d)") } else if let r = H.berikut(9, 1, now, c.prayer.hijriOffset) { t("Ramadhan", "\(H.lagi(H.sisa(r.tgl, now)).lowercased()), \(H.tulis(r.tgl, now, hari: false))") }
        if let l = H.libur.first(where: { !$0.c && H.tgl($0.tgl) >= Calendar.current.startOfDay(for: now) }) { t("Tanggal merah berikutnya", "\(l.nama), \(H.tulis(H.tgl(l.tgl), now, hari: false))") }
        if !RakBuku.shared.buku.isEmpty { t("Rak buku", "\(RakBuku.shared.buku.count) buku") }
        if let a = isiAplikasi?("akun", now) { t("Akun dan sinkron", a.sub) }
        var h = kartu(Kartu(judul: "Isi Jagaku", sub: "\(namaTgl(now, now).sub), \(Hijri.text(for: now, offset: c.prayer.hijriOffset))", jenis: "harga", baris: b))
        h.susul = [kartuAgenda(c, now, now), kartuTugas(c, now), kalender(c, now, now), kartuHariBesar(c, now)]
        h.lengkap = false
        return h
    }

    static func perintahPenting(_ c: AppConfig, _ t0: String, _ now: Date) -> Hasil? {
        typealias H = HariPenting
        let t = dasarTanya(t0).replacingOccurrences(of: "'", with: "").replacingOccurrences(of: "’", with: ""), off = c.prayer.hijriOffset, cal = Calendar.current
        let jamBuka = cocokPola(t, "^buka puasa .*(jam|pukul|kapan|berapa)")   // "buka" di sini bukan perintah membuka halaman
        if (cocokPola(t, kataPerintah) && !jamBuka) || ada(t, "ingatkan|ingetin|ingatin|jadwalkan|catat|website|web|youtube|google|konten|caption|instagram") { return nil }

        // ---- Cek semua isi Jagaku ----
        if cocokPola(t, #"^(baca|bacakan|cek|ngecek|mengecek|periksa|lihat|tampilkan|sebutkan|jelaskan|rangkum|ringkas|laporkan|status|kondisi|keadaan)( aku)?( (isi|semua|semuanya|seluruh|seluruhnya|yang ada|di|dari|aplikasi|data|menu))*( (jagaku|jaga|aplikasi|jagaku ini))?( (sekarang|hari ini))?$"#),
           ada(t, "semua|semuanya|seluruh|seluruhnya|jagaku|aplikasi|isi"), !cocokPola(t, "(semua |seluruh )?menu$") { return cekSemua(c, now) }

        if cocokPola(t, "^(cek|lihat|tampilkan|sebutkan|bacakan|apa) (semua|seluruh) (tugas|todo)$") { return kartu(kartuTugas(c, now)) }

        // yang butuh penjelasan, doa, atau soal uang tidak dijawab dengan tanggal
        if ada(t, "doa|niat|hadis|hadist|hadits|hukum|cara|caranya|kenapa|mengapa|tips|keutamaan|amalan|menu|baju|kue|belanja|budget|uang|beli|tiket|harga|sudah|udah|batal|boleh|apakah boleh|thr|resep") { return nil }
        let soal = ada(t, "kapan|berapa|tanggal|apa|apa aja|apa saja|cek|lihat|tampilkan|tampilin|info|jadwal|hitung mundur|masih lama|sebutkan|hari apa|daftar|libur") || t.split(separator: " ").count <= 3
        let d = hari(t, now: now)?.tgl ?? now, kata0 = sebutHari(d, now: now)

        // ---- Waktu puasa dan malam ----
        if ada(t, "imsak|imsakiyah|imsakiah|sahur|saur|berbuka|buka puasa|bukber|tahajud|tahajjud|sepertiga malam|dhuha|duha|syuruq|terbenam|terbit|kiblat"), soal, t != "buka puasa" {
            if ada(t, "kiblat") { let k = H.kiblat(c.prayer); return kartu(Kartu(judul: "\(Int(k.rounded()))°", sub: "Arah kiblat dari \(c.prayer.city), ke \(H.mata(k)), dihitung dari utara searah jarum jam")) }
            guard let w = H.waktu(c, d) else { return nil }
            if ada(t, "jadwal|imsakiyah|imsakiah") {
                return kartu(Kartu(judul: "Imsak dan buka", sub: "\(c.prayer.city), seminggu", jenis: "harga", baris: (0..<7).compactMap { n in let x = cal.date(byAdding: .day, value: n, to: d)!; return H.waktu(c, x).map { [sebutHari(x, now: now), "imsak \($0.imsak), buka \($0.buka)", n == 0 ? "on" : ""] } }))
            }
            if ada(t, "berbuka|buka puasa|bukber|terbenam") { return kartu(Kartu(judul: w.buka, sub: "\(ada(t, "terbenam") ? "Maghrib" : "Buka puasa") \(kata0), \(c.prayer.city)")) }
            if ada(t, "tahajud|tahajjud|sepertiga malam") { return kartu(Kartu(judul: w.malam3, sub: "Mulai sepertiga malam terakhir, sampai subuh")) }
            if ada(t, "dhuha|duha") { return kartu(Kartu(judul: w.dhuha, sub: "Waktu dhuha \(kata0), \(c.prayer.city)")) }
            if ada(t, "terbit|syuruq") { return kartu(Kartu(judul: w.terbit, sub: "Matahari terbit \(kata0), \(c.prayer.city)")) }
            return kartu(Kartu(judul: w.imsak, sub: "Imsak \(kata0), subuh \(w.subuh)", jenis: "harga", baris: [["Imsak", w.imsak, "on"], ["Subuh", w.subuh, ""], ["Buka puasa", w.buka, ""]]))
        }

        // ---- Hari besar dan tanggal merah ----
        if soal, ada(t, "hari besar( islam)?|hari penting( islam)?|hari raya islam|kalender (islam|hijriah|hijriyah)") { return kartu(kartuHariBesar(c, now)) }
        if soal, ada(t, "tanggal merah|hari libur|libur nasional|cuti bersama|long weekend|libur"), !ada(t, "gym|latihan|kerja|sekolah") {
            if let h = hari(t, now: now) {
                let x = H.libur.first { $0.tgl == keyFmt.string(from: h.tgl) }, m = cal.component(.weekday, from: h.tgl) == 1
                return kartu(Kartu(judul: x?.nama ?? (m ? "Hari Minggu" : "Bukan tanggal merah"), sub: H.tulis(h.tgl, now)))
            }
            var x = kartu(kartuLibur(now, bulan: bulan(t, now))); x.lengkap = false; return x
        }
        var puasa = cocokPola(t, #"^((kapan|berapa (hari|lama) lagi)( mulai| awal)? puasa|(awal |mulai )?puasa( mulai)? (kapan|berapa hari lagi|masih lama)( lagi)?)$"#)
        if let x = puasa ? H.besar.first(where: { $0.nama == "Ramadhan" }) : H.besar.first(where: { ada(t, $0.pola) }), soal {
            puasa = puasa || cocokPola(t, "(lebaran|hari raya|tahun baru|idul)$")   // mungkin masih berlanjut: "lebaran … haji"
            if x.nama == "Ramadhan", let k = kartuRamadhan(c, now) { var h = kartu(k); h.lengkap = !puasa; return h }
            guard let r = H.berikut(x.bulan, x.hari, now, off) else { return nil }
            var b = [[x.ket, "\(r.tahun) H", ""]]
            if x.nama == "Idul Fitri", cal.component(.year, from: r.tgl) == 2027 { b.append(["Versi Muhammadiyah", "Selasa, 9 Maret", ""]) }
            for l in H.libur where l.c && ["Idul Fitri", "Idul Adha"].contains(x.nama) && l.nama.hasSuffix(x.nama) && abs(H.sisa(H.tgl(l.tgl), r.tgl)) < 10 { b.append(["Cuti bersama", H.tulis(H.tgl(l.tgl), now), ""]) }
            if let f = ["Idul Adha": 9, "Asyura": 9][x.nama], let q = H.berikut(x.bulan, f, now, off), q.tgl < r.tgl { b.append([x.nama == "Asyura" ? "Puasa Tasu'a" : "Puasa Arafah", H.tulis(q.tgl, now), ""]) }
            b.append([r.resmi && ![9, 10, 12].contains(x.bulan) ? "Menurut kalender pemerintah" : isbat, "", ""])
            var h = kartu(Kartu(judul: H.lagi(H.sisa(r.tgl, now)), sub: "\(x.nama), \(H.tulis(r.tgl, now))", jenis: "harga", baris: b)); h.lengkap = !puasa; return h
        }
        if soal, let l = H.libur.first(where: { !$0.pola.isEmpty && ada(t, $0.pola) && H.tgl($0.tgl) >= cal.startOfDay(for: now) }) {
            return kartu(Kartu(judul: H.lagi(H.sisa(H.tgl(l.tgl), now)), sub: "\(l.nama), \(H.tulis(H.tgl(l.tgl), now))"))
        }

        if soal, ada(t, "tahun baru( masehi| 20\\d\\d)?"), let x = cal.nextDate(after: now, matching: DateComponents(month: 1, day: 1), matchingPolicy: .nextTime) {
            return kartu(Kartu(judul: H.lagi(H.sisa(x, now)), sub: "Tahun baru, \(H.tulis(x, now))"))
        }

        // ---- Hitung mundur ke jadwal, tugas, atau ujian ----
        if cocokPola(t, #"(berapa (hari|lama|minggu) lagi|tinggal berapa (hari|lama)|hitung mundur|masih berapa (hari|lama))"#), !ada(t, "timer|alarm|stopwatch|fokus|sholat|subuh|dzuhur|ashar|maghrib|isya") {
            let q = kata(buang(t, #"(^|\s)(berapa|hari|lama|minggu|lagi|tinggal|hitung|mundur|masih|sampai|menuju|ke|mulai)(?=\s|$)"#)); guard !q.isEmpty else { return nil }
            let awal = cal.startOfDay(for: now)
            let a = terbaik(c.reminders.filter { r in r.enabled && (r.date.map { H.tgl($0) >= awal } ?? true) }, q) { $0.title }.compactMap { r -> (String, Date)? in
                if let s = r.date { return (inti(r.title), H.tgl(s)) }; let j = jarak(r, now); return j < 9e8 ? (inti(r.title), now.addingTimeInterval(j)) : nil }
            let u = terbaik(c.homework.filter { !$0.done && !$0.due.isEmpty && H.tgl($0.due) >= awal }, q) { $0.subject + " " + $0.title }.map { ("\($0.subject), \($0.title)", H.tgl($0.due)) }
            let g = terbaik(c.todos.filter { !$0.done && H.tgl(String($0.due.prefix(10))) >= awal }, q) { $0.title }.map { ($0.title, H.tgl(String($0.due.prefix(10)))) }
            if let x = (a + u + g).min(by: { $0.1 < $1.1 }) { return kartu(Kartu(judul: H.lagi(H.sisa(x.1, now)), sub: "\(x.0), \(H.tulis(x.1, now))")) }
            return nil
        }

        // ---- Bacaan Quran, buku, akun ----
        if ada(t, "quran|ngaji|mengaji|mushaf"), ada(t, "sampai mana|sampe mana|ayat berapa|terakhir|juz berapa|halaman berapa|surah apa|surat apa|progres|mana"), !cocokPola(t, "^(lanjut|baca|buka)") {
            guard let q = posisiQuran() else { return kartu(Kartu(judul: "Belum ada tanda", sub: "Buka Quran, lalu tandai bacaanmu")) }
            return kartu(Kartu(judul: "\(q.surah) ayat \(q.ayat)", sub: "Bacaan Quran terakhir, juz \(q.juz)"))
        }
        if cocokPola(t, #"(buku|kitab|rak)"#), ada(t, "apa|apa aja|apa saja|berapa|daftar|isi|terakhir"), !cocokPola(t, "^(buka|baca|lanjut)"), t.split(separator: " ").count <= 7 {
            let r = RakBuku.shared.buku.sorted { $0.dibuka > $1.dibuka }
            return kartu(Kartu(judul: "Rak buku", sub: r.isEmpty ? "Masih kosong" : "\(r.count) buku", jenis: "harga", baris: r.prefix(12).enumerated().map { i, x in [x.judul, "halaman \(x.ke + 1) dari \(x.halaman)", i == 0 && x.dibuka > 0 ? "on" : ""] }))
        }
        if ada(t, "hp|handphone|ponsel|hape|android"), ada(t, "baterai|batere|status|tersambung|nyambung|terhubung|cek|info|rekaman|video"), !cocokPola(t, "^(buka|rekam|merekam|kunci|tutup|mulai) "), t.split(separator: " ").count <= 7 {
            let p = PusatHP.shared
            if ada(t, "rekaman|video") { return kartu(Kartu(judul: "Rekaman HP", sub: p.rekaman.isEmpty ? "Belum ada" : "\(p.rekaman.count) rekaman di Mac", jenis: "harga", baris: p.rekaman.prefix(12).map { [$0.deletingPathExtension().lastPathComponent, "", ""] })) }
            guard let a = p.alat, a.status == .siap else { return kartu(Kartu(judul: "Belum tersambung", sub: "HP Android")) }
            return kartu(Kartu(judul: a.baterai > 0 ? "\(a.baterai)%" : a.nama, sub: "\(a.nama) tersambung lewat \(a.wifi ? "WiFi" : "kabel")"))
        }
        if ada(t, "perangkat|device"), soal, let a = isiAplikasi?("perangkat", now) { return kartu(a) }
        if cocokPola(t, #"^(cek |status |info )?(akun|sinkron|sinkronisasi|koneksi|internet|versi( aplikasi| jagaku)?)( aman| status| gimana| bagaimana| apa| berapa)*$"#), let a = isiAplikasi?("akun", now) { return kartu(a) }
        return nil
    }

    /// Untuk Claude: tanggal penting, supaya pertanyaan bebas tentang hari besar dijawab dengan tanggal yang sama
    static func bekalPenting(_ c: AppConfig, _ now: Date) -> String {
        typealias H = HariPenting
        var o = ["HARI BESAR ISLAM BERIKUTNYA (perkiraan, resminya sidang isbat): " + kartuHariBesar(c, now).baris.map { "\($0[0]) \($0[1])" }.joined(separator: " | ")]
        o.append("TANGGAL MERAH: " + kartuLibur(now).baris.map { "\($0[0]) \($0[1])" }.joined(separator: " | "))
        if let w = H.waktu(c, now) { o.append("HARI INI: imsak \(w.imsak), subuh \(w.subuh), terbit \(w.terbit), dhuha \(w.dhuha), maghrib/buka \(w.buka), sepertiga malam terakhir \(w.malam3). Arah kiblat \(Int(H.kiblat(c.prayer).rounded())) derajat dari utara.") }
        if let q = posisiQuran() { o.append("QURAN TERAKHIR DIBACA: \(q.surah) ayat \(q.ayat), juz \(q.juz)") }
        if !RakBuku.shared.buku.isEmpty { o.append("RAK BUKU: " + RakBuku.shared.buku.prefix(20).map { "\($0.judul) (halaman \($0.ke + 1) dari \($0.halaman))" }.joined(separator: " | ")) }
        let m = Misi.daftar(c, now); if !m.isEmpty { o.append("MISI HARI INI: " + m.prefix(40).map { $0.judul + ($0.selesai ? " selesai" : " belum") }.joined(separator: " | ")) }
        return String(o.joined(separator: "\n").prefix(5000))
    }
}
