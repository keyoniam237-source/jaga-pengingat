import Foundation

// MARK: - Isi layar "Semua menu": sapaan, tanggal Hijriah, kalender, agenda, tugas, tenggat, dan hadis
// Sumbernya sama dengan yang digambar di layar itu, jadi jawabannya selalu sama dengan yang terlihat.

extension AppCommand {
    /// Agenda lengkap (pengingat, sholat, puasa, pelajaran) dari aplikasi yang sedang berjalan
    static var agendaLayar: ((Date) -> [AgendaItem])?
    static var sholatBerikut: (() -> (name: String, date: Date)?)?

    private static func jamnya(_ d: Date) -> String { let x = Calendar.current.dateComponents([.hour, .minute], from: d); return pukul(x.hour!, x.minute!) }
    static func isiAgenda(_ c: AppConfig, _ d: Date) -> [(jam: Date, judul: String)] {
        if let a = agendaLayar { return a(d).sorted { $0.date < $1.date }.map { ($0.date, inti($0.title)) } }
        let awal = Calendar.current.startOfDay(for: d)
        return isiHari(c, d).map { (awal.addingTimeInterval(Double($0.0 * 60)), $0.1) }
    }
    static func tenggat(_ c: AppConfig, _ now: Date) -> [Homework] {
        c.homework.filter { !$0.done && !$0.due.isEmpty && $0.due >= keyFmt.string(from: now) && UserType.allows($0, in: c.schools) }.sorted { $0.due < $1.due }
    }

    // MARK: Kartu

    static func kartuAgenda(_ c: AppConfig, _ d: Date, _ now: Date) -> Kartu {
        let x = isiAgenda(c, d), hariIni = Calendar.current.isDate(d, inSameDayAs: now), n = namaTgl(d, now), next = hariIni ? x.firstIndex { $0.jam > now } : nil
        // layar cukup untuk 16 baris; kalau lebih, mulai dari yang terdekat
        let mulai = x.count > 16 ? min(max(0, (next ?? (hariIni ? x.count : 0)) - 2), x.count - 16) : 0
        return Kartu(judul: "Agenda " + (n.judul == "Hari ini" || n.judul == "Besok" ? n.judul.lowercased() : n.judul), sub: "\(n.sub), " + (x.isEmpty ? "tidak ada agenda" : "\(x.count) kegiatan"), jenis: "waktu",
                     baris: x.enumerated().dropFirst(mulai).prefix(16).map { i, a in [a.judul, jamnya(a.jam), i == next ? "on" : hariIni && a.jam <= now ? "cek" : ""] })
    }
    static func kartuTugas(_ c: AppConfig, _ now: Date) -> Kartu {
        let k = keyFmt.string(from: now), done = c.todos.filter { $0.isDone(today: k) }.count
        let x = c.todos.sorted { ($0.isDone(today: k) ? 1 : 0, $0.important ? 0 : 1) < ($1.isDone(today: k) ? 1 : 0, $1.important ? 0 : 1) }
        return Kartu(judul: "Tugas", sub: x.isEmpty ? "Belum ada tugas" : "\(x.count - done) belum selesai, \(done) dari \(x.count) selesai", jenis: "harga", baris: x.prefix(14).map { a in
            [a.title, keyFmt.date(from: String(a.due.prefix(10))).map { sebutHari($0, now: now) } ?? "", a.isDone(today: k) ? "cek" : a.important ? "on" : ""] })
    }
    static func kartuTenggat(_ c: AppConfig, _ now: Date) -> Kartu? {
        let x = tenggat(c, now); guard !x.isEmpty else { return nil }
        return Kartu(judul: "Tenggat terdekat", sub: "\(x.count) PR dan ujian", jenis: "harga", baris: x.prefix(10).map { [[$0.subject, $0.title].filter { !$0.isEmpty }.joined(separator: ", "), keyFmt.date(from: $0.due).map { sebutHari($0, now: now) } ?? "", ""] })
    }

    /// Yang ditandai di kalender pada satu tanggal, di luar kegiatan yang berulang tiap minggu
    static func tandaTanggal(_ c: AppConfig, _ d: Date) -> [String] {
        let k = keyFmt.string(from: d)
        return c.reminders.filter { $0.enabled && $0.date == k }.sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }.map { "\(inti($0.title)) \(pukul($0.hour, $0.minute))" }
            + c.todos.filter { !$0.done && $0.due.hasPrefix(k) }.map { "Tugas: \($0.title)" }
            + c.homework.filter { !$0.done && $0.due == k && UserType.allows($0, in: c.schools) }.map { ($0.kind == "ujian" ? "Ujian: " : "Tenggat: ") + [$0.subject, $0.title].filter { !$0.isEmpty }.joined(separator: ", ") }
    }
    static func kalender(_ c: AppConfig, _ bulan: Date, _ now: Date) -> Kartu {
        let cal = Calendar.current, ini = cal.isDate(bulan, equalTo: now, toGranularity: .month), awal = cal.date(from: cal.dateComponents([.year, .month], from: bulan))!
        let n = cal.range(of: .day, in: .month, for: awal)!.count, m = cal.dateComponents([.year, .month], from: awal), off = c.prayer.hijriOffset
        let akhir = cal.date(byAdding: .day, value: n - 1, to: awal)!, h1 = Hijri.components(for: awal, offset: off), h2 = Hijri.components(for: akhir, offset: off)
        func nh(_ h: (day: Int, month: Int, year: Int), _ tahun: Bool) -> String { Hijri.months[max(1, min(12, h.month)) - 1] + (tahun ? " \(h.year) H" : "") }
        var b: [[String]] = []
        for i in 0..<n {
            let d = cal.date(byAdding: .day, value: i, to: awal)!, hariIni = cal.isDate(d, inSameDayAs: now); if ini, d < cal.startOfDay(for: now) { continue }
            var x = tandaTanggal(c, d); let h = Hijri.components(for: d, offset: off)
            if h.day == 1 { x.insert("1 \(Hijri.months[max(1, min(12, h.month)) - 1])", at: 0) }
            if hariIni, x.isEmpty { x = ["Hari ini, " + Hijri.text(for: d, offset: off)] }
            if !x.isEmpty { b.append([x.joined(separator: ", "), "\(namaHari(cal.component(.weekday, from: d))) \(i + 1)", hariIni ? "on" : ""]) }
        }
        let lewat = b.count > 14 ? b.count - 14 : 0
        if lewat > 0 { b = Array(b.prefix(14)) }
        let hj = h1.month == h2.month ? nh(h1, true) : "\(nh(h1, h1.year != h2.year)) sampai \(nh(h2, true))"
        return Kartu(judul: "\(nBulan[m.month! - 1].capitalized) \(m.year!)", sub: hj + (b.isEmpty ? ", tidak ada acara khusus" : ", di luar kegiatan rutin") + (lewat > 0 ? ", \(lewat) tanggal lagi belum tampil" : ""), jenis: "rinci", baris: b)
    }

    /// Hadis tampil utuh dengan teks Arabnya; tidak ada kata yang diubah atau dipotong
    static func kartuHadis(_ k: SunnahKartu, _ slot: String) -> Kartu {
        func satu(_ s: String) -> String { s.split(whereSeparator: { $0 == " " || $0 == "\n" }).joined(separator: " ") }
        return Kartu(judul: k.title, sub: [slot, k.src].filter { !$0.isEmpty }.joined(separator: ", "), jenis: "bacaan", baris: [[satu(k.text), satu(k.ar ?? ""), satu(k.latin ?? "")]])
    }
    private static func jawabHadis(_ k: SunnahKartu, _ slot: String) -> Hasil {
        var h = kartu(kartuHadis(k, slot), "\(k.title). \(k.text) (\(k.src))"); h.lengkap = false; return h
    }

    /// Seluruh isi layar, berurutan seperti tampilannya
    static func dasbor(_ c: AppConfig, _ now: Date) -> Hasil {
        let x = isiAgenda(c, now), sisa = x.filter { $0.jam > now }.count, k = keyFmt.string(from: now), belum = c.todos.filter { !$0.isDone(today: k) }.count
        let sapa = UserDefaults.standard.string(forKey: "voice.greeting") ?? "Halo Aim", nama = sapa.hasPrefix("Halo ") ? String(sapa.dropFirst(5)) : c.prayer.userName
        let h = Calendar.current.component(.hour, from: now), salam = h < 11 ? "Selamat pagi" : h < 15 ? "Selamat siang" : h < 18 ? "Selamat sore" : "Selamat malam"
        let t = Calendar.current.dateComponents([.weekday, .day, .month, .year], from: now)
        var b = [["Agenda", sisa == 0 ? "sudah selesai" : "\(sisa) lagi hari ini", ""], ["Tugas", belum == 0 ? "beres semua" : "\(belum) belum selesai", belum > 0 ? "on" : ""]]
        if let s = sholatBerikut?() { b.append(["Sholat berikutnya", "\(s.name) \(jamnya(s.date))", ""]) }
        let tg = tenggat(c, now); if !tg.isEmpty { b.append(["Tenggat PR dan ujian", "\(tg.count)", ""]) }
        var r = kartu(Kartu(judul: nama.isEmpty ? salam : "\(salam), \(nama)", sub: "\(namaHari(t.weekday!)), \(t.day!) \(nBulan[t.month! - 1].capitalized) \(t.year!), \(Hijri.text(for: now, offset: c.prayer.hijriOffset))", jenis: "harga", baris: b))
        r.susul = [kartuAgenda(c, now, now), kartuTugas(c, now)] + [kartuTenggat(c, now)].compactMap { $0 } + [kalender(c, now, now)]
        if let s = SunnahHadis.sekarang(now, settings: c.prayer) { r.susul.append(kartuHadis(s.kartu, s.slot.name)) }
        r.lengkap = false
        return r
    }

    // MARK: Pertanyaan

    static func perintahDasbor(_ c: AppConfig, _ t0: String, _ now: Date) -> Hasil? {
        let t = dasarTanya(t0), cal = Calendar.current
        if cocokPola(t, kataPerintah), !cocokPola(t, "^(buka|bukain|cari|carikan) ") { return nil }
        if ada(t, "masukkan|masukin|simpan|website|web|instagram|google|youtube|hp|konten|caption") { return nil }
        func utuh(_ k: Kartu) -> Hasil { var h = kartu(k); h.lengkap = false; return h }   // kalimatnya mungkin masih berlanjut ("kalender … bulan depan")

        // hadis: yang sedang tampil, atau menurut kegiatan ("hadis sebelum tidur")
        let doa = ada(t, "doa|doanya|doaku")   // doa = kartu yang punya bacaan latin
        if ada(t, "hadis|hadist|hadits|hadith") || doa {
            let q = buang(t, #"(^|\s)(hadis|hadist|hadits|hadith|doa|doanya|doaku|biar|agar|supaya|minta|tadi|hafalin|menghafal|hafalan|aku|mau|memulai|mulai|apa|aja|saja|ada|yang|di|dari|untuk|buat|tentang|soal|saat|waktu|ini|sekarang|hari|nya|itu|bacakan|bacain|baca|bacaan|tampilkan|tampilin|lihat|cek|buka|cari|carikan|sebutkan|jelaskan|isi|layar|lain|lagi|sebelum|mau|ketika|kalau|jagaku|dong|semua|sunnah)(?=\s|$)"#).split(separator: " ").map { ["lancar", "dilancarkan", "kemudahan", "dimudahkan", "dipermudah", "gampang", "mudahkan", "kelancaran"].contains(String($0)) ? "mudah" : String($0) }
            let cariKata = doa && q.isEmpty ? ["mudah"] : q
            if cariKata.isEmpty {
                let geser = ada(t, "lain|lagi") ? 180.0 * Double(1 + Int(now.timeIntervalSince1970) % 7) : 0
                guard let s = SunnahHadis.sekarang(now.addingTimeInterval(geser), settings: c.prayer) else { return utuh(Kartu(judul: "Hadis", sub: "Data hadis tidak bisa dibuka")) }
                return jawabHadis(s.kartu, s.slot.name)
            }
            var pilih: (nilai: Int, slot: String, k: SunnahKartu)?
            for i in SunnahPlan.info { guard let isi = SunnahHadis.semua[i.id] else { continue }
                for k in isi.k where !doa || !(k.latin ?? "").isEmpty {
                    let nm = (i.id + " " + i.name).lowercased().replacingOccurrences(of: "salat", with: "sholat"), jd = k.title.lowercased().replacingOccurrences(of: "salat", with: "sholat"), tx = (k.text + " " + k.inti).lowercased().replacingOccurrences(of: "salat", with: "sholat")
                    let n = cariKata.reduce(0) { $0 + (i.id == $1 ? 6 : 0) + (nm.contains($1) ? 4 : 0) + (jd.contains($1) ? 3 : 0) + (tx.contains($1) ? 1 : 0) }
                    if n > (pilih?.nilai ?? 0), cariKata.allSatisfy({ nm.contains($0) || jd.contains($0) || tx.contains($0) }) { pilih = (n, i.name, k) }
                }
            }
            return pilih.map { jawabHadis($0.k, $0.slot) }   // tidak ada di Jagaku: diteruskan ke Claude
        }

        // kalender
        if ada(t, "kalender|kalendar|calendar|penanggalan"), !ada(t, "tanggal merah|libur|cuti|hp|warna") {
            if let h = hari(t, now: now), !ada(t, "bulan") { return utuh(kartuAgenda(c, h.tgl, now)) }
            return utuh(kalender(c, bulan(t, now) ?? now, now))
        }
        if let b = bulan(t, now), ada(t, "acara|agenda|jadwal|kegiatan|tenggat|ada apa"), hari(t, now: now) == nil, !ada(t, "gym|latihan|sholat|puasa|makan|belanja|uang|habis|pengeluaran|budget") { return utuh(kalender(c, b, now)) }

        if ada(t, "tenggat|deadline"), !ada(t, "tugas|todo") { return kartuTenggat(c, now).map(utuh) ?? utuh(Kartu(judul: "Tenggat terdekat", sub: "Tidak ada yang tertunda")) }
        if ada(t, "agenda"), !ada(t, "seminggu|minggu ini|minggu depan|pagi|siang|sore|malam|semua"), !cocokPola(t, "berikutnya|selanjutnya|jam|kapan"), kata(buang(tanpaWaktu(t), #"(^|\s)(agenda|agendaku|apa|aja|saja|ada|berapa|lagi|cek|lihat|tampilkan|bacakan|sebutkan|isi|yang)(?=\s|$)"#)).isEmpty {
            return utuh(kartuAgenda(c, hari(t, now: now)?.tgl ?? now, now))
        }

        // seluruh layar
        let layar = ada(t, "dasbor|dashboard|dasboard|beranda") || cocokPola(t, #"layar (di |yang )?(belakang|baliknya|balik|kedua|depan|ini|menu|utama)|(isi|semua|baca|bacakan) .*layar"#)
        let semua = cocokPola(t, #"^(baca|bacakan|bacain|cek|lihat|tampilkan|sebutkan|jelaskan|rangkum|ringkas|rangkumkan)( aku)? (semua|semuanya|semua yang ada|semua isi)( .*)?$"#) && !ada(t, "jadwal|alarm|pengingat|tugas|todo|gym|latihan|belanja|uang|sunnah|menu|buku|pesan|misi")
        if (layar && !cocokPola(t, "^(buka|bukain) ") && ada(t, "apa|baca|bacakan|bacain|cek|lihat|tampilkan|sebutkan|jelaskan|rangkum|isi|semua|ada")) || semua || cocokPola(t, "^(ringkasan|rangkuman|kabar) hari ini$") { return dasbor(c, now) }
        return nil
    }
    /// "bulan depan", "bulan ini", "Februari" → tanggal satu bulan itu
    static func bulan(_ t: String, _ now: Date) -> Date? {
        let cal = Calendar.current, awal = cal.date(from: cal.dateComponents([.year, .month], from: now))!
        if cocokPola(t, "bulan (depan|berikutnya|selanjutnya)") { return cal.date(byAdding: .month, value: 1, to: awal) }
        if cocokPola(t, "bulan (lalu|kemarin|sebelumnya)") { return cal.date(byAdding: .month, value: -1, to: awal) }
        if cocokPola(t, "bulan ini|sebulan") { return awal }
        guard let i = nBulan.firstIndex(where: { ada(t, $0) }) else { return nil }
        var x = cal.dateComponents([.year, .month], from: awal); let lewat = i + 1 < x.month!; x.month = i + 1
        if let g = grup(t, #"(20\d\d)"#), let y = g[1].flatMap({ Int($0) }) { x.year = y } else if lewat { x.year! += 1 }
        return cal.date(from: x)
    }

    // MARK: Bekal untuk Claude

    /// Isi layar yang belum ada di `ringkasan`; ditaruh paling depan supaya tidak terpotong
    static func bekalLayar(_ c: AppConfig, _ now: Date) -> String {
        let cal = Calendar.current, k = keyFmt.string(from: now), off = c.prayer.hijriOffset
        var o = ["LAYAR SEMUA MENU SAAT INI: \(namaHari(cal.component(.weekday, from: now))) \(k), \(Hijri.text(for: now, offset: off)). Tugas belum selesai: \(c.todos.filter { !$0.isDone(today: k) }.count) dari \(c.todos.count)."]
        for (n, d) in [("HARI INI", now), ("BESOK", cal.date(byAdding: .day, value: 1, to: now)!)] {
            o.append("AGENDA \(n) (termasuk sholat): " + isiAgenda(c, d).prefix(40).map { "\(jamnya($0.jam)) \($0.judul)" + (n == "HARI INI" && $0.jam <= now ? " (lewat)" : "") }.joined(separator: " | "))
        }
        if let s = sholatBerikut?() { o.append("SHOLAT BERIKUTNYA: \(s.name) \(jamnya(s.date))") }
        let kl = (0..<92).compactMap { n -> String? in let d = cal.date(byAdding: .day, value: n, to: now)!, x = tandaTanggal(c, d), h = Hijri.components(for: d, offset: off)
            let y = (h.day == 1 ? ["1 \(Hijri.months[max(1, min(12, h.month)) - 1]) \(h.year) H"] : []) + x; return y.isEmpty ? nil : "\(keyFmt.string(from: d)): \(y.joined(separator: ", "))" }
        o.append("KALENDER 3 BULAN (acara bertanggal, di luar yang rutin): " + (kl.isEmpty ? "kosong" : kl.prefix(40).joined(separator: " | ")))
        if let s = SunnahHadis.sekarang(now, settings: c.prayer) { o.append("HADIS YANG TAMPIL (\(s.slot.name)): \(s.kartu.title). \(s.kartu.text) [\(s.kartu.src)]. Kutip hadis hanya dari sini, apa adanya.") }
        return String(o.joined(separator: "\n").prefix(9000))
    }
}
