import Foundation

// MARK: - Mengubah isi Jagaku yang lain: gerakan gym, menu, tugas, PR, badan, catatan uang, pengaturan
// Semua bisa dibatalkan dengan "batalkan".

extension AppCommand {
    private static let kataUbah = "ubah|ubahin|ganti|gantiin|atur|set|jadikan|jadiin"
    private static let kataHapus = "hapus|hapusin|hapuskan|buang|hilangkan"
    private static let kataTambah = "tambah|tambahin|tambahkan|masukkan|masukin"

    private static func angkaDes(_ s: String?) -> Double? { s.flatMap { Double($0.replacingOccurrences(of: ",", with: ".")) } }

    /// "3 set 10 repetisi 20 kilo"
    static func takaran(_ t: String) -> (set: Int?, rep: Int?, kg: Double?, sisa: String) {
        var x = " " + t + " ", s: Int?, r: Int?, k: Double?
        if let g = grup(x, #" (\d+(?:,\d+)?) ?(?:kg|kilo|kilogram|kilonya) "#) { k = angkaDes(g[1]); x = buang(x, #" (dengan |beban |bebannya )*\d+(?:,\d+)? ?(?:kg|kilo|kilogram|kilonya) "#) }
        if let g = grup(x, #" (\d+) ?(?:x|kali) ?(\d+) "#) { s = Int(g[1]!); r = Int(g[2]!); x = buang(x, #" (\d+) ?(?:x|kali) ?(\d+)( kali| repetisi| rep)? "#) }
        if let g = grup(x, #" (\d+) ?(?:set|setnya|sets) "#) { s = Int(g[1]!); x = buang(x, #" (\d+) ?(?:set|setnya|sets) "#) }
        if let g = grup(x, #" (\d+) ?(?:repetisi|reps?|kali|ulangan) "#) { r = Int(g[1]!); x = buang(x, #" (\d+) ?(?:repetisi|reps?|kali|ulangan) "#) }
        return (s.map { min(20, max(1, $0)) }, r.map { min(200, max(1, $0)) }, k, rapat(x))
    }
    private static func sebutTakaran(_ e: GymExercise) -> String { "\(e.sets) set \(e.reps) repetisi" + (e.weight > 0 ? " \(desimal(e.weight)) kilo" : "") }

    static func ubahData(_ c: inout AppConfig, _ t: String, _ raw: String, _ now: Date) -> Hasil? {
        if let h = ubahPengaturan(&c, t, raw) { return h }
        if let h = ubahBadan(&c, t) { return h }
        if let h = ubahGerakan(&c, t, raw, now) { return h }
        if let h = ubahMenu(&c, t, raw, now) { return h }
        if let h = ubahTugas(&c, t, raw, now) { return h }
        if let h = ubahUang(&c, t) { return h }
        if let h = ubahPR(&c, t, raw, now) { return h }
        // "hari Sabtu tidur jam 11 malam": nama jadwalnya persis sama, jadi maksudnya mengganti jamnya
        if let j = jam(t), j.jelas, let h = hari(t, now: now), !cocokPola(t, kataPerintah), !ada(t, "apa|ada|berapa|kapan|alarm|ingatkan|jadwal") {
            let q = kata(tanpaWaktu(t)), r = c.reminders.filter { !q.isEmpty && Set(kata($0.title)) == Set(q) }
            if !r.isEmpty { return ubahJadwal(&c, "ubah \(r[0].title.lowercased()) hari \(nHari[h.wd - 1]) jadi jam \(pukul(j.h, j.m))", raw, now) }
        }
        return nil
    }

    // MARK: Pengaturan

    private static func ubahPengaturan(_ c: inout AppConfig, _ t: String, _ raw: String) -> Hasil? {
        let nyala = cocokPola(t, #"^(nyalakan|nyalain|hidupkan|aktifkan|aktifin|pakai|mulai) "#), mati = cocokPola(t, #"^(matikan|matiin|nonaktifkan|hentikan) "#)
        if nyala || mati {
            let k = nyala ? "aku nyalakan" : "aku matikan"
            if cocokPola(t, #"(ramadhan|ramadan|romadhon|romadon|puasa ramadhan)$"#) { c.prayer.ramadhanMode = nyala; return Hasil("Oke, mode Ramadhan \(k).", lengkap: true) }
            if cocokPola(t, #"(lokasi otomatis|ikuti lokasi)$"#) { c.prayer.autoLocation = nyala; return Hasil("Oke, lokasi otomatis \(k).", lengkap: true) }
            if cocokPola(t, #"(tepuk|tepuk tangan|tepukan)$"#) { return Hasil("Oke, panggilan tepuk tangan \(k).", lengkap: true, efek: { UserDefaults.standard.set(nyala, forKey: "voice.clap") }) }
        }
        let u = cocokPola(t, "^(\(kataUbah)|bikin|buat|lama|durasi) ")
        if u, ada(t, "lama|durasi|panjang"), ada(t, "alarm|alarmnya|bunyi alarm"), let g = grup(t, #"(\d+) (detik|menit)$"#), let n = Double(g[1]!) {
            let d = n * (g[2] == "menit" ? 60 : 1); guard (5...600).contains(d) else { return Hasil("Lama bunyi alarm antara 5 detik sampai 10 menit.", jawab: true) }
            c.general.alarmSeconds = d; return Hasil("Oke, alarm berbunyi \(PengaturWaktu.sebut(d)).", lengkap: true)
        }
        if cocokPola(t, #"sahur.*\d+ menit"#), let n = Int(grup(t, #"(\d+) menit"#)![1]!), (10...180).contains(n) { c.prayer.sahurMinutes = n; return Hasil("Oke, alarm sahur \(n) menit sebelum Subuh.", lengkap: true) }
        if u, let g = grup(t, #"(?:tanggal )?hijriah?(?:nya)? .*?(maju|mundur|tambah|kurang|plus|minus) (\d)"#), let n = Int(g[2]!), n <= 2 {
            c.prayer.hijriOffset = ["mundur", "kurang", "minus"].contains(g[1]!) ? -n : n; return Hasil("Oke, tanggal Hijriah aku koreksi \(c.prayer.hijriOffset > 0 ? "maju" : "mundur") \(n) hari.", lengkap: true)
        }
        if let g = grup(t, "^(?:\(kataUbah)) (?:sapaan|sapaannya|salam|sapaanku)(?: jadi| ke| dengan| menjadi)? (.+)$"), let s = g[1] {
            let n = String(asli(s, in: raw).prefix(40)); return Hasil("Oke, sapaannya jadi \(n).", kartu: Kartu(judul: n, sub: "Sapaan baru"), efek: { UserDefaults.standard.set(n, forKey: "voice.greeting") })
        }
        if let g = grup(t, #"^(kecilkan|kecilin|pelankan|pelanin|besarkan|besarin|keraskan|kerasin|naikkan|turunkan) (?:volume |suara )?efek(?: suara| suaranya)?$"#) {
            let naik = cocokPola(g[1]!, "^(besar|keras|naik)")
            return Hasil("Oke, efek suara aku \(naik ? "keraskan" : "kecilkan").", lengkap: true, efek: {
                let d = UserDefaults.standard, v = d.object(forKey: "bunyi.volume") as? Double ?? 0.6; d.set(min(1, max(0.1, v + (naik ? 0.2 : -0.2))), forKey: "bunyi.volume") })
        }
        if let g = grup(t, #"tema widget(?: jadi| ke| menjadi)? (otomatis|auto|jaga|hijau|ungu|bata|kaca)$"#) { let v = g[1] == "otomatis" ? "auto" : g[1]!; c.general.widgetTheme = v; return Hasil("Oke, tema widget jadi \(g[1]!).", lengkap: true) }
        return nil
    }

    // MARK: Badan

    private static func ubahBadan(_ c: inout AppConfig, _ t: String) -> Hasil? {
        if !ada(t, "berapa"), let g = grup(t, #"^(?:(?:ubah|ganti|catat|set|atur) )?(?:tinggi|tinggi badan)(?:ku|nya)?(?: badan(?:ku)?)?(?: aku| saya)?(?: jadi| sekarang)* (\d{3})(?: cm| senti\w*)?$"#), let v = Double(g[1]!), (100...230).contains(v) {
            c.body.height = v; return Hasil("Dicatat, tinggi badan \(Int(v)) sentimeter.", lengkap: true)
        }
        if let g = grup(t, #"tahun lahir(?:ku|nya)?(?: aku| saya)?(?: jadi)? ((?:19|20)\d\d)$"#), let v = Int(g[1]!) { c.body.birthYear = v; return Hasil("Dicatat, tahun lahir \(v).", lengkap: true) }
        if let g = grup(t, #"^(?:(?:ubah|ganti|set|atur) )?(?:target|tujuan)(?:ku|nya)?(?: badan(?:ku)?| berat(?: badan)?(?:ku)?| gym| latihan)*(?: aku)?(?: ganti| ubah)?(?: jadi| ke| menjadi)? (turun|turunkan|kurus|menurunkan|naik|naikkan|tambah otot|nambah otot|bulking|cutting|jaga|tetap|stabil)( .*)?$"#) {
            let k = g[1]!, v = cocokPola(k, "^(turun|kurus|menurun|cutting)") ? "turun" : cocokPola(k, "^(jaga|tetap|stabil)") ? "jaga" : "naik"
            c.body.goal = v; return Hasil("Oke, target badan sekarang \(["turun": "turunkan lemak", "naik": "tambah otot", "jaga": "jaga berat"][v]!).", lengkap: true)
        }
        return nil
    }

    // MARK: Gerakan gym

    private static func ubahGerakan(_ c: inout AppConfig, _ t: String, _ raw: String, _ now: Date) -> Hasil? {
        let gerak = ada(t, "gerakan|gerakannya|latihan|exercise"), x = takaran(t), ukur = x.set != nil || x.rep != nil || x.kg != nil
        let semua = Array(Set(c.gymPlans.flatMap { $0.exercises.map(\.name) }))
        guard gerak || ukur, !semua.isEmpty else { return nil }
        func cari(_ s: String) -> [String] { terbaik(semua, kataGerak(s)) { $0 } }
        /// "push", "hari senin", "legs" → program yang dimaksud
        func program(_ s: String) -> [Int] {
            if let h = hari(s, now: now) { let y = c.gymPlans.indices.filter { c.gymPlans[$0].days.contains(h.wd) }; if !y.isEmpty { return y } }
            let q = s.split(separator: " ").map(String.init); return c.gymPlans.indices.filter { i in let n = c.gymPlans[i].name.lowercased().split(separator: " ").map(String.init); return q.contains { a in n.contains { mirip(a, $0) } } }
        }
        // tambah gerakan
        if gerak, cocokPola(t, "^(\(kataTambah)) "), let g = grup(x.sisa, "^(?:\(kataTambah)) (?:gerakan |latihan |exercise )(.+?) (?:ke|di|buat|untuk|pada) (?:program |jadwal |latihan |gym |hari )*(.+)$") {
            guard let i = program(g[2]!).first else { return Hasil("Program \(g[2]!) tidak ada. Pilihannya: \(daftar(c.gymPlans.map(\.name))).", jawab: true) }
            let n = asli(g[1]!, in: raw), e = GymExercise(name: n, sets: x.set ?? 2, reps: x.rep ?? 10, weight: x.kg ?? 0)
            c.gymPlans[i].exercises.append(e); return Hasil("Oke, \(n) \(sebutTakaran(e)) masuk ke \(c.gymPlans[i].name).", lengkap: ukur)
        }
        if gerak, cocokPola(t, "^(\(kataTambah)) (gerakan|latihan|exercise) ") { return Hasil("Mau dimasukkan ke program mana? Misalnya: tambah gerakan plank ke Push 3 set 10 repetisi.", jawab: true) }
        // hapus gerakan
        if cocokPola(t, "^(\(kataHapus)) (gerakan|latihan|exercise) ") {
            let g = grup(t, #" (?:dari|di) (?:program |hari |latihan )*(.+)$"#), y = cari(buang(buang(t, "^(\(kataHapus)) (gerakan|latihan|exercise) ", ""), #" (?:dari|di) .+$"#, ""))
            guard let n = y.first else { return Hasil("Gerakan itu tidak kutemukan.", jawab: true) }
            if y.count > 1 { return Hasil("Yang mana: \(y.sorted().prefix(4).joined(separator: ", "))?", jawab: true) }
            let p = g.map { program($0[1]!) } ?? Array(c.gymPlans.indices), kena = p.filter { i in c.gymPlans[i].exercises.contains { $0.name == n } }
            guard !kena.isEmpty else { return Hasil("\(n) tidak ada di program itu.", jawab: true) }
            let nm = kena.map { c.gymPlans[$0].name }; for i in kena { c.gymPlans[i].exercises.removeAll { $0.name == n } }
            return Hasil("Oke, \(n) aku hapus dari \(daftar(nm)).", lengkap: g != nil)
        }
        // ganti gerakan
        if let g = grup(t, "^(?:\(kataUbah)) (?:nama )?(?:gerakan|latihan|exercise) (.+?) (?:jadi|menjadi|dengan|ke) (.+)$"), !ukur, let n = cari(g[1]!).first {
            let b = asli(g[2]!, in: raw); for i in c.gymPlans.indices { for j in c.gymPlans[i].exercises.indices where c.gymPlans[i].exercises[j].name == n { c.gymPlans[i].exercises[j].name = b } }
            return Hasil("Oke, \(n) diganti \(b).")
        }
        guard ukur else { return nil }
        // catat hasil latihan
        if cocokPola(t, "^(catat|catet|simpan|aku|tadi|barusan|sudah|udah|habis) "), x.rep != nil || x.set != nil {
            let s = buang(x.sisa, #"(^|\s)(catat|catet|simpan|aku|tadi|barusan|sudah|udah|habis|latihan|gerakan|beban|bebannya|hari ini)(?=\s|$)"#), y = cari(s)
            let n = y.first ?? (rapat(s).isEmpty ? nil : asli(rapat(s), in: raw)); guard let nama = n else { return nil }
            guard y.count < 2 else { return Hasil("Yang mana: \(y.sorted().prefix(4).joined(separator: ", "))?", jawab: true) }
            let k = keyFmt.string(from: now), wd = Calendar.current.component(.weekday, from: now), e = c.gymPlans.flatMap(\.exercises).first { $0.name == nama }
            let baru = GymLogExercise(name: nama, sets: Array(repeating: GymSet(r: x.rep ?? e?.reps ?? 10, w: x.kg ?? e?.weight ?? 0), count: x.set ?? 1))
            if let i = c.gymLogs.lastIndex(where: { $0.type == "workout" && $0.date == k }) {
                if let j = c.gymLogs[i].ex.firstIndex(where: { $0.name == nama }) { c.gymLogs[i].ex[j].sets += baru.sets } else { c.gymLogs[i].ex.append(baru) }
            } else {
                var l = GymLog(); l.date = k; l.ex = [baru]; let p = c.gymPlans.first { $0.exercises.contains { $0.name == nama } && $0.days.contains(wd) } ?? c.gymPlans.first { $0.days.contains(wd) }
                l.planId = p?.id.uuidString.lowercased(); l.planName = p?.name; c.gymLogs.append(l)
            }
            return Hasil("Dicatat, \(nama) \(baru.sets.count) set \(baru.sets[0].r) repetisi" + (baru.sets[0].w > 0 ? " \(desimal(baru.sets[0].w)) kilo." : "."), lengkap: x.set != nil && x.rep != nil && x.kg != nil)
        }
        // ubah takaran
        if cocokPola(t, "^(\(kataUbah)|naikkan|naikin|turunkan|turunin|tambah|kurangi) ") {
            let s = buang(x.sisa, "(^|\\s)(\(kataUbah)|naikkan|naikin|turunkan|turunin|tambah|kurangi|beban|bebannya|gerakan|latihan|jadi|menjadi|ke|set|repetisi)(?=\\s|$)"), y = cari(s)
            guard let n = y.first else { return nil }
            if y.count > 1 { return Hasil("Yang mana: \(y.sorted().prefix(4).joined(separator: ", "))?", jawab: true) }
            var contoh: GymExercise?
            for i in c.gymPlans.indices { for j in c.gymPlans[i].exercises.indices where c.gymPlans[i].exercises[j].name == n {
                if let v = x.set { c.gymPlans[i].exercises[j].sets = v }; if let v = x.rep { c.gymPlans[i].exercises[j].reps = v }; if let v = x.kg { c.gymPlans[i].exercises[j].weight = v }
                contoh = c.gymPlans[i].exercises[j] } }
            return contoh.map { Hasil("Oke, \(n) sekarang \(sebutTakaran($0)).", lengkap: true) }
        }
        return nil
    }
    private static func kataGerak(_ s: String) -> [String] { s.lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count > 1 && !["dari", "ke", "yang", "di", "gerakan", "nya"].contains($0) } }

    // MARK: Menu dan isi jadwal

    private static func ubahMenu(_ c: inout AppConfig, _ t: String, _ raw: String, _ now: Date) -> Hasil? {
        guard let g = grup(t, "^(?:\(kataUbah)|isi) ((?:menu |isi |catatan |keterangan |lauk )*)(.+?) (?:jadi|menjadi|dengan|pakai|isinya) (.+)$"), let kiri = g[2], let kanan = g[3] else { return nil }
        let jelas = !(g[1] ?? "").isEmpty
        guard jelas || cocokPola(kiri, "^(sarapan|makan|camilan|cemilan)"), jam(kanan) == nil, uang(kanan) == nil || jelas, hari(kanan, now: now) == nil, !cocokPola(kiri, "^(nama|judul|harga|budget|tugas) ") else { return nil }
        let q = kata(tanpaWaktu(kiri)), h = hari(kiri, now: now), semua = ada(kiri, "tiap|setiap|semua")
        let y = terbaik(c.reminders.filter { r in h.map { x in r.date.map { $0 == keyFmt.string(from: x.tgl) } ?? r.days.contains(x.wd) } ?? true }, q) { $0.title }
        guard let f = y.first else { return jelas ? Hasil("Jadwal \(kiri) tidak kutemukan.", jawab: true) : nil }
        if Set(y.map(\.title)).count > 1 { return Hasil("Yang mana: \(Set(y.map { inti($0.title) }).sorted().prefix(5).joined(separator: ", "))?", jawab: true) }
        if h == nil, !semua, y.count > 1 { return Hasil("Untuk hari apa? Misalnya: ubah menu \(inti(f.title).lowercased()) hari Senin jadi \(kanan). Untuk semuanya, bilang tiap hari.", jawab: true) }
        let isi = asli(kanan, in: raw)
        for r in y {
            guard let i = c.reminders.firstIndex(where: { $0.id == r.id }) else { continue }
            if let wd = h?.wd, r.date == nil, r.days.count > 1 {   // jadwal beberapa hari: hanya hari yang disebut
                var b = r; b.id = UUID(); b.days = [wd]; b.message = isi; b.updatedAt = 0; c.reminders[i].days.removeAll { $0 == wd }; c.reminders.append(b)
            } else { c.reminders[i].message = isi }
        }
        return Hasil("Oke, \(inti(f.title)) \(h.map { "tiap " + namaHari($0.wd) } ?? (y.count > 1 ? "tiap hari" : "")) jadi \(isi).".replacingOccurrences(of: "  ", with: " "), kartu: Kartu(judul: inti(f.title), sub: h.map { "Tiap " + namaHari($0.wd) } ?? "", jenis: "teks", baris: isi.components(separatedBy: CharacterSet(charactersIn: ",")).flatMap { $0.components(separatedBy: " dan ") }.map { s in let z = s.trimmingCharacters(in: .whitespaces); return [z.prefix(1).uppercased() + z.dropFirst(), "", ""] }))
    }

    // MARK: Tugas

    private static func ubahTugas(_ c: inout AppConfig, _ t: String, _ raw: String, _ now: Date) -> Hasil? {
        guard let g = grup(t, "^(?:\(kataUbah)|geser|pindah|pindahkan|pindahin|undur|mundurkan|majukan) (nama |judul )?(?:tugas|todo) (.+) (?:jadi|menjadi|ke) (.+)$") else { return nil }
        let y = terbaik(c.todos.filter { !$0.done }, kata(g[2]!)) { $0.title }
        guard let f = y.first, let i = c.todos.firstIndex(where: { $0.id == f.id }) else { return Hasil("Tugas itu tidak kutemukan.", jawab: true) }
        if y.count > 1 { return Hasil("Yang mana: \(y.prefix(4).map(\.title).joined(separator: ", atau "))?", jawab: true) }
        let h = hari(g[3]!, now: now), j = jam(g[3]!)
        if g[1] == nil, h != nil || j != nil {
            let lama = f.due.split(separator: " ").map(String.init), tg = h.map { keyFmt.string(from: $0.tgl) } ?? lama.first ?? keyFmt.string(from: now)
            c.todos[i].due = tg + (j.map { String(format: " %02d:%02d", $0.h, $0.m) } ?? (lama.count > 1 ? " " + lama[1] : ""))
            return Hasil("Oke, tugas \(f.title) jadi \(sebutHari(keyFmt.date(from: tg) ?? now, now: now))" + (j.map { " jam \(pukul($0.h, $0.m))" } ?? "") + ".", lengkap: true)
        }
        let n = asli(g[3]!, in: raw); c.todos[i].title = n
        return Hasil("Oke, tugas \(f.title) sekarang namanya \(n).")
    }

    // MARK: Catatan pengeluaran

    private static func ubahUang(_ c: inout AppConfig, _ t: String) -> Hasil? {
        guard let b = c.budget, let g = grup(t, "^(\(kataHapus)|\(kataUbah)) (?:catatan |data )?(?:pengeluaran|pengeluarannya|catatan uang)(?: (.+?))??(?: jadi (.+))?$") else { return nil }
        let hapus = cocokPola(g[1]!, "^(\(kataHapus))$"), q = kata(g[2] ?? "")
        // yang terakhir dicatat, atau yang namanya disebut
        let i = q.isEmpty || cocokPola(g[2] ?? "", "(terakhir|tadi|barusan)") ? b.log.indices.last : b.log.indices.last { j in let s = kata(b.log[j].n + " " + Anggaran.nama(b.log[j].k)); return q.contains { a in s.contains { mirip(a, $0) } } }
        guard let k = i else { return Hasil("Catatan pengeluaran itu tidak kutemukan.", jawab: true) }
        let l = b.log[k], n = l.n.isEmpty ? Anggaran.nama(l.k) : l.n
        if hapus { c.budget!.log.remove(at: k); return Hasil("Oke, pengeluaran \(n) \(Anggaran.rp(l.a)) aku hapus.", lengkap: !q.isEmpty) }
        guard let u = uang(g[3] ?? "") else { return Hasil("Jadi berapa? Misalnya: ubah pengeluaran \(n) jadi 180 ribu.", jawab: true) }
        c.budget!.log[k].a = u.n; return Hasil("Oke, pengeluaran \(n) jadi \(Anggaran.rp(u.n)).", lengkap: u.pas)
    }

    // MARK: PR dan ujian

    private static func ubahPR(_ c: inout AppConfig, _ t: String, _ raw: String, _ now: Date) -> Hasil? {
        guard let g = grup(t, #"^(tambah|tambahkan|tambahin|catat|ada|buat|hapus|selesai|centang|selesaikan)(?: ada)? (pr|ujian|ulangan|tugas sekolah) (.+)$"#) else { return nil }
        if ["hapus", "selesai", "centang", "selesaikan"].contains(g[1]!) {
            let y = terbaik(c.homework.filter { !$0.done }, kata(tanpaWaktu(g[3]!))) { $0.subject + " " + $0.title }
            guard let f = y.first, let i = c.homework.firstIndex(where: { $0.id == f.id }) else { return Hasil("PR atau ujian itu tidak kutemukan.", jawab: true) }
            if g[1] == "hapus" { c.homework.remove(at: i) } else { c.homework[i].done = true }
            return Hasil("Oke, \(f.kindLabel) \(f.subject) \(g[1] == "hapus" ? "aku hapus" : "selesai").", lengkap: true)
        }
        let h = hari(t, now: now)?.tgl ?? Calendar.current.date(byAdding: .day, value: 1, to: now)!, w = tanpaWaktu(g[3]!).split(separator: " ").map(String.init)
        guard let m = w.first else { return Hasil("Pelajarannya apa?", jawab: true) }
        let sub = m.prefix(1).uppercased() + m.dropFirst(), jd = w.count > 1 ? asli(w.dropFirst().joined(separator: " "), in: raw) : ""
        let x = Homework(profileId: c.schools.first?.id.uuidString.lowercased() ?? "", subject: sub, title: jd, kind: g[2] == "pr" ? "pr" : g[2] == "tugas sekolah" ? "tugas" : "ujian", due: keyFmt.string(from: h))
        c.homework.append(x)
        return Hasil("Oke, \(x.kindLabel) \(sub) untuk \(sebutHari(h, now: now)) aku catat.")
    }

    // MARK: Perubahan bebas dari Claude (baris "DATA: {json}")

    /// Bagian data dan kolom pengenalnya. Selain ini tidak bisa disentuh.
    private static let bagian = ["reminders": "title", "todos": "title", "gymPlans": "name", "gymLogs": "date", "homework": "title", "schools": "name", "prayer": "", "general": "", "notifications": "", "body": "", "budget": ""]
    static let skema = """
    reminders{title,hour,minute,days[1=Minggu..7=Sabtu],date"yyyy-MM-dd" atau tidak ada,message(menu/isi),note,enabled} todos{title,due"yyyy-MM-dd HH:mm",important,daily,done} \
    gymPlans{name,days,hour,minute,exercises[{name,sets,reps,weight}]} gymLogs{type"workout"|"body",date,ex[{name,sets[{r,w}]}],weight,waist} homework{subject,title,kind"pr"|"ujian",due,done} \
    prayer{enabled,minutesBefore,puasaSunnah,ramadhanMode,sahurMinutes,hijriOffset} body{height,birthYear,goal"turun"|"jaga"|"naik"} general{alarmSeconds,focusMinutes,breakMinutes,screenBanner,widgetToday,widgetPrayer} \
    budget{lists[{id,name,day,items[{n,p}]}],plan{kategori{"yyyy-MM":rupiah}},log[{k,a,d,n}]}
    """

    /// Satu perubahan: {"aksi":"ubah|tambah|hapus","bagian":"reminders","cari":{"title":"Tidur"},"isi":{"hour":22}}
    static func tambal(_ json: String, now: Date = Date()) -> String? {
        guard let o = (try? JSONSerialization.jsonObject(with: Data(json.utf8))) as? [String: Any], let aksi = o["aksi"] as? String, let bg = o["bagian"] as? String, let kunci = bagian[bg] else { return nil }
        let lama = Store.shared.config, isi = o["isi"] as? [String: Any] ?? [:], cari = o["cari"] as? [String: Any] ?? [:]
        guard let e = try? JSONEncoder().encode(lama), var akar = (try? JSONSerialization.jsonObject(with: e)) as? [String: Any] else { return nil }
        func gabung(_ a: inout [String: Any], _ b: [String: Any]) { for (k, v) in b where k != "id" && k != "updatedAt" { if var x = a[k] as? [String: Any], let y = v as? [String: Any] { gabung(&x, y); a[k] = x } else { a[k] = v } } }
        func sama(_ x: [String: Any]) -> Bool { cari.allSatisfy { k, v in
            if let s = v as? String { let z = "\(x[k] ?? "")"; return k == kunci ? inti(z).caseInsensitiveCompare(inti(s)) == .orderedSame : z == s }
            return (x[k] as? NSObject) == (v as? NSObject) } }
        var kena = 0, harap = 0
        if kunci.isEmpty {
            guard aksi == "ubah", var x = akar[bg] as? [String: Any], !isi.isEmpty else { return nil }
            gabung(&x, isi); akar[bg] = x; kena = 1
        } else {
            guard var a = akar[bg] as? [[String: Any]] else { return nil }
            switch aksi {
            case "tambah": guard !isi.isEmpty else { return nil }; var x = isi; x["id"] = UUID().uuidString; a.append(x); kena = 1
            case "ubah": guard !cari.isEmpty, !isi.isEmpty else { return nil }; for i in a.indices where sama(a[i]) { gabung(&a[i], isi); kena += 1 }
            case "hapus": guard !cari.isEmpty else { return nil }; let n = a.count; a.removeAll(where: sama); kena = n - a.count
            default: return nil
            }
            harap = a.count; akar[bg] = a
        }
        guard kena > 0, let d = try? JSONSerialization.data(withJSONObject: akar), var c = try? JSONDecoder().decode(AppConfig.self, from: d) else { return nil }
        // pembacanya longgar: pastikan tidak ada bagian yang diam-diam hilang sebelum disimpan
        func n(_ x: AppConfig) -> [String: Int] { ["reminders": x.reminders.count, "todos": x.todos.count, "gymPlans": x.gymPlans.count, "gymLogs": x.gymLogs.count, "homework": x.homework.count, "schools": x.schools.count] }
        var m = n(lama); if !kunci.isEmpty { m[bg] = harap }
        guard n(c) == m, (lama.budget == nil) == (c.budget == nil) else { return nil }
        c.prayer.fajrAngle = lama.prayer.fajrAngle; c.prayer.ishaAngle = lama.prayer.ishaAngle
        guard berubah(lama, c) else { return nil }
        Store.shared.config = c; urung = (lama, c)
        return "\(kena) data diubah."
    }
}
