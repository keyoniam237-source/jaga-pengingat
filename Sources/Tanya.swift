import Foundation

// MARK: - Menjawab pertanyaan tentang seluruh isi Jagaku, ditampilkan sebagai slide
// Semua dari data di Mac ini. Yang tidak dikenali di sini diteruskan ke Claude beserta ringkasan data (lihat `ringkasan`).

extension AppCommand {
    /// Isi yang hanya diketahui aplikasi yang sedang berjalan (tasbih, fokus, sunnah), diisi saat mulai.
    static var isiAplikasi: ((String, Date) -> Kartu?)?
    /// Pertanyaan terakhir, untuk lanjutan seperti "kalau besok?"
    static var tanyaTerakhir = ""

    static let kataPerintah = #"^(ubah|ubahin|ganti|geser|geserin|buat|buatkan|buatin|bikin|bikinin|pasang|hapus|hapusin|tambah|tambahkan|tambahin|pindah|pindahkan|pindahin|matikan|matiin|nyalakan|nyalain|aktifkan|nonaktifkan|ingatkan|ingetin|centang|catat|catet|undur|mundurkan|majukan|batalkan|setel|atur|set|jadwalkan|buka|bukain|putar|mainkan|jalankan|kirim|cari|carikan|edit|perbaiki|terbitkan|selesaikan|tandai)(\s|$)"#

    static func kartu(_ k: Kartu, _ say: String? = nil) -> Hasil {
        let isi = k.baris.map { b in b.prefix(2).filter { !$0.isEmpty }.joined(separator: " ") }.joined(separator: ", ")
        return Hasil(say ?? [k.judul, k.sub, isi].filter { !$0.isEmpty }.joined(separator: ". ") + ".", lengkap: true, jawab: true, kartu: k)
    }
    static func namaTgl(_ d: Date, _ now: Date) -> (judul: String, sub: String) {
        let s = sebutHari(d, now: now), c = Calendar.current.dateComponents([.weekday, .day, .month], from: d)
        let t = "\(c.day!) \(nBulan[c.month! - 1].capitalized)"
        return s == "hari ini" || s == "besok" ? (s.prefix(1).uppercased() + s.dropFirst(), namaHari(c.weekday!) + ", " + t) : (namaHari(c.weekday!), t)
    }
    static func potong(_ s: String) -> [String] {
        s.components(separatedBy: CharacterSet(charactersIn: ",·;\n")).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            .reduce(into: [String]()) { a, x in   // koma desimal: "nasi 2,5 centong" jangan terbelah
                if let l = a.last, l.last?.isNumber == true, x.first?.isNumber == true { a[a.count - 1] = l + "," + x } else { a.append(x) }
            }
    }
    static func angkaId(_ v: Double) -> String { String(format: v == v.rounded() ? "%.0f" : "%.1f", v).replacingOccurrences(of: ".", with: ",") }
    static func milik(_ c: AppConfig, _ d: Date) -> [Reminder] {
        let wd = Calendar.current.component(.weekday, from: d), k = keyFmt.string(from: d)
        return c.reminders.filter { $0.enabled && ($0.date.map { $0 == k } ?? $0.days.contains(wd)) }.sorted { $0.hour * 60 + $0.minute < $1.hour * 60 + $1.minute }
    }

    /// "gym-nya jadwalnya apa" → "gym jadwal apa"; "daftar belanjaku" → "daftar belanja"
    static func dasarTanya(_ t0: String) -> String {
        let t = t0.split(separator: " ").map { w -> String in
            let s = String(w).replacingOccurrences(of: "-nya", with: "").replacingOccurrences(of: "-ku", with: "")
            if ["berikutnya", "selanjutnya", "semuanya", "sebelumnya"].contains(s) { return s }
            if s.count > 5, s.hasSuffix("nya") { return String(s.dropLast(3)) }
            if s.count > 5, s.hasSuffix("ku") { return String(s.dropLast(2)) }
            return s
        }.joined(separator: " ")
        return rapat(buang(t, #"(^|\s)(aku|saya|punya|dong|deh|sih|tuh|itu|tolong|coba|(mau|pengen|ingin|pingin) (tahu|tau|lihat)|kasih (tahu|tau)|tahu|tau)(?=\s|$)"#))
    }

    static func tanyaLuas(_ c: AppConfig, _ t0: String, _ now: Date) -> Hasil? {
        if cocokPola(t0, kataPerintah) { return nil }
        // urusan di luar isi Jagaku tetap ke Claude
        if ada(t0, "website|web|situs|repo|kode|folder|file|gambar|caption|youtube|google|konten|instagram|email|aplikasi kasir|jaga kasir|jaga kosan|coffspot") { return nil }
        let t = dasarTanya(t0)
        let cal = Calendar.current, h = hari(t, now: now), d = h?.tgl ?? now, kini = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        let lihat = ada(t, "tampilkan|tampilin|lihat|lihatin|liat|cek|bacakan|sebutkan|sebutin|jelaskan|jelasin|info|detail|rincian|daftar|list")
        let soal = lihat || ada(t, "apa|apa aja|apa saja|ada|berapa|gimana|bagaimana|mana|kapan|siapa|ngapain")
        let jamBerapa = cocokPola(t, "jam berapa|pukul berapa|kapan")
        let nt = namaTgl(d, now)

        if cocokPola(t, #"^(bantuan|help|kamu bisa apa.*|bisa apa.*|apa yang bisa kamu.*|contoh perintah.*)$"#) {
            return kartu(Kartu(judul: "Bilang saja", sub: "Awali dengan Hai Jaga", jenis: "rinci", baris: [
                ["jadwal besok apa, jam 4 sore ada apa", "Jadwal", ""], ["baca semua di layar, kalender bulan depan, hadis sekarang", "Layar", ""], ["gerakan gym hari ini apa, jadwal gym seminggu", "Latihan", ""], ["menu makan besok apa, makan siang apa", "Makan", ""],
                ["belanja Sabtu apa aja, centang tempe", "Belanja", ""], ["bulan ini habis berapa, catat ngopi 25 ribu", "Uang", ""], ["jadwal sholat besok, puasa berikutnya kapan", "Ibadah", ""], ["kapan Ramadhan, tanggal merah berikutnya, imsak jam berapa", "Tanggal", ""], ["cek semua isi Jagaku, berapa hari lagi bayar gym", "Cek", ""], ["geser gym besok ke jam 5 sore, batalkan", "Ubah", ""]]))
        }

        // ---- Latihan ----
        // jadwal khusus tanggal itu ("berangkat jam 16.00") lebih benar daripada jam program
        if ada(t, "gym|latihan|olahraga"), jamBerapa, !ada(t, "bayar"), let k = milik(c, d).first(where: { $0.date != nil && kata($0.title).contains("gym") && !kata($0.title).contains("bayar") }) {
            let j = jam(rapikan(k.title)).map { pukul($0.h, $0.m) } ?? pukul(k.hour, k.minute)
            return kartu(Kartu(judul: j, sub: "Gym \(sebutHari(d, now: now))" + (j == pukul(k.hour, k.minute) ? "" : ", siap-siap \(pukul(k.hour, k.minute))")))
        }
        let kataGym = ada(t, "gym|latihan|olahraga|gerakan|workout|ngegym|fitness"), rencana = c.gymPlans.first { p in
            let k = kata(p.name).first ?? "-"; return k.count > 2 && t.split(separator: " ").contains { mirip(String($0), k) } && !["badan"].contains(k) }
        if (kataGym || (rencana != nil && (soal || ada(t, "day|jadwal|program")))) && !jamBerapa && !ada(t, "budget|habis|bayar|pengeluaran|member|biaya|tugas") {
            if ada(t, "riwayat|catatan|terakhir|history|kemarin") {
                let l = c.gymLogs.filter { $0.type == "workout" }.sorted { $0.at > $1.at }.prefix(10)
                return kartu(Kartu(judul: "Riwayat latihan", sub: l.isEmpty ? "Belum ada latihan yang dicatat" : "\(l.count) terakhir", jenis: "harga", baris: l.map { x in
                    [x.planName ?? x.ex.map(\.name).prefix(2).joined(separator: ", "), keyFmt.date(from: x.date).map { sebutHari($0, now: now) } ?? x.date, ""] }))
            }
            if ada(t, "seminggu|minggu ini|minggu depan|semua|program|tiap hari|setiap hari|sepekan") && h == nil || cocokPola(t, "hari apa( aja| saja)?") {
                let b = (0..<7).compactMap { n -> [[String]]? in
                    let x = cal.date(byAdding: .day, value: n, to: now)!, w = cal.component(.weekday, from: x)
                    let p = c.gymPlans.filter { $0.days.contains(w) }
                    return p.map { ["\($0.name), \(pukul($0.hour, $0.minute))", namaHari(w), n == 0 ? "on" : ""] }
                }.flatMap { $0 }
                if !b.isEmpty { return kartu(Kartu(judul: "Program gym", sub: "Seminggu", jenis: "rinci", baris: b)) }
            }
            if soal || kataGym {
                var hr = d, p = rencana.map { [$0] } ?? c.gymPlans.filter { $0.days.contains(cal.component(.weekday, from: d)) }
                var lain = false
                if p.isEmpty, h == nil || cal.isDate(d, inSameDayAs: now) {   // hari ini libur: tunjukkan latihan berikutnya
                    for n in 1..<8 { let x = cal.date(byAdding: .day, value: n, to: now)!; p = c.gymPlans.filter { $0.days.contains(cal.component(.weekday, from: x)) }; if !p.isEmpty { hr = x; lain = true; break } }
                }
                if let r = rencana, h == nil { for n in 0..<7 { let x = cal.date(byAdding: .day, value: n, to: now)!; if r.days.contains(cal.component(.weekday, from: x)) { hr = x; break } } }
                guard !p.isEmpty else { return kartu(Kartu(judul: "Libur", sub: "Tidak ada latihan \(sebutHari(d, now: now))")) }
                // jadwal khusus tanggal itu (mis. "berangkat jam 16.00") lebih benar daripada jam program
                let khusus = c.reminders.first { $0.enabled && $0.date == keyFmt.string(from: hr) && kata($0.title).contains("gym") && !kata($0.title).contains("bayar") }
                let jm = khusus.map { inti($0.title) } ?? p.map { "jam \(pukul($0.hour, $0.minute))" }.joined(separator: " dan ")
                let sb = sebutHari(hr, now: now)
                let b = p.flatMap { g in g.exercises.map { e in [e.name, e.sets <= 1 && e.reps <= 1 ? "" : "\(e.sets) × \(e.reps)" + (e.weight > 0 ? ", \(angkaId(e.weight)) kg" : ""), ""] } }
                var hs = kartu(Kartu(judul: p.map(\.name).joined(separator: " + "), sub: (lain ? "Hari ini libur, berikutnya " : "") + "\(lain ? sb : sb.prefix(1).uppercased() + sb.dropFirst()), \(jm)", jenis: "harga", baris: b))
                if let g = kartuGerakan(p.map(\.name).joined(separator: " + "), "Contoh gerakan", p.flatMap(\.exercises)) { hs.susul = [g] }   // disusul peragaannya
                return hs
            }
        }

        // ---- Sholat, puasa, tanggal Hijriah ----
        if ada(t, "sholat|salat|shalat|adzan|azan"), !jamBerapa || !ada(t, "subuh|dzuhur|zuhur|ashar|asar|maghrib|magrib|isya") {
            let calc = PrayerCalculator(settings: c.prayer); var z = Calendar(identifier: .gregorian); z.timeZone = calc.timeZone
            let w = calc.times(for: d).filter { $0.0 != .terbit }, hariIni = cal.isDate(d, inSameDayAs: now), next = hariIni ? w.first { $0.1 > now }?.0 : nil
            func j(_ x: Date) -> String { pukul(z.component(.hour, from: x), z.component(.minute, from: x)) }
            if ada(t, "berikutnya|selanjutnya|sekarang|habis ini"), hariIni {
                let x = w.first { $0.1 > now } ?? calc.times(for: cal.date(byAdding: .day, value: 1, to: now)!)[0]
                return kartu(Kartu(judul: "\(x.0.rawValue) \(j(x.1))", sub: "Sholat berikutnya, \(c.prayer.city)"))
            }
            if ada(t, "kota|lokasi|daerah") { return kartu(Kartu(judul: c.prayer.city, sub: "Kota jadwal sholat")) }
            if soal || ada(t, "jadwal|waktu") || h != nil {
                return kartu(Kartu(judul: "Sholat " + nt.judul.lowercased().replacingOccurrences(of: nt.judul.lowercased(), with: hariIni || nt.judul == "Besok" ? nt.judul.lowercased() : nt.judul), sub: "\(nt.sub), \(c.prayer.city)", jenis: "waktu", baris: w.map { [$0.0.rawValue, j($0.1), $0.0 == next ? "on" : ""] }))
            }
        }
        if ada(t, "puasa|shaum"), !ada(t, "doa|niat|menu|hukum|cara|caranya|kenapa|mengapa|batal|boleh|tips|resep") {
            var b: [[String]] = []
            for n in 0..<45 where b.count < 6 {
                let x = cal.date(byAdding: .day, value: n, to: now)!, hj = Hijri.components(for: x, offset: c.prayer.hijriOffset), w = cal.component(.weekday, from: x)
                if Hijri.isForbiddenFast(hj) { continue }
                var a: [String] = []
                if hj.month == 9 { a.append("Ramadhan") } else {
                    if w == 2 { a.append("Senin") }; if w == 5 { a.append("Kamis") }; if (13...15).contains(hj.day) { a.append("Ayyamul Bidh") }
                    if hj.month == 12 && hj.day == 9 { a.append("Arafah") }; if hj.month == 1 && hj.day == 9 { a.append("Tasu'a") }; if hj.month == 1 && hj.day == 10 { a.append("Asyura") }
                }
                if !a.isEmpty { b.append(["Puasa " + a.joined(separator: " & "), sebutHari(x, now: now), b.isEmpty ? "on" : ""]) }
            }
            if let x = h { let s = sebutHari(x.tgl, now: now), k = b.first { $0[1] == s }; return kartu(Kartu(judul: k?[0] ?? "Tidak ada puasa sunnah", sub: s.prefix(1).uppercased() + s.dropFirst())) }
            return kartu(Kartu(judul: "Puasa sunnah", sub: "Yang terdekat", jenis: "harga", baris: b))
        }
        if ada(t, "hijriah|hijriyah|hijri|tanggal islam") { return kartu(Kartu(judul: Hijri.text(for: d, offset: c.prayer.hijriOffset), sub: nt.sub)) }

        // ---- Badan ----
        if ada(t, "bmi|lemak|kalori|protein|timbangan|tinggi|pinggang|perut") || cocokPola(t, #"(berat|data|ukuran|kondisi) (badan|tubuh)"#) || cocokPola(t, "^(berapa )?berat( berapa)?$") || cocokPola(t, "^(cek|lihat|tampilkan|info) (badan|tubuh)$"), soal || t.split(separator: " ").count <= 3 {
            let l = c.gymLogs.filter { $0.type == "body" }.sorted { ($0.date, $0.at) > ($1.date, $1.at) }, x = BodyCalc(profile: c.body, logs: c.gymLogs)
            if ada(t, "riwayat|perkembangan|progres|progress|grafik") { return kartu(Kartu(judul: "Berat badan", sub: l.isEmpty ? "Belum ada catatan" : "Catatan terakhir", jenis: "harga", baris: l.filter { $0.weight > 0 }.prefix(8).map { a in [keyFmt.date(from: a.date).map { sebutHari($0, now: now) } ?? a.date, "\(angkaId(a.weight)) kg", ""] })) }
            var b: [[String]] = []
            if x.w > 0 { b.append(["Berat", "\(angkaId(x.w)) kg", ada(t, "berat|timbangan") ? "on" : ""]) }
            if c.body.height > 0 { b.append(["Tinggi", "\(angkaId(c.body.height)) cm", ada(t, "tinggi") ? "on" : ""]) }
            if let m = x.bmi { b.append(["BMI", "\(angkaId(m)), \(x.bmiCat ?? "")", ada(t, "bmi") ? "on" : ""]) }
            if x.waist > 0 { b.append(["Lingkar pinggang", "\(angkaId(x.waist)) cm", ada(t, "pinggang|perut") ? "on" : ""]) }
            if let f = x.fat, ada(t, "lemak") { b.append(["Lemak", "\(angkaId(f))%", "on"]) }
            if let k = x.target { b.append(["Kalori sehari", "\(Int(k.rounded())) kkal", ada(t, "kalori") ? "on" : ""]) }
            if let p = x.protein { b.append(["Protein sehari", "\(Int(p.rounded())) g", ada(t, "protein") ? "on" : ""]) }
            let tg = l.first.flatMap { keyFmt.date(from: $0.date) }.map { "Diukur " + sebutHari($0, now: now) } ?? "Belum ada ukuran"
            return kartu(Kartu(judul: "Badan", sub: tg, jenis: "harga", baris: b))
        }

        // ---- Uang: rincian ----
        if ada(t, "pengeluaran|belanjaan|uang|keuangan"), ada(t, "riwayat|catatan|rincian|detail|daftar|apa|apa aja|apa saja|buat apa|kemana|ke mana"), !ada(t, "berapa") , let b = c.budget {
            let ym = String(Anggaran.tgl(now).prefix(7))
            let l = b.log.filter { $0.d.hasPrefix(ym) }.sorted { $0.d > $1.d }.prefix(14)
            return kartu(Kartu(judul: "Catatan pengeluaran", sub: l.isEmpty ? "Belum ada bulan ini" : "Bulan ini", jenis: "harga", baris: l.map { [Anggaran.nama($0.k) + ($0.n.isEmpty ? "" : ", " + $0.n), Anggaran.rp($0.a), ""] }))
        }
        if ada(t, "budget|anggaran"), !cocokPola(t, #"\d"#), let b = c.budget {
            let ym = String(Anggaran.tgl(now).prefix(7)), o = b.keluar(ym)
            return kartu(Kartu(judul: "Budget", sub: "Bulan ini", jenis: "harga", baris: Anggaran.kategori.filter { b.budget($0.id, ym) > 0 || (o[$0.id] ?? 0) > 0 }.map { k in
                let p = b.budget(k.id, ym), u = o[k.id] ?? 0; return [k.nama, p > 0 ? "sisa \(Anggaran.rp(p - u)) dari \(Anggaran.rp(p))" : "keluar \(Anggaran.rp(u))", u > p && p > 0 ? "on" : ""] }))
        }
        if ada(t, "harga"), ada(t, "berapa") || lihat, let b = c.budget {
            for l in b.lists { if let i = barang(l, t).first { return kartu(Kartu(judul: Anggaran.rp(i.p), sub: "\(i.n), belanja \(l.name)")) } }
        }

        // ---- Sekolah / kerja / PR / nilai ----
        if ada(t, "pelajaran|mapel|sekolah|kuliah|kelas|pr|ujian|ulangan|nilai|nilai rata-rata") || cocokPola(t, "jadwal kerja") {
            if ada(t, "nilai") {
                let x = c.homework.filter { $0.score != nil }.sorted { $0.due > $1.due }, r = x.compactMap(\.score)
                return kartu(Kartu(judul: "Nilai", sub: r.isEmpty ? "Belum ada nilai" : "Rata-rata \(angkaId(r.reduce(0, +) / Double(r.count)))", jenis: "harga", baris: x.prefix(12).map { ["\($0.subject), \($0.title)", angkaId($0.score ?? 0), ""] }))
            }
            if ada(t, "pr|ujian|ulangan") {
                let x = c.homework.filter { !$0.done && $0.due >= keyFmt.string(from: now) && (!ada(t, "ujian|ulangan") || $0.kind == "ujian") }.sorted { $0.due < $1.due }
                return kartu(Kartu(judul: ada(t, "ujian|ulangan") ? "Ujian" : "PR dan tugas", sub: x.isEmpty ? "Tidak ada yang tertunda" : "\(x.count) belum selesai", jenis: "harga", baris: x.prefix(12).map { a in ["\(a.subject), \(a.title)", keyFmt.date(from: a.due).map { sebutHari($0, now: now) } ?? "", ""] }))
            }
            let wd = cal.component(.weekday, from: d), l = c.schools.filter(\.enabled).flatMap(\.lessons).filter { $0.day == wd }.sorted { $0.start < $1.start }
            if !l.isEmpty { return kartu(Kartu(judul: nt.judul, sub: nt.sub, jenis: "waktu", baris: l.map { [$0.subject + ($0.teacher.isEmpty ? "" : ", " + $0.teacher), $0.start.replacingOccurrences(of: ":", with: "."), ""] })) }
            if !cocokPola(t, "kerja") { return kartu(Kartu(judul: nt.judul, sub: "Belum ada jadwal pelajaran")) }
        }

        // ---- Sunnah, tasbih, fokus (dari aplikasi yang berjalan) ----
        if let k = ada(t, "sunnah|sunah|amalan") ? "sunnah" : ada(t, "tasbih|dzikir|zikir") ? "tasbih" : ada(t, "fokus|pomodoro") ? "fokus" : nil, let x = isiAplikasi?(k, d) { return kartu(x) }
        if ada(t, "pengaturan|setelan|setting"), soal {
            func y(_ b: Bool) -> String { b ? "nyala" : "mati" }
            return kartu(Kartu(judul: "Pengaturan", sub: "", jenis: "harga", baris: [["Pengingat sholat dan azan", y(c.prayer.enabled), ""], ["Kota sholat", c.prayer.city, ""], ["Diingatkan sebelum sholat", "\(c.prayer.minutesBefore) menit", ""], ["Puasa sunnah", y(c.prayer.puasaSunnah), ""],
                ["Lama fokus", "\(c.general.focusMinutes) menit", ""], ["Lama istirahat", "\(c.general.breakMinutes) menit", ""], ["Banner di layar", y(c.general.screenBanner), ""], ["Pesan di Touch Bar", y(c.notifications.enabled), ""]]))
        }

        // ---- Menu makan ----
        let mk = #"^(sarapan|makan|camilan|whey|snack)"#
        if ada(t, "menu|makanan|lauk") || (ada(t, "makan") && !ada(t, "siang|malam|pagi|budget|habis|berapa") && soal) {
            let b = milik(c, d).filter { cocokPola($0.title.lowercased(), mk) }
            let q = ada(t, "sarapan|pagi") ? "sarapan" : ada(t, "siang") ? "siang" : ada(t, "malam") ? "malam" : ""
            let p = q.isEmpty ? b : b.filter { $0.title.lowercased().contains(q) }
            if p.count == 1 { return rinciKartu(p[0], d, now) }
            if !p.isEmpty { return kartu(Kartu(judul: "Menu " + (nt.judul == "Hari ini" || nt.judul == "Besok" ? nt.judul.lowercased() : nt.judul), sub: nt.sub, jenis: "rinci", baris: p.map { [$0.message.isEmpty ? "–" : $0.message, inti($0.title), $0.hour * 60 + $0.minute >= kini && cal.isDate(d, inSameDayAs: now) && $0.id == p.first { $0.hour * 60 + $0.minute >= kini }?.id ? "on" : ""] })) }
        }

        // ---- Jadwal belanja ----
        if ada(t, "belanja|belanjaan"), ada(t, "jadwal|kapan|minggu ini|minggu depan|seminggu"), let b = c.budget, !b.lists.isEmpty {
            let l = b.lists.sorted { Anggaran.tanggal($0, now: now) < Anggaran.tanggal($1, now: now) }
            return kartu(Kartu(judul: "Jadwal belanja", sub: "Yang terdekat", jenis: "rinci", baris: l.map { x in
                [x.items.map { kunciBarang($0.n).joined(separator: " ") }.joined(separator: ", ") + ", total \(Anggaran.rp(x.items.reduce(0) { $0 + $1.p }))", sebutHari(Anggaran.tanggal(x, now: now), now: now), ""] }))
        }

        // ---- Jadwal seminggu, semua alarm, jam tertentu, bagian hari ----
        let bicaraJadwal = ada(t, "jadwal|agenda|kegiatan|acara|alarm|pengingat|ngapain") || cocokPola(t, "ada apa")
        if bicaraJadwal, h == nil, ada(t, "seminggu|minggu ini|minggu depan|sepekan|pekan ini|7 hari") {
            let rutin = Dictionary(grouping: c.reminders.filter(\.enabled), by: \.title).filter { $0.value.reduce(0) { $0 + ($1.date == nil ? $1.days.count : 0) } >= 5 }.keys
            let geser = ada(t, "minggu depan") ? (9 - cal.component(.weekday, from: now)) % 7 : 0
            let b = (0..<7).map { n -> [String] in
                let x = cal.date(byAdding: .day, value: n + (ada(t, "minggu depan") && geser == 0 ? 7 : geser), to: now)!
                let a = milik(c, x).filter { !rutin.contains($0.title) && !cocokPola($0.title.lowercased(), "^(bangun|whey|minum|ukur|camilan|makan|sarapan)") && (n + geser > 0 || !cal.isDate(x, inSameDayAs: now) || $0.hour * 60 + $0.minute >= kini) }
                return [a.isEmpty ? "Rutin saja" : a.map { "\(inti($0.title)) \(pukul($0.hour, $0.minute))" }.joined(separator: ", "), namaHari(cal.component(.weekday, from: x)), cal.isDate(x, inSameDayAs: now) ? "on" : ""]
            }
            return kartu(Kartu(judul: geser > 0 || ada(t, "minggu depan") ? "Minggu depan" : "Seminggu ke depan", sub: "Di luar makan dan minum harian", jenis: "rinci", baris: b))
        }
        if ada(t, "semua|seluruh|semuanya"), ada(t, "jadwal|alarm|pengingat"), h == nil {
            let g = Dictionary(grouping: c.reminders.filter { $0.enabled && ($0.date ?? "9") >= keyFmt.string(from: now) }) { inti($0.title) }
            let b = g.map { (n, r) -> (Int, [String]) in
                let hs = Set(r.flatMap(\.days)).sorted(), j = Set(r.map { $0.hour * 60 + $0.minute }).sorted()
                let k = r.count == 1 && r[0].date != nil ? sebutHari(keyFmt.date(from: r[0].date!) ?? now, now: now) : hs.count == 7 ? "tiap hari" : hs.map { String(namaHari($0).prefix(3)) }.joined(separator: " ")
                return (j[0], [n, j.prefix(2).map { pukul($0 / 60, $0 % 60) }.joined(separator: ", ") + (j.count > 2 ? " +\(j.count - 2)" : "") + ", " + k, ""])
            }.sorted { $0.0 < $1.0 }.map(\.1)
            return kartu(Kartu(judul: "Semua alarm", sub: "\(c.reminders.filter(\.enabled).count) alarm menyala", jenis: "harga", baris: Array(b.prefix(20))))
        }
        if let j = jam(t), soal || (bicaraJadwal && kata(tanpaWaktu(t)).isEmpty), !jamBerapa {
            var m = j.h * 60 + j.m; if !j.jelas, h == nil, m < kini, j.h < 12 { m += 720 }
            let x = milik(c, d), dekat = x.filter { abs($0.hour * 60 + $0.minute - m) <= 30 }
            if dekat.count == 1 { return rinciKartu(dekat[0], d, now) }
            if dekat.isEmpty {
                let n = x.first { $0.hour * 60 + $0.minute > m }
                return kartu(Kartu(judul: "Kosong", sub: "Jam \(pukul(m / 60, m % 60)) belum ada jadwal", jenis: "waktu", baris: n.map { [["Berikutnya \(inti($0.title))", pukul($0.hour, $0.minute), ""]] } ?? []))
            }
            return kartu(Kartu(judul: "Jam \(pukul(m / 60, m % 60))", sub: nt.sub, jenis: "waktu", baris: dekat.map { [inti($0.title), pukul($0.hour, $0.minute), ""] }))
        }
        if bicaraJadwal, soal || kata(buang(tanpaWaktu(t), "pagi|siang|sore|malam")).isEmpty, let (n, a, z) = [("pagi", 180, 660), ("siang", 660, 900), ("sore", 900, 1080), ("malam", 1080, 1440)].first(where: { ada(t, $0.0) }) {
            let x = milik(c, d).filter { (a..<z).contains($0.hour * 60 + $0.minute) }
            return kartu(Kartu(judul: nt.judul == "Hari ini" ? n.capitalized + " ini" : nt.judul + " " + n, sub: x.isEmpty ? "Belum ada jadwal" : nt.sub, jenis: "waktu", baris: x.map { [inti($0.title), pukul($0.hour, $0.minute), ""] }))
        }
        return nil
    }

    static func rinciKartu(_ r: Reminder, _ d: Date, _ now: Date) -> Hasil {
        let s = sebutHari(d, now: now)
        return kartu(Kartu(judul: inti(r.title), sub: "\(s.prefix(1).uppercased() + s.dropFirst()), jam \(pukul(r.hour, r.minute))", jenis: "teks",
                           baris: (potong(r.message) + potong(r.note)).prefix(12).map { [$0.prefix(1).uppercased() + $0.dropFirst(), "", ""] }))
    }

    /// Terakhir: nama jadwal, tugas, atau catatan apa pun yang disebut → tampilkan isinya.
    static func tanyaNama(_ c: AppConfig, _ t: String, _ now: Date) -> Hasil? {
        if cocokPola(t, kataPerintah) { return nil }
        if ada(t, "website|web|situs|repo|kode|folder|file|gambar|caption|youtube|google|konten|instagram|email|warna|tombol|aplikasi") { return nil }
        guard ada(t, "apa|apa aja|apa saja|ada|berapa|gimana|bagaimana|mana|kapan|tampilkan|tampilin|lihat|lihatin|cek|info|detail|isi|isinya|rincian|jelaskan|bacakan|sebutkan|jadwal|jadwalku|jadwalnya") || t.split(separator: " ").count <= 3 else { return nil }
        let q = kata(buang(tanpaWaktu(t), #"(^|\s)(apa|aja|saja|apanya|ada|berapa|gimana|bagaimana|mana|kapan|tampilkan|tampilin|lihat|lihatin|cek|info|detail|isi|isinya|rincian|jelaskan|bacakan|sebutkan|punya|harus|perlu|menunya|menu|kalau|kalo)(?=\s|$)"#))
        guard !q.isEmpty else { return nil }
        let h = hari(t, now: now), cal = Calendar.current
        let calon = c.reminders.filter { r in r.enabled && (h == nil || (r.date.map { $0 == keyFmt.string(from: h!.tgl) } ?? r.days.contains(h!.wd))) }
        let x = terbaik(calon, q) { $0.title }
        if let r = x.min(by: { jarak($0, now) < jarak($1, now) }), Set(x.map(\.title)).count == 1 {
            let j = jarak(r, now), d = h?.tgl ?? (j < 9e8 ? now.addingTimeInterval(j) : cal.startOfDay(for: now))
            return rinciKartu(r, d, now)
        }
        let y = terbaik(c.todos, q) { $0.title }
        if let a = y.first, Set(y.map(\.title)).count == 1 {
            return kartu(Kartu(judul: a.title, sub: (a.isDone(today: keyFmt.string(from: now)) ? "Sudah selesai" : "Belum selesai") + (keyFmt.date(from: String(a.due.prefix(10))).map { ", " + sebutHari($0, now: now) } ?? "")))
        }
        if !x.isEmpty, Set(x.map(\.title)).count <= 10 {
            var ada = Set<String>()
            return kartu(Kartu(judul: q.joined(separator: " ").capitalized, sub: "\(Set(x.map(\.title)).count) jadwal", jenis: "waktu", baris: x.sorted { jarak($0, now) < jarak($1, now) }.filter { ada.insert($0.title).inserted }.map { [inti($0.title), pukul($0.hour, $0.minute), ""] }))
        }
        return nil
    }

    // MARK: Bekal untuk Claude

    /// Ringkasan seluruh isi Jagaku, supaya Claude bisa menjawab pertanyaan yang tidak dikenali di sini.
    static func ringkasan(_ c: AppConfig = Store.shared.config, now: Date = Date()) -> String {
        let x = Calendar.current.dateComponents([.year, .month, .day, .weekday, .hour, .minute], from: now)
        var o = ["Sekarang \(namaHari(x.weekday!)) \(keyFmt.string(from: now)) jam \(pukul(x.hour!, x.minute!)). Kota sholat \(c.prayer.city)."]
        func hr(_ d: [Int]) -> String { d.count == 7 ? "tiap hari" : d.map { String(namaHari($0).prefix(3)) }.joined(separator: "/") }
        o.append("JADWAL: " + c.reminders.sorted { $0.hour * 60 + $0.minute < $1.hour * 60 + $1.minute }.prefix(90).map { "\(pukul($0.hour, $0.minute)) \($0.title) [\($0.date ?? hr($0.days))\($0.enabled ? "" : ", mati")]" + ($0.message.isEmpty ? "" : " " + $0.message.prefix(140)) }.joined(separator: " | "))
        o.append("PROGRAM GYM: " + c.gymPlans.map { "\($0.name) [\(hr($0.days)) \(pukul($0.hour, $0.minute))]: " + $0.exercises.map { "\($0.name) \($0.sets)x\($0.reps)" }.joined(separator: ", ") }.joined(separator: " | "))
        o.append("TUGAS: " + c.todos.prefix(40).map { "\($0.title)\($0.due.isEmpty ? "" : " (\($0.due))")\($0.isDone(today: keyFmt.string(from: now)) ? " selesai" : "")" }.joined(separator: " | "))
        if let b = c.budget {
            let ym = String(Anggaran.tgl(now).prefix(7))
            o.append("BELANJA: " + b.lists.map { l in "\(l.name) \(Anggaran.tgl(Anggaran.tanggal(l, now: now))): " + l.items.map { "\($0.n) \(Anggaran.rp($0.p))" }.joined(separator: ", ") }.joined(separator: " | "))
            o.append("UANG \(ym): " + Anggaran.kategori.map { "\($0.nama) keluar \(Anggaran.rp(b.keluar(ym)[$0.id] ?? 0)) budget \(Anggaran.rp(b.budget($0.id, ym)))" }.joined(separator: ", ") + ". Catatan: " + b.log.suffix(25).map { "\($0.d) \(Anggaran.nama($0.k)) \(Anggaran.rp($0.a)) \($0.n)" }.joined(separator: " | "))
        }
        let l = c.gymLogs.filter { $0.type == "body" }.sorted { $0.date > $1.date }.prefix(6).map { "\($0.date) \(angkaId($0.weight)) kg pinggang \(angkaId($0.waist))" }
        if !l.isEmpty { o.append("BADAN: tinggi \(angkaId(c.body.height)) cm; " + l.joined(separator: " | ")) }
        if !c.homework.isEmpty { o.append("PR/UJIAN: " + c.homework.filter { !$0.done }.prefix(20).map { "\($0.subject) \($0.title) (\($0.due))" }.joined(separator: " | ")) }
        return bekalPenting(c, now) + "\n" + bekalLayar(c, now) + "\n" + String(o.joined(separator: "\n").prefix(14000))
    }
}
