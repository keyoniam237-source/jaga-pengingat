import Foundation

// MARK: - Perintah suara untuk isi Jagaku sendiri
// Dikerjakan langsung di aplikasi, tanpa Claude. Mesin ini murni: menerima AppConfig + kalimat,
// mengembalikan perubahan dan jawabannya, jadi bisa dicoba dulu (dry run) saat kalimat masih diucapkan.

enum AppCommand {
    /// Jawaban yang ditampilkan sebagai satu slide di layar utama. baris = [teks, jam/harga, gaya: "" | "on" | "cek"]
    struct Kartu { var judul: String; var sub = ""; var jenis = ""; var baris: [[String]] = [] }

    struct Hasil {
        var say: String
        /// kalimatnya sudah pasti selesai, boleh langsung dikerjakan tanpa menunggu diam lama
        var lengkap = false
        /// jawaban atas pertanyaan, atau minta diulang: perlu disampaikan walau mode senyap
        var jawab = false
        /// halaman yang dibuka: nama Page, "belanja", "utama", atau "menu"
        var buka: String?
        /// percakapan selesai, tidak perlu mendengarkan lagi
        var tutup = false
        var kartu: Kartu?
        /// kartu berikutnya, ditampilkan berurutan
        var susul: [Kartu] = []
        /// dibacakan dengan suara (hanya laporan pagi; jawaban lain cukup tulisan)
        var ucap: String?
        var efek: (() -> Void)?
        init(_ s: String, lengkap: Bool = false, jawab: Bool = false, buka: String? = nil, kartu: Kartu? = nil, efek: (() -> Void)? = nil) {
            say = s; self.kartu = kartu; self.lengkap = lengkap; self.jawab = jawab; self.buka = buka; self.efek = efek
        }
    }

    // Diisi aplikasi saat mulai.
    static var bukaHalaman: ((String) -> Void)?
    static var fokus: ((Bool) -> Void)?
    static var sinkron: (() -> Void)?
    /// Jadwal terakhir yang dibuat lewat suara, untuk perintah "pindahkan jadwal tadi ke tugas".
    static var lastReminderID: UUID?
    static var urung: (dari: AppConfig, ke: AppConfig)?

    // MARK: Pintu masuk

    static func handle(_ raw: String, now: Date = Date()) -> String? { jalankan(raw, now: now)?.say }

    static func jalankan(_ raw: String, now: Date = Date()) -> Hasil? {
        let store = Store.shared, lama = store.config
        if mintaBatal(rapikan(raw)) {
            guard let u = urung else { return Hasil("Belum ada perubahan yang bisa dibatalkan.", jawab: true) }
            var c = lama; kembalikan(&c, dari: u.dari, ke: u.ke)
            store.config = c; urung = nil
            return Hasil("Oke, perubahan tadi aku batalkan.", lengkap: true)
        }
        var c = lama
        guard let h = olah(&c, raw, now: now) else { return nil }
        if berubah(lama, c) { store.config = c; urung = (lama, c) }
        h.efek?()
        if let b = h.buka { bukaHalaman?(b) }
        return h
    }

    /// Dipakai saat kalimat masih diucapkan: apakah perintahnya sudah dikenali dan utuh?
    static func sudahLengkap(_ raw: String, now: Date = Date()) -> Bool {
        let t = rapikan(raw)
        if menggantung(t) { return false }
        if mintaBatal(t) { return true }
        if !t.contains(" ") { return false }   // satu kata ("jadwal") hampir selalu masih berlanjut
        var c = Store.shared.config
        let id = lastReminderID, tt = tanyaTerakhir; defer { lastReminderID = id; tanyaTerakhir = tt }
        return olah(&c, raw, now: now)?.lengkap ?? false
    }

    /// Kalimat berakhir di kata sambung, jadi pasti masih berlanjut.
    static func menggantung(_ s: String) -> Bool {
        let w = rapikan(s).split(separator: " ").last.map(String.init) ?? ""
        return ["dan", "terus", "lalu", "untuk", "buat", "jam", "pukul", "ke", "jadi", "menjadi", "di", "dari", "yang", "hari", "tanggal",
                "setengah", "tiap", "setiap", "dengan", "sama", "harga", "harganya", "eh", "em", "hmm", "anu", "itu"].contains(w)
    }

    /// Nama-nama milik pemilik, supaya pengenal suara lebih gampang menangkapnya.
    static func kosakata() -> [String] {
        let c = Store.shared.config
        var out = ["Hai Jaga", "Jagaku", "timer", "stopwatch", "alarm", "analisis", "ngopi", "belanja", "budget", "centang", "geser", "batalkan", "Push", "Pull", "Legs", "Upper", "Lower", "contoh gerakan pull", "contoh gerakan push", "contoh gerakan legs", "cuaca besok", "Ramadhan", "Idul Fitri", "Idul Adha", "imsak", "sahur", "Nisfu Sya'ban", "tanggal merah", "cek semua"]
        out += c.gymPlans.flatMap { p in p.exercises.map { Gerakan.rapikan($0.name) } }
        out += c.reminders.map { inti($0.title) } + c.todos.filter { !$0.done }.map(\.title)
        out += (c.budget?.lists ?? []).flatMap { $0.items.map { kunciBarang($0.n).joined(separator: " ") } }
        var ada = Set<String>()
        return Array(out.filter { !$0.isEmpty && $0.count < 40 && ada.insert($0.lowercased()).inserted }.prefix(100))
    }

    // MARK: Batalkan perubahan terakhir (hanya bagian yang diubah perintah itu)

    static func berubah(_ a: AppConfig, _ b: AppConfig) -> Bool {
        a.reminders != b.reminders || a.todos != b.todos || a.gymPlans != b.gymPlans || a.gymLogs != b.gymLogs ||
        a.prayer != b.prayer || a.budget != b.budget || a.general != b.general || a.notifications != b.notifications ||
        a.homework != b.homework || a.schools != b.schools || a.body != b.body
    }
    static func balik<T: Syncable>(_ arr: inout [T], _ dari: [T], _ ke: [T]) {
        for o in dari where !ke.contains(where: { $0.id == o.id && $0.sameContent(o) }) {
            if let i = arr.firstIndex(where: { $0.id == o.id }) { arr[i] = o } else { arr.append(o) }
        }
        arr.removeAll { x in ke.contains { $0.id == x.id } && !dari.contains { $0.id == x.id } }
    }
    static func kembalikan(_ c: inout AppConfig, dari: AppConfig, ke: AppConfig) {
        balik(&c.reminders, dari.reminders, ke.reminders); balik(&c.todos, dari.todos, ke.todos)
        balik(&c.gymPlans, dari.gymPlans, ke.gymPlans); balik(&c.gymLogs, dari.gymLogs, ke.gymLogs)
        balik(&c.homework, dari.homework, ke.homework); balik(&c.schools, dari.schools, ke.schools)
        if dari.body != ke.body { c.body = dari.body }
        if dari.prayer != ke.prayer { c.prayer = dari.prayer }
        if dari.budget != ke.budget { c.budget = dari.budget }
        if dari.general != ke.general { c.general = dari.general }
        if dari.notifications != ke.notifications { c.notifications = dari.notifications }
    }
    static func mintaBatal(_ t: String) -> Bool {
        cocokPola(t, #"^(tolong |coba |eh |oh )*(batalkan|batalin|batal|undo|urungkan|kembalikan|balikin)( aja| saja| yang| itu| tadi| barusan| perubahannya| perubahan| perintahnya| perintah| terakhir| dong| deh| ya| seperti semula| kayak semula)*$"#)
    }

    // MARK: Teks

    static let nHari = ["minggu", "senin", "selasa", "rabu", "kamis", "jumat", "sabtu"]
    static let nBulan = ["januari", "februari", "maret", "april", "mei", "juni", "juli", "agustus", "september", "oktober", "november", "desember"]
    static let keyFmt: DateFormatter = { let d = DateFormatter(); d.locale = Locale(identifier: "en_US_POSIX"); d.calendar = Calendar(identifier: .gregorian); d.dateFormat = "yyyy-MM-dd"; return d }()

    static func cocokPola(_ t: String, _ p: String) -> Bool { t.range(of: p, options: .regularExpression) != nil }
    static func buang(_ t: String, _ p: String, _ ganti: String = " ") -> String { t.replacingOccurrences(of: p, with: ganti, options: .regularExpression) }
    static func rapat(_ t: String) -> String { t.split(separator: " ").joined(separator: " ") }
    static func grup(_ t: String, _ p: String) -> [String?]? {
        guard let re = try? NSRegularExpression(pattern: p) else { return nil }
        let ns = t as NSString
        guard let m = re.firstMatch(in: t, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return (0..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? nil : ns.substring(with: m.range(at: $0)) }
    }
    static func ada(_ t: String, _ w: String) -> Bool { cocokPola(t, #"(^|\s)("# + w + #")(\s|$)"#) }

    /// Huruf kecil, tanpa tanda baca, angka yang diucapkan jadi digit, sapaan dibuang.
    static func rapikan(_ raw: String) -> String {
        var t = raw.lowercased().replacingOccurrences(of: "jum'at", with: "jumat").replacingOccurrences(of: "to-do", with: "todo")
            .replacingOccurrences(of: "to do", with: "todo").replacingOccurrences(of: "al-qur'an", with: "quran").replacingOccurrences(of: "al-quran", with: "quran")
            .replacingOccurrences(of: "alquran", with: "quran").replacingOccurrences(of: "rp", with: " ").replacingOccurrences(of: "\n", with: " ")
        t = buang(t, #"[,.!?;]+(\s|$)"#)
        t = buang(t, #"["“”]"#).replacingOccurrences(of: "-nya", with: "nya")
        t = angka(rapat(t))
        t = buang(t, #"(\d) koma (\d)"#, "$1,$2")
        // ejaan yang sering keluar dari pengenal suara
        t = buang(t, #"(^|\s)(solat|shalat|salat|sholad|sholah)(nya|ku)?(?=\s|$)"#, " sholat$3 ")
        if cocokPola(t, "gerakan|latihan|jadwal|program|jam berapa|hari ini|besok") { t = buang(t, #"(^|\s)(game|gim|jim|jym|gem|gymnya)(?=\s|$)"#, " gym ") }
        t = buang(t, #"(^|\s)reminders?(nya|ku)?(?=\s|$)"#, " pengingat$2 "); t = rapat(t)
        t = rapat(buang(t, #"(^|\s)(stop ?w(atch|acth|at|ats|ach|hats?|och|otch)|stop ?wach|setop ?wat(ch)?)(nya)?(?=\s|$)"#, " stopwatch "))
        if cocokPola(t, #"^(hari ini|besok|lusa|hari \w+)( aku| saya)?( ada)? (apa aja|apa saja|ngapain aja|ngapain)$"#) { t = "jadwal " + t }
        // "pengingatku hari ini apa aja" = minta isi jadwalnya
        if cocokPola(t, #"^\s*(pengingat|alarm)(ku|nya)?( aku| saya)?( (hari|besok|lusa|senin|selasa|rabu|kamis|jumat|sabtu|minggu)\b.*)? apa (aja|saja)"#) { t = buang(t, #"^\s*(pengingat|alarm)(ku|nya)?( aku| saya)?(?=\s)"#, "jadwal") }
        // campuran bahasa Inggris yang sering dipakai
        t = buang(t, #"(^|\s)(so |to me |my )*(show|tell) (to )?me "#, " tampilkan ")
        t = buang(t, #"(^|\s)(my schedule|schedule|my agenda)(?=\s|$)"#, " jadwal ")
        t = buang(t, #"(^|\s)(for )?today(?=\s|$)"#, " hari ini "); t = buang(t, #"(^|\s)(for )?tomorrow(?=\s|$)"#, " besok ")
        t = buang(t, #"(^|\s)(tunjukkan|tunjukan|tunjukin|perlihatkan|liatin|kasih lihat)(?=\s|$)"#, " tampilkan ")
        t = rapat(t)
        t = buang(t, #"^((halo|hallo|hai|hay|hey|hei|hi|oke|ok|ayo) )?(jaga|jagaku) "#, "")
        for _ in 0..<4 { t = buang(t, #"^(tolong|coba|dong|eh|oh|ya|oke|ok|terus|sekarang|bisa|aku mau|saya mau|aku pengen|aku ingin|mau)( tolong)? "#, "") }
        // "gym besok ganti jam 5 sore" → "ubah gym besok jadi jam 5 sore"
        t = rapat(t)
        if !cocokPola(t, kataPerintah), !cocokPola(t, "^(ingatkan|ingetin|ingatin|catat|kalau|apa|kapan|jam)"),
           cocokPola(t, #"^\S.* (di)?(ganti|ubah|geser|pindah|pindahin|gantiin)( ke| jadi)? (jam|pukul|hari|tanggal|besok|lusa|senin|selasa|rabu|kamis|jumat|sabtu)( |$)"#) {
            t = "ubah " + buang(t, #" (?:di)?(?:ganti|ubah|geser|pindah|pindahin|gantiin)(?: ke| jadi)? (?=(jam|pukul|hari|tanggal|besok|lusa|senin|selasa|rabu|kamis|jumat|sabtu)( |$))"#, " jadi ")
        }
        return buang(rapat(t), #"( dong| deh| ya| yah| tolong| please| sih)+$"#, "")
    }

    /// "dua puluh lima ribu" → "25 ribu"
    static func angka(_ t: String) -> String {
        let s = ["nol": 0, "satu": 1, "dua": 2, "tiga": 3, "empat": 4, "lima": 5, "enam": 6, "tujuh": 7, "delapan": 8, "sembilan": 9]
        var out: [String] = [], w = t.split(separator: " ").map(String.init), i = 0
        w.append("")
        while i < w.count - 1 {
            var v = 0, pakai = false, j = i
            if w[j] == "seratus" { v += 100; j += 1; pakai = true } else if let n = s[w[j]], w[j + 1] == "ratus" { v += n * 100; j += 2; pakai = true }
            if j < w.count - 1 {
                if w[j] == "sepuluh" { v += 10; j += 1; pakai = true }
                else if w[j] == "sebelas" { v += 11; j += 1; pakai = true }
                else if let n = s[w[j]], w[j + 1] == "belas" { v += 10 + n; j += 2; pakai = true }
                else if let n = s[w[j]], w[j + 1] == "puluh" { v += n * 10; j += 2; pakai = true; if let m = s[w[j]], m > 0 { v += m; j += 1 } }
                else if let n = s[w[j]] { v += n; j += 1; pakai = true }
            }
            if pakai { out.append(String(v)); i = j } else {
                switch w[i] { case "seribu": out += ["1", "ribu"]; case "sejuta": out += ["1", "juta"]; default: out.append(w[i]) }
                i += 1
            }
        }
        return out.joined(separator: " ")
    }

    static let polaUang = #"(\d+(?:[.,]\d+)*)\s?(ribu\w*|rb|k|juta|jt)?(?=\s|$)(?: (\d+)\s?(ribu|rb))?( setengah)?"#
    /// Jumlah rupiah terakhir di kalimat. `pas` = satuannya jelas (ribu/juta atau angka penuh).
    static func uang(_ t: String) -> (n: Double, pas: Bool)? {
        let x = tanpaWaktu(t)
        guard let re = try? NSRegularExpression(pattern: polaUang) else { return nil }
        let ns = x as NSString
        var hasil: (Double, Bool)?
        for m in re.matches(in: x, range: NSRange(location: 0, length: ns.length)) {
            func g(_ i: Int) -> String? { m.range(at: i).location == NSNotFound ? nil : ns.substring(with: m.range(at: i)) }
            guard let a = g(1) else { continue }
            let sat = g(2) ?? ""
            if sat.isEmpty {
                guard let v = Double(a.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: "")), v > 0 else { continue }
                hasil = v < 1000 ? (v * 1000, false) : (v, true)
            } else {
                guard var v = Double(a.replacingOccurrences(of: ",", with: ".")), v > 0 else { continue }
                if sat.hasPrefix("j") { v = v * 1_000_000 + (g(5) != nil ? 500_000 : 0) + (Double(g(3) ?? "") ?? 0) * 1000 } else { v = (v < 1000 ? v * 1000 : v) + (g(5) != nil ? 500 : 0) }
                hasil = (v, true)
            }
        }
        return hasil.map { ($0.0, $0.1) }
    }

    // MARK: Waktu & hari

    static let polaJam = #"(?:jam|pukul) (setengah )?(\d{1,2})(?:[.:](\d{2})| lewat (\d{1,2})(?: menit)?| kurang (\d{1,2})(?: menit)?| (\d{2})(?!\S)(?! menit))?( pagi| siang| sore| malam| subuh)?"#
    struct Jam { var h: Int; var m: Int; var jelas: Bool }

    static func jam(_ t: String) -> Jam? {
        guard let g = grup(t, polaJam), var h = Int(g[2] ?? "") else { return nil }
        var mi = Int(g[3] ?? "") ?? Int(g[4] ?? "") ?? Int(g[6] ?? "") ?? 0
        if g[1] != nil { h -= 1; mi = 30 }
        if let k = Int(g[5] ?? "") { h -= 1; mi = 60 - k }
        if h < 0 { h += 24 }
        let q = (g[7] ?? "").trimmingCharacters(in: .whitespaces)
        if ["sore", "malam"].contains(q) && h < 12 { h += 12 } else if q == "malam" && h == 12 { h = 0 }
        if q == "siang" && h < 5 { h += 12 }
        if h == 24 { h = 0 }
        guard (0...23).contains(h), (0...59).contains(mi) else { return nil }
        return Jam(h: h, m: mi, jelas: !q.isEmpty || h > 12 || (h == 0 && g[1] == nil))
    }
    static func parseTime(_ t: String) -> (h: Int, m: Int)? { jam(rapikan(t)).map { ($0.h, $0.m) } }

    struct Hari { var wd: Int; var tgl: Date; var tetap: Bool }   // tetap = disebut tanggal/relatif, bukan nama hari
    static let polaHari = #"(?:(?:pada |di )?hari )?(senin|selasa|rabu|kamis|jumat|sabtu)( depan| ini| besok)?|(?:pada |di )?hari minggu( depan| ini)?"#
    static let polaTanggal = #"(?:di |pada )?(?:tanggal|tgl) (\d{1,2})(?: (jan\w*|feb\w*|mar\w*|apr\w*|mei|jun\w*|jul\w*|agu\w*|sep\w*|okt\w*|nov\w*|des\w*))?(?: 20\d\d)?"#

    static func hari(_ t: String, now: Date) -> Hari? {
        let cal = Calendar.current, awal = cal.startOfDay(for: now)
        func plus(_ n: Int) -> Hari { let d = cal.date(byAdding: .day, value: n, to: awal)!; return Hari(wd: cal.component(.weekday, from: d), tgl: d, tetap: true) }
        if let g = grup(t, polaTanggal), let d = Int(g[1] ?? ""), (1...31).contains(d) {
            var c = cal.dateComponents([.year, .month], from: awal); c.day = d
            if let b = g[2], let i = nBulan.firstIndex(where: { $0.hasPrefix(String(b.prefix(3))) }) {
                c.month = i + 1
                if let x = cal.date(from: c), x < awal { c.year! += 1 }
            } else if let x = cal.date(from: c), x < awal { c.month! += 1 }
            guard let x = cal.date(from: c), cal.component(.day, from: x) == d else { return nil }
            return Hari(wd: cal.component(.weekday, from: x), tgl: x, tetap: true)
        }
        if ada(t, "lusa") { return plus(2) }
        if let g = grup(t, polaHari) {
            let nama = g[1] ?? "minggu", wd = nHari.firstIndex(of: nama)! + 1
            let hariIni = cal.component(.weekday, from: awal)
            var n = (wd - hariIni + 7) % 7
            if n == 0 && !(g[2] ?? g[3] ?? "").contains("ini") { n = 7 }
            return Hari(wd: wd, tgl: cal.date(byAdding: .day, value: n, to: awal)!, tetap: false)
        }
        if ada(t, "besok") { return plus(1) }
        if ada(t, "kemarin|kemaren") { return plus(-1) }
        if ada(t, "hari ini|nanti|nanti malam|nanti sore|malam ini|sore ini|siang ini|pagi ini") { return plus(0) }
        return nil
    }
    static func parseDay(_ t: String, now: Date) -> Date? { hari(rapikan(t), now: now)?.tgl }

    /// Hari berulang: "tiap hari", "setiap senin dan kamis", "hari kerja"
    static func ulang(_ t: String) -> [Int]? {
        guard ada(t, "tiap|setiap|saban") else { return ada(t, "hari kerja") ? [2, 3, 4, 5, 6] : nil }
        if ada(t, "hari kerja") { return [2, 3, 4, 5, 6] }
        let d = nHari.enumerated().filter { ada(t, $0.element) }.map { $0.offset + 1 }
        return d.isEmpty ? Array(1...7) : d
    }

    static func tanpaWaktu(_ t: String) -> String {
        var x = buang(t, polaJam)
        x = buang(x, polaTanggal)
        x = buang(x, #"(^|\s)(tiap|setiap|saban)( hari)?( kerja)?(?=\s|$)"#)
        x = buang(x, #"(^|\s)(dan |sama )?(hari )?(senin|selasa|rabu|kamis|jumat|sabtu)( depan| ini)?(?=\s|$)"#)
        x = buang(x, #"(^|\s)(dan |sama )?hari minggu( depan| ini)?(?=\s|$)"#)
        x = buang(x, #"(^|\s)(hari ini|hari kerja|besok|lusa|kemarin|kemaren|nanti malam|nanti sore|nanti siang|nanti|malam ini|sore ini|siang ini|pagi ini|bulan ini)(?=\s|$)"#)
        return rapat(x)
    }

    static func sebutHari(_ d: Date, now: Date) -> String {
        let cal = Calendar.current, n = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: d)).day ?? 9
        if n == 0 { return "hari ini" }; if n == 1 { return "besok" }
        let c = cal.dateComponents([.weekday, .day, .month], from: d)
        return "\(namaHari(c.weekday!)), \(c.day!) \(nBulan[c.month! - 1].capitalized)"
    }
    static func namaHari(_ w: Int) -> String { nHari[(w - 1) % 7].capitalized }
    static func sebutUlang(_ d: [Int]) -> String { d.count == 7 ? "tiap hari" : d == [2, 3, 4, 5, 6] ? "tiap hari kerja" : "tiap " + daftar(d.map(namaHari)) }
    static func daftar(_ a: [String]) -> String { a.count < 2 ? a.first ?? "" : a.dropLast().joined(separator: ", ") + " dan " + a.last! }
    static func pukul(_ h: Int, _ m: Int) -> String { String(format: "%02d.%02d", h, m) }

    // MARK: Pencocokan nama

    static let abaikan: Set<String> = ["jadwal", "jadwalnya", "alarm", "alarmnya", "pengingat", "pengingatnya", "agenda", "tugas", "tugasnya", "todo", "yang", "untuk", "buat", "di", "ke", "dari",
        "aku", "saya", "ku", "itu", "ini", "tadi", "nya", "dan", "dong", "deh", "ya", "aja", "saja", "semua", "semuanya", "tiap", "setiap", "hari", "minggu", "jam", "waktu", "waktunya", "day", "sudah", "udah", "acara",
        "tolong", "lagi", "sekarang", "daftar", "pada", "nama", "judul", "jamnya"]
    static let samaKata = ["olahraga": "gym", "nge-gym": "gym", "ngegym": "gym", "latihan": "gym", "jim": "gym", "gim": "gym", "shalat": "sholat", "salat": "sholat", "bobo": "tidur", "jogging": "lari", "joging": "lari", "pus": "push", "pul": "pull", "belanjaan": "belanja"]

    static func kata(_ s: String) -> [String] {
        s.lowercased().split { !($0.isLetter || $0.isNumber) }.map(String.init).filter { !abaikan.contains($0) && $0.count > 1 && !$0.allSatisfy(\.isNumber) }.map { samaKata[$0] ?? $0 }
    }
    static func inti(_ s: String) -> String { rapat(buang(s, #"\(.*?\)|·|:"#)) }

    static func mirip(_ a: String, _ b: String) -> Bool {
        if a == b || a + "nya" == b || b + "nya" == a { return true }
        if min(a.count, b.count) >= 4, a.hasPrefix(b) || b.hasPrefix(a) { return true }
        guard min(a.count, b.count) >= 5, abs(a.count - b.count) <= 1 else { return false }
        let x = Array(a), y = Array(b); var i = 0, j = 0, beda = 0
        while i < x.count && j < y.count {
            if x[i] == y[j] { i += 1; j += 1; continue }
            beda += 1; if beda > 1 { return false }
            if x.count > y.count { i += 1 } else if x.count < y.count { j += 1 } else { i += 1; j += 1 }
        }
        return beda + (x.count - i) + (y.count - j) <= 1
    }

    static func nilai(_ q: [String], _ judul: String) -> Double {
        let k = kata(judul); guard !q.isEmpty, !k.isEmpty else { return 0 }
        let kena = q.filter { a in k.contains { mirip(a, $0) } }.count
        let s = Double(kena) / Double(q.count); guard s >= 0.6 else { return 0 }
        let kena2 = k.filter { a in q.contains { mirip($0, a) } }.count
        return s * 10 + Double(kena2) / Double(k.count) + (mirip(q[0], k[0]) ? 1 : 0)
    }
    static func terbaik<T>(_ arr: [T], _ q: [String], _ judul: (T) -> String) -> [T] {
        let s = arr.map { ($0, nilai(q, judul($0))) }.filter { $0.1 > 0 }
        guard let m = s.map(\.1).max() else { return [] }
        return s.filter { $0.1 > m - 0.001 }.map(\.0)
    }

    static func asli(_ s: String, in raw: String) -> String {
        if let r = raw.range(of: s, options: .caseInsensitive) { let x = String(raw[r]); return x.prefix(1).uppercased() + x.dropFirst() }
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    // MARK: Mesin utama

    static func olah(_ c: inout AppConfig, _ raw: String, now: Date) -> Hasil? {
        // beberapa perintah dalam satu ucapan
        let penuh = rapikan(raw)
        let bagian = buang(penuh, #" (?:(?:terus|lalu|kemudian|habis itu|abis itu|dan)(?: tolong| juga)?) (?=(geser|ubah|ganti|pindah|hapus|centang|catat|tambah|buka|matikan|nyalakan|ingatkan|buat|bikin|pasang)\w* )"#, "\u{1}").components(separatedBy: "\u{1}")
        if bagian.count > 1, !cocokPola(penuh, #"(terus|lalu|dan) .*(pindah|masuk)\w* .*(ke )(tugas|todo)"#) {
            var x = c, hs: [Hasil] = []
            for b in bagian { guard let h = satu(&x, b, raw, now) else { hs = []; break }; hs.append(h) }
            if hs.count == bagian.count {
                c = x
                let e = hs.compactMap(\.efek)
                return Hasil(hs.map(\.say).joined(separator: " "), lengkap: hs.allSatisfy(\.lengkap), jawab: hs.contains(where: \.jawab), buka: hs.compactMap(\.buka).last, kartu: hs.compactMap(\.kartu).last, efek: e.isEmpty ? nil : { e.forEach { $0() } })
            }
        }
        return satu(&c, penuh, raw, now)
    }

    /// Satu kata saja ("Hai Jaga, tugas") = minta isinya ditampilkan, bukan dilempar ke Claude
    private static let sekata = ["tugas": "cek tugas", "todo": "cek tugas", "tugasku": "cek tugas", "jadwal": "jadwal hari ini", "jadwalku": "jadwal hari ini", "agenda": "jadwal hari ini", "sholat": "jadwal sholat",
        "gym": "gym hari ini", "latihan": "gym hari ini", "belanja": "daftar belanja", "cuaca": "cuaca hari ini", "badan": "cek badan", "misi": "misi hari ini", "puasa": "puasa berikutnya kapan", "ramadhan": "kapan ramadhan", "menu": "menu makan hari ini", "buku": "daftar buku", "sunnah": "sunnah hari ini", "pengaturan": "pengaturan apa aja"]

    static func satu(_ c: inout AppConfig, _ t0: String, _ raw: String, _ now: Date) -> Hasil? {
        let t = sekata[t0] ?? t0
        if let h = perintahPeta(c, t, now) { return h }
        if let h = perintahTangan(t) { return h }
        if let h = perintahPenting(c, t, now) { return h }
        if let h = waktu(&c, t, raw, now) { return h }
        if let h = perintahLaporan(c, t, now) { return h }
        if let h = perintahHP(t) { return h }
        if let h = perintahMisi(c, t, now) { return h }
        if let h = perintahBuku(t) { return h }
        if let h = perintahDasbor(c, t, now) { return h }
        if let h = perintahCuaca(c, t, now) { return h }
        if let h = perintahGerakan(c, t, now) { return h }
        if cocokPola(t, #"^((ya )?(sudah selesai|udah selesai|sudah|udah|cukup|selesai|stop|diam|makasih|terima kasih|nggak jadi|gak jadi|ga jadi|enggak jadi|tidak jadi|nggak ada|tidak ada)( cukup| itu| aja| saja| dulu| ya| jaga| jagaku)*)$"#) {
            var h = Hasil("Oke.", lengkap: true); h.tutup = true; return h
        }
        if let h = halaman(t) { return h }
        if let h = pengaturan(&c, t) { return h }
        if let h = ubahData(&c, t, raw, now) { return h }
        // lanjutan pertanyaan sebelumnya: "kalau besok?", "yang hari Sabtu?"
        if !tanyaTerakhir.isEmpty, hari(t, now: now) != nil, cocokPola(buang(t, #"^(kalau|kalo|terus|trus|yang|untuk|buat) "#, ""), #"^(hari )?(ini|besok|lusa|kemarin|senin|selasa|rabu|kamis|jumat|sabtu|minggu)( depan| ini)?( gimana| apa| apa aja)?$"#) {
            let s = tanyaTerakhir + " " + buang(t, #"^(kalau|kalo|terus|trus|yang|untuk|buat) | (gimana|apa|apa aja)$"#, "")
            if s != t { return satu(&c, s, raw, now) }
        }
        let tq = cocokPola(t, kataPerintah) ? t : dasarTanya(t)
        if let h = belanja(&c, t, raw, now) ?? (tq == t ? nil : belanja(&c, tq, raw, now)) { ingat(tq, h); return h }
        if let h = uangKeluar(&c, t, raw, now) { return h }
        if let h = analisis(c, t, now) { return h }
        if let h = tanyaLuas(c, t, now) { ingat(tq, h); return h }
        if let h = badan(&c, t) { return h }
        if let h = tanya(c, t, now) ?? (tq == t ? nil : tanya(c, tq, now)) { ingat(tq, h); return h }
        if let h = keTugas(&c, t, now) { return h }
        if let h = buatJadwal(&c, t, raw, now) { return h }
        if let h = tugas(&c, t, raw, now) { return h }
        if let h = ubahJadwal(&c, t, raw, now) { return h }
        if let h = tanyaNama(c, tq, now) { ingat(tq, h); return h }
        return nil
    }

    /// Simpan inti pertanyaan (tanpa hari) untuk dilanjutkan dengan "kalau besok?"
    private static func ingat(_ t: String, _ h: Hasil) { if h.kartu != nil { tanyaTerakhir = tanpaWaktu(t) } }

    // MARK: Buka halaman

    static func halaman(_ t: String) -> Hasil? {
        if cocokPola(t, #"^(tutup|kembali|balik|kembali ke|balik ke|ke)( (ke )?(halaman|layar|menu))?( (utama|awal|depan))?$"#), t != "ke" { return Hasil("Oke.", lengkap: true, buka: "utama") }
        let v = #"^(buka|bukain|bukakan|tampilkan|tampilin|lihat|lihatin|liat|ke|pindah ke|masuk ke|pergi ke)( ke)?( halaman| menu| bagian| layar)?( aplikasi)? "#
        guard cocokPola(t, v) else { return nil }
        let x = rapat(buang(buang(t, v), #"(^|\s)(dong|aku|saya|ku|nya|jagaku|di jagaku|sekarang)(?=\s|$)"#))
        let m: [(String, String, String)] = [
            ("jadwal|alarm|jadwal dan alarm|agenda|pengingat|jadwalku", "schedule", "jadwal"), ("belanja|belanjaan|daftar belanja|pengeluaran|budget|anggaran|keuangan", "belanja", "belanja"),
            ("tugas|todo|daftar tugas|tugasku", "todo", "tugas"), ("sholat|salat|shalat|puasa|jadwal sholat|waktu sholat|jadwal salat|sholat dan puasa", "prayer", "sholat"),
            ("gym|latihan|olahraga|jadwal gym|program gym", "gym", "latihan"), ("sekolah|kerja|pelajaran|jadwal sekolah", "school", "sekolah"), ("tasbih|dzikir|zikir", "tasbih", "tasbih"),
            ("fokus|timer|timer fokus|pomodoro", "focus", "timer fokus"), ("pengaturan|setelan|setting|settings", "settings", "pengaturan"), ("akun|akunku|sinkron|akun dan sinkron", "account", "akun"),
            ("quran|qur'an|mushaf", "quran", "Quran"), ("sunnah|sunah", "sunnah", "sunnah"), ("rekam|rekam bacaan|hafalan", "rekam", "rekam bacaan"), ("asisten|asisten suara|suara", "voice", "asisten suara"),
            ("beranda|home", "home", "beranda"), ("utama|awal|depan", "utama", "layar utama"), ("semua menu|semua|menu", "menu", "semua menu"), ("web|versi web|dasbor", "web", "Jagaku Web"), ("pesan|notifikasi", "notif", "pesan")]
        guard let k = m.first(where: { cocokPola(x, "^(" + $0.0 + ")$") }) else { return nil }
        // "tampilkan jadwal" = minta isinya sebagai slide; "buka jadwal" = buka halamannya
        if cocokPola(t, "^(tampil|lihat|liat)"), ["schedule", "belanja", "todo", "prayer", "gym", "tasbih", "sunnah"].contains(k.1) { return nil }
        return Hasil("Oke, aku buka \(k.2).", lengkap: true, buka: k.1)
    }

    // MARK: Pengaturan

    static func pengaturan(_ c: inout AppConfig, _ t: String) -> Hasil? {
        let nyala = cocokPola(t, #"^(nyalakan|nyalain|hidupkan|hidupin|aktifkan|aktifin|pakai|tampilkan) "#)
        let mati = cocokPola(t, #"^(matikan|matiin|nonaktifkan|sembunyikan|stop|hentikan) "#)
        if nyala || mati {
            let kt = nyala ? "aku nyalakan" : "aku matikan"
            if cocokPola(t, #" (suara )?(azan|adzan|pengingat sholat|alarm sholat|pengingat adzan)$"#) { c.prayer.enabled = nyala; return Hasil("Oke, pengingat sholat dan azan \(kt).", lengkap: true) }
            if cocokPola(t, #"puasa( sunnah| sunah)?$"#) { c.prayer.puasaSunnah = nyala; return Hasil("Oke, pengingat puasa sunnah \(kt).", lengkap: true) }
            if cocokPola(t, #"banner( di)?( layar)?$"#) { c.general.screenBanner = nyala; return Hasil("Oke, banner di layar \(kt).", lengkap: true) }
            if cocokPola(t, #"widget sholat$"#) { c.general.widgetPrayer = nyala; return Hasil("Oke, widget sholat \(kt).", lengkap: true) }
            if cocokPola(t, #"widget( hari ini| jadwal)$"#) { c.general.widgetToday = nyala; return Hasil("Oke, widget hari ini \(kt).", lengkap: true) }
            if cocokPola(t, #"(pesan|notifikasi)( di touch bar| pesan)?$"#) { c.notifications.enabled = nyala; return Hasil("Oke, pesan di Touch Bar \(kt).", lengkap: true) }
            if cocokPola(t, #"(suara |kicau |kicauan )(burung|burungnya)$"#) { return Hasil("Oke, kicau burung \(kt).", lengkap: true, efek: { UserDefaults.standard.set(nyala, forKey: Bunyi.kunciBurung); if !nyala { Bunyi.diamkanBurung() } }) }
            if cocokPola(t, #"suara pengingat(nya)?$"#) { return Hasil("Oke, suara pengingat \(kt).", lengkap: true, efek: { UserDefaults.standard.set(nyala, forKey: SuaraPengingat.kunci) }) }
            if cocokPola(t, #"efek suara( mesin| jarvis)?$"#) { return Hasil("Oke, efek suara \(kt).", lengkap: true, efek: { UserDefaults.standard.set(nyala, forKey: "bunyi.efek") }) }
            if cocokPola(t, #"mode senyap$"#) { return Hasil("Oke, mode senyap \(kt).", lengkap: true, efek: { UserDefaults.standard.set(nyala, forKey: "voice.silent") }) }
            if cocokPola(t, #"(timer )?fokus$"#) { return Hasil(nyala ? "Oke, sesi fokus dimulai." : "Oke, sesi fokus berhenti.", lengkap: true, efek: { fokus?(nyala) }) }
        }
        if cocokPola(t, #"^(mulai|start) (sesi |timer )?fokus$"#) { return Hasil("Oke, sesi fokus dimulai.", lengkap: true, efek: { fokus?(true) }) }
        if cocokPola(t, #"^(berhenti|selesai) (sesi |timer )?fokus$"#) { return Hasil("Oke, sesi fokus berhenti.", lengkap: true, efek: { fokus?(false) }) }
        if cocokPola(t, #"^(ganti|ubah|atur|set|pakai) (waktu |lama |timer |sesi )*(fokus|istirahat) .*\d+ menit$"#), let n = Int(grup(t, #"(\d+) menit$"#)?[1] ?? ""), (1...180).contains(n) {
            if t.contains("istirahat") { c.general.breakMinutes = n; return Hasil("Oke, waktu istirahat jadi \(n) menit.", lengkap: true) }
            c.general.focusMinutes = n; return Hasil("Oke, waktu fokus jadi \(n) menit.", lengkap: true)
        }
        if cocokPola(t, #"(sholat|salat|shalat|azan|adzan)"#), cocokPola(t, #"\d+ menit (sebelum|sebelumnya|lebih awal)"#), let n = Int(grup(t, #"(\d+) menit"#)?[1] ?? ""), (1...60).contains(n) {
            c.prayer.minutesBefore = n; return Hasil("Oke, pengingat sholat \(n) menit sebelum waktunya.", lengkap: true)
        }
        if let g = grup(t, #"^(?:ganti|ubah|pindah|pindahkan|set|atur) (?:kota|lokasi)(?: sholat| salat| shalat)?(?: ke| jadi| menjadi) (.+)$"#), let q = g[1] {
            guard let k = CityPreset.all.first(where: { $0.name.lowercased().hasPrefix(q) || (q == "surakarta" && $0.name == "Solo") || (["jogja", "jogjakarta", "yogya"].contains(q) && $0.name == "Yogyakarta") || $0.name.lowercased().contains("(" + q) }) else { return Hasil("Kota \(q.capitalized) belum ada di daftar.", jawab: true) }
            c.prayer.city = k.name; c.prayer.latitude = k.lat; c.prayer.longitude = k.lon; c.prayer.timezone = k.tz; c.prayer.zoneLabel = k.label; c.prayer.autoLocation = false
            return Hasil("Oke, jadwal sholat sekarang untuk \(k.name).", lengkap: true)
        }
        if let g = grup(t, #"^(?:ganti|ubah|pakai|ke) tampilan (?:ke |jadi |yang )?(lengkap|biasa|dasbor|minimalis|jarvis|baru|lama)$"#), let q = g[1] {
            let j = ["minimalis", "jarvis", "baru"].contains(q)
            return Hasil(j ? "Oke, tampilan minimalis." : "Oke, tampilan lengkap.", lengkap: true, buka: "utama", efek: { UserDefaults.standard.set(j, forKey: "jagaku.layarJarvis") })
        }
        return nil
    }

    // MARK: Belanja

    static let satuan: Set<String> = ["g", "gr", "gram", "kg", "kilo", "ikat", "kecil", "besar", "buah", "butir", "macam", "bungkus", "liter", "ml", "pcs", "biji"]
    static func kunciBarang(_ n: String) -> [String] { n.lowercased().split { !$0.isLetter }.map(String.init).filter { !satuan.contains($0) && $0.count > 1 } }
    static func barang(_ l: DaftarBelanja, _ t: String) -> [BarangBelanja] {
        let w = t.split(separator: " ").map(String.init)
        return l.items.filter { i in guard let k = kunciBarang(i.n).first else { return false }; return w.contains { mirip($0, k) } }
    }
    static let belumAda = Hasil("Data belanja belum terambil di Mac ini. Pastikan ada internet, lalu coba lagi sebentar lagi.", jawab: true, efek: { sinkron?() })

    static func belanja(_ c: inout AppConfig, _ t: String, _ raw: String, _ now: Date) -> Hasil? {
        if ada(t, "jadwal|alarm|pengingat|ingatkan|tugas|todo|budget|anggaran|pengeluaran") { return nil }
        let sebut = ada(t, "belanja|belanjaan|belanjanya|belanjaannya")
        let centang = cocokPola(t, #"^(centang|ceklis|checklist|cek list|tandai|contreng|sudah beli|udah beli|sudah dibeli|udah dibeli|sudah kubeli|udah kubeli|aku sudah beli|aku udah beli|sudah belanja|udah belanja)(\s|$)"#) || cocokPola(t, #" (sudah|udah) (dibeli|kebeli|kubeli)$"#)
        let lepas = cocokPola(t, #"^(hapus centang|lepas centang|batalkan centang|batal centang|jangan centang|belum beli|belum dibeli|uncheck)(\s|$)"#) || cocokPola(t, #" belum (dibeli|kebeli|kubeli)$"#)
        let harga = cocokPola(t, #"^(harga|ganti harga|ubah harga|update harga) "#) && !ada(t, "berapa")
        let tambah = sebut && cocokPola(t, #"^(tambah|tambahin|tambahkan|masukkan|masukin|masukan|taruh|catat)( .+)? (ke|di|buat|untuk) (daftar )?belanja"#)
        let hapus = sebut && cocokPola(t, #"^(hapus|hapusin|buang|coret|keluarkan)( .+)? (dari|di) (daftar )?belanja"#)
        let tanyaList = sebut && ada(t, "apa|apa saja|apa aja|berapa|tampilkan|tampilin|lihat|lihatin|cek|mana|daftar|bacakan|bacain|sebutkan|sebutin|apalagi|sisa|kurang")
        guard centang || lepas || harga || tambah || hapus || tanyaList else { return nil }
        guard var b = c.budget else { return sebut || harga ? belumAda : nil }
        guard !b.lists.isEmpty else { return sebut ? Hasil("Daftar belanjanya masih kosong. Buat dulu di Jadwal, bagian Belanja.", jawab: true) : nil }
        let h = hari(t, now: now)
        let sini = h.flatMap { x in b.lists.first { $0.day == x.wd } }
        if tanyaList {
            guard let l = sini ?? b.berikutnya(now: now) else { return nil }
            let tk = b.ticks[Anggaran.kunci(l, now: now)] ?? [:], sisa = l.items.filter { tk[$0.id] == nil }
            let d = sebutHari(Anggaran.tanggal(l, now: now), now: now)
            let tot = Anggaran.rp(sisa.reduce(0) { $0 + $1.p })
            let ka = Kartu(judul: "Belanja \(l.name)", sub: "\(asli(d.replacingOccurrences(of: l.name + ", ", with: ""), in: "")), " + (sisa.isEmpty ? "sudah beres" : "kira-kira \(tot)"), jenis: "harga",
                           baris: l.items.map { [$0.n, Anggaran.rp(tk[$0.id]?.harga ?? $0.p), tk[$0.id] == nil ? "" : "cek"] })
            if sisa.isEmpty { return Hasil("Belanja \(d) sudah beres semua.", lengkap: true, jawab: true, kartu: ka) }
            return Hasil("Belanja \(d): \(daftar(sisa.map { kunciBarang($0.n).joined(separator: " ") })). Kira-kira \(tot).", lengkap: true, jawab: true, kartu: ka)
        }
        if tambah {
            var x = grup(t, #"^\w+ (.+?) (?:ke|di|buat|untuk) (?:daftar )?belanja"#)?[1] ?? ""
            let u = cocokPola(t, #"(harga|harganya|seharga) .*\d"#) || cocokPola(x, #"\d+ ?(ribu|rb|k|juta)"#) ? uang(t) : nil
            x = tanpaWaktu(rapat(buang(buang(x, #"(harganya|seharga|harga) .*$"#), #"\d+(?:[.,]\d+)*\s?(ribu|rb|k|juta)(?=\s|$)"#)))
            guard !x.isEmpty, let l = sini ?? b.berikutnya(now: now), let i = b.lists.firstIndex(where: { $0.id == l.id }) else { return Hasil("Barang apa yang mau ditambah?", jawab: true) }
            let n = u == nil ? x.components(separatedBy: " dan ").flatMap { $0.components(separatedBy: " sama ") }.map { asli($0, in: raw) } : [asli(x, in: raw)]
            b.lists[i].items += n.map { BarangBelanja(n: $0, p: u?.n ?? 0) }
            c.budget = b
            return Hasil("Oke, \(daftar(n)) masuk ke belanja \(l.name)" + (u.map { ", \(Anggaran.rp($0.n))." } ?? "."), lengkap: u?.pas ?? false)
        }
        // daftar yang sedang berjalan didahulukan, lalu daftar lain
        let urut = sini.map { [$0] } ?? b.lists.sorted { Anggaran.tanggal($0, now: now) < Anggaran.tanggal($1, now: now) }
        let dekat = b.berikutnya(now: now)
        let semua = (centang || lepas) && ada(t, "semua|semuanya") && (sebut || cocokPola(t, "^(sudah|udah) belanja"))
        guard let l = semua ? (sini ?? dekat) : (urut.first { x in x.id == dekat?.id && !barang(x, t).isEmpty } ?? urut.first { !barang($0, t).isEmpty }),
              let li = b.lists.firstIndex(where: { $0.id == l.id }) else {
            return sebut || harga ? Hasil("Barang itu belum ada di daftar belanja.", jawab: true) : nil
        }
        var isi = semua ? l.items : barang(l, t)
        let nm = daftar(isi.map { kunciBarang($0.n).joined(separator: " ") })
        if harga {
            guard let u = uang(tanpaTakaran(t)) else { return Hasil("Harganya jadi berapa?", jawab: true) }
            for x in b.lists.indices { for y in b.lists[x].items.indices where x == li && isi.contains(where: { $0.id == b.lists[x].items[y].id }) { b.lists[x].items[y].p = u.n } }
            let k = Anggaran.kunci(l, now: now)
            for i in isi where b.ticks[k]?[i.id] != nil { b.ticks[k]?[i.id]?.harga = u.n }
            c.budget = b
            return Hasil("Oke, harga \(nm) jadi \(Anggaran.rp(u.n)).", lengkap: u.pas)
        }
        if hapus {
            b.lists[li].items.removeAll { x in isi.contains { $0.id == x.id } }
            c.budget = b
            return Hasil("Oke, \(nm) aku hapus dari belanja \(l.name).", lengkap: true)
        }
        let k = Anggaran.kunci(l, now: now)
        if lepas {
            for i in isi { b.ticks[k]?[i.id] = nil }
            if b.ticks[k]?.isEmpty == true { b.ticks[k] = nil }
            c.budget = b
            return Hasil("Oke, centang \(semua ? "semuanya" : nm) aku lepas.", lengkap: true)
        }
        isi = isi.filter { b.ticks[k]?[$0.id] == nil }
        if isi.isEmpty { return Hasil("\(asli(nm, in: nm)) sudah dicentang.", lengkap: true) }
        var o = b.ticks[k] ?? [:]
        let bayar = isi.count == 1 && cocokPola(t, #"\d ?(ribu|rb|k)(\s|$)|\d{4,}|\d\.\d{3}"#) ? uang(t)?.n : nil
        for i in isi { o[i.id] = CentangBelanja(harga: bayar ?? i.p, tgl: Anggaran.tgl(now)) }
        b.ticks[k] = o; c.budget = b
        let sisa = l.items.filter { o[$0.id] == nil }.count
        return Hasil("Oke, \(semua ? "belanja \(l.name)" : nm) sudah dicentang. " + (sisa == 0 ? "Belanja beres." : "Sisa \(sisa) barang."), lengkap: true)
    }
    static func tanpaTakaran(_ t: String) -> String { rapat(buang(t, #"\d+(?:[.,]\d+)? ?(g|gr|gram|kg|kilo|ikat|buah|butir|macam|liter|ml|biji|bungkus)(?=\s|$)"#)) }

    // MARK: Pengeluaran & budget

    static func kategori(_ t: String) -> String? {
        for (p, k) in [("ngopi|kopi|cafe|kafe|coffee|coffeeshop", "kopi"), ("gym|member gym|fitness", "gym"), ("listrik|token|token listrik|pln", "listrik"), ("kos|kost|kosan|kontrakan", "kos"),
                       ("makan|makanan|jajan|sarapan|makan siang|makan malam|lauk|nasi|ayam|bakso|mie|snack|belanja|belanjaan", "makan"), ("lain|lainnya|lain-lain", "lain")] where ada(t, p) { return k }
        return nil
    }
    static func uangKeluar(_ c: inout AppConfig, _ t: String, _ raw: String, _ now: Date) -> Hasil? {
        if ada(t, "ingatkan|ingetin|jadwal|alarm|pengingat|tugas|todo") || cocokPola(t, polaJam) { return nil }
        let ym = String(Anggaran.tgl(now).prefix(7)), kat = kategori(t)
        let soalUang = ada(t, "pengeluaran|pengeluaranku|budget|budgetnya|anggaran|jatah|uang")
        // pertanyaan
        if (soalUang || ada(t, "habis|abis|keluar|sisa")) && ada(t, "berapa|sisa|cek"), uang(tanpaTakaran(t)) == nil {
            guard let b = c.budget else { return belumAda }
            let m = ada(t, "bulan lalu|bulan kemarin") ? Anggaran.bulanPlus(ym, -1) : ym, o = b.keluar(m)
            let kk = kat.map { [$0] } ?? Anggaran.kategori.map(\.id)
            let u = kk.reduce(0) { $0 + (o[$1] ?? 0) }, p = kk.reduce(0) { $0 + b.budget($1, m) }
            func isiBaris(_ k: String) -> [String] { let b0 = b.budget(k, m); return [Anggaran.nama(k), Anggaran.rp(o[k] ?? 0) + (b0 > 0 ? " dari \(Anggaran.rp(b0))" : ""), ""] }
            let ka = Kartu(judul: Anggaran.rp(u), sub: (kat.map { Anggaran.nama($0) } ?? "Pengeluaran") + (m == ym ? " bulan ini" : " bulan lalu") + (p > 0 ? (u > p ? ", lewat \(Anggaran.rp(u - p))" : ", sisa \(Anggaran.rp(p - u))") : ""),
                           jenis: "harga", baris: kat == nil ? kk.filter { (o[$0] ?? 0) > 0 || b.budget($0, m) > 0 }.map(isiBaris) : [])
            let nm = kat.map { Anggaran.nama($0) + " " } ?? "", bl = m == ym ? "bulan ini" : "bulan lalu"
            return Hasil("\(nm.isEmpty ? "Pengeluaran " : nm)\(bl) \(Anggaran.rp(u))" + (p > 0 ? (u > p ? ", lewat \(Anggaran.rp(u - p)) dari budget \(Anggaran.rp(p))." : ", sisa \(Anggaran.rp(p - u)) dari budget \(Anggaran.rp(p)).") : "."), lengkap: true, jawab: true, kartu: ka)
        }
        if cocokPola(t, #"^(hapus|hapusin|batalkan|buang) (catatan )?(pengeluaran|ngopi|kopi|jajan|makan|catatan)( ngopi| kopi| makan| gym| listrik| kos)? (terakhir|tadi|barusan)$"#) {
            guard var b = c.budget else { return belumAda }
            guard let i = b.log.lastIndex(where: { kat == nil || $0.k == kat }) else { return Hasil("Belum ada catatan pengeluaran.", jawab: true) }
            let l = b.log.remove(at: i); c.budget = b
            return Hasil("Oke, catatan \(Anggaran.nama(l.k)) \(Anggaran.rp(l.a)) aku hapus.", lengkap: true)
        }
        guard let u = uang(tanpaTakaran(t)) else { return nil }
        if ada(t, "budget|anggaran|jatah"), !cocokPola(t, "^(catat|tambah pengeluaran)") {
            guard let k = kat else { return Hasil("Budget untuk apa? Misalnya: budget ngopi 300 ribu.", jawab: true) }
            guard var b = c.budget else { return belumAda }
            let m = ada(t, "bulan depan") ? Anggaran.bulanPlus(ym, 1) : ym
            b.plan[k, default: [:]][m] = u.n; c.budget = b
            return Hasil("Oke, budget \(Anggaran.nama(k)) jadi \(Anggaran.rp(u.n)) mulai \(m == ym ? "bulan ini" : "bulan depan").", lengkap: u.pas)
        }
        let verba = cocokPola(t, #"^(aku |saya |tadi |barusan |habis |abis |sudah |udah |hari ini |kemarin )*(catat|catet|habis|abis|keluar|bayar|beli|jajan|pengeluaran|tambah pengeluaran|tambahkan pengeluaran|tambahin pengeluaran|ngopi|kopi|makan|sarapan|isi|token|listrik)(\s|$)"#)
        guard verba, !ada(t, "dikali|kali|dibagi|ditambah|ganti|ubah|geser") else { return nil }
        if kat == nil && !u.pas { return nil }
        guard var b = c.budget else { return belumAda }
        let d = hari(t, now: now).map { $0.tgl > now ? now : $0.tgl } ?? now
        var n = rapat(buang(tanpaWaktu(tanpaTakaran(t)), polaUang))
        n = rapat(buang(n, #"(^|\s)(aku|saya|tadi|barusan|habis|abis|sudah|udah|catat|catet|keluar|bayar|beli|pengeluaran|tambah|tambahkan|tambahin|buat|untuk|di|seharga|harga|harganya|sebesar|uang|total|ribu|juta|dong)(?=\s|$)"#))
        let k = kat ?? "lain"
        if ["ngopi", "kopi", "makan", "gym", "listrik", "kos", "kosan", "lain", "lainnya"].contains(n) { n = "" }
        b.log.append(CatatanKeluar(k: k, a: u.n, d: Anggaran.tgl(d), n: String(asli(n, in: raw).prefix(60)))); c.budget = b
        let tot = b.keluar(ym)[k] ?? 0
        return Hasil("Dicatat, \(k == "lain" && !n.isEmpty ? asli(n, in: raw) : Anggaran.nama(k)) \(Anggaran.rp(u.n)). Total \(Anggaran.nama(k)) bulan ini \(Anggaran.rp(tot)).", lengkap: u.pas)
    }

    static func badan(_ c: inout AppConfig, _ t: String) -> Hasil? {
        guard let g = grup(t, #"^(?:catat |simpan |update )?(berat|berat badan|timbangan|lingkar perut|lingkar pinggang|pinggang)(?: badan)?(?:ku|nya)?(?: aku| saya)?(?: hari ini)?(?: sekarang)?(?: jadi)? (\d+(?:[.,]\d+)?)( kilo| kg| cm| senti)?$"#),
              let v = Double((g[2] ?? "").replacingOccurrences(of: ",", with: ".")), (30...250).contains(v) else { return nil }
        let pinggang = (g[1] ?? "").contains("pinggang") || (g[1] ?? "").contains("perut"), h = Store.todayKey
        var l = c.gymLogs.last { $0.type == "body" && $0.date == h } ?? { var x = GymLog(); x.type = "body"; x.date = h; return x }()
        if pinggang { l.waist = v } else { l.weight = v }
        if let i = c.gymLogs.firstIndex(where: { $0.id == l.id }) { c.gymLogs[i] = l } else { c.gymLogs.append(l) }
        let s = String(format: v == v.rounded() ? "%.0f" : "%.1f", v).replacingOccurrences(of: ".", with: ",")
        return Hasil("Dicatat, \(pinggang ? "lingkar pinggang \(s) sentimeter" : "berat badan \(s) kilo").", lengkap: g[3] != nil)
    }

    // MARK: Pertanyaan

    /// Jadwal + tugas bertanggal di satu hari
    static func isiHari(_ c: AppConfig, _ d: Date) -> [(Int, String)] {
        let wd = Calendar.current.component(.weekday, from: d), k = keyFmt.string(from: d)
        return c.reminders.filter { $0.enabled && ($0.date.map { $0 == k } ?? $0.days.contains(wd)) }.map { ($0.hour * 60 + $0.minute, inti($0.title)) }.sorted { $0.0 < $1.0 }
    }
    static func tanya(_ c: AppConfig, _ t: String, _ now: Date) -> Hasil? {
        let cal = Calendar.current, kini = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        if cocokPola(t, #"^(sekarang )?jam berapa( sekarang| ini)?$"#) { return Hasil("Sekarang jam \(pukul(kini / 60, kini % 60)).", lengkap: true, jawab: true, kartu: Kartu(judul: pukul(kini / 60, kini % 60), sub: "Sekarang")) }
        if cocokPola(t, #"^(hari|tanggal) (apa|berapa)( ini| sekarang| hari ini)*$|^(sekarang|hari ini) (hari|tanggal) (apa|berapa)$"#) {
            let x = cal.dateComponents([.weekday, .day, .month], from: now); return Hasil("Hari ini \(namaHari(x.weekday!)), \(x.day!) \(nBulan[x.month! - 1].capitalized).", lengkap: true, jawab: true, kartu: Kartu(judul: namaHari(x.weekday!), sub: "\(x.day!) \(nBulan[x.month! - 1].capitalized)"))
        }
        let tanyaJam = cocokPola(t, #"jam berapa|kapan|pukul berapa"#), h = hari(t, now: now), d = h?.tgl ?? now
        if tanyaJam, !cocokPola(t, "^(ubah|ganti|geser|buat|pasang)") {
            for n in PrayerName.allCases where ada(t, n == .dzuhur ? "dzuhur|zuhur|dhuhur|duhur|lohor" : n == .isya ? "isya|isa" : n == .ashar ? "ashar|asar" : n == .maghrib ? "maghrib|magrib" : n.rawValue.lowercased()) {
                let calc = PrayerCalculator(settings: c.prayer); var z = Calendar(identifier: .gregorian); z.timeZone = calc.timeZone
                guard let x = calc.times(for: d).first(where: { $0.0 == n })?.1 else { continue }
                let j = pukul(z.component(.hour, from: x), z.component(.minute, from: x))
                return Hasil("\(n.rawValue) \(sebutHari(d, now: now)) jam \(j).", lengkap: true, jawab: true, kartu: Kartu(judul: j, sub: "\(n.rawValue) \(sebutHari(d, now: now))"))
            }
            let q = kata(buang(tanpaWaktu(t), #"(jam|pukul) berapa|kapan|berangkat|mulai"#)); guard !q.isEmpty else { return nil }
            let k = keyFmt.string(from: d), wd = cal.component(.weekday, from: d)
            let hr = terbaik(c.reminders.filter { $0.enabled && (h == nil || ($0.date.map { $0 == k } ?? $0.days.contains(wd))) }, q) { $0.title }
            guard let r = hr.min(by: { jarak($0, now) < jarak($1, now) }) else { return nil }
            var kpn = h.map { sebutHari($0.tgl, now: now) } ?? ""
            if h == nil, let x = r.date.flatMap({ keyFmt.date(from: $0) }) { kpn = sebutHari(x, now: now) }
            else if h == nil { kpn = jarak(r, now) < 9e8 ? sebutHari(now.addingTimeInterval(jarak(r, now)), now: now) : "" }
            let lain = h == nil ? [] : hr.filter { $0.id != r.id }.map { pukul($0.hour, $0.minute) }
            let js = daftar(([pukul(r.hour, r.minute)] + lain).sorted())
            return Hasil("\(inti(r.title)) \(kpn) jam \(js).", lengkap: true, jawab: true, kartu: Kartu(judul: js, sub: rapat("\(inti(r.title)) \(kpn)")))
        }
        if cocokPola(t, #"^(tampilkan |lihat |lihatin |cek )?(tugas|todo|tugasku|apa tugasku|ada tugas|sebutkan tugas|tampilkan tugas|bacakan tugas|daftar tugas)( aku| saya)?( hari ini)?( apa| apa saja| apa aja)?$"#), cocokPola(t, "apa|bacakan|sebutkan|ada|tampil|lihat|cek|tugasku") {
            let x = c.todos.filter { !$0.isDone(today: keyFmt.string(from: now)) }
            return Hasil(x.isEmpty ? "Tidak ada tugas yang tertunda." : "Ada \(x.count) tugas: \(x.prefix(5).map(\.title).joined(separator: ", "))" + (x.count > 5 ? ", dan lainnya." : "."), lengkap: true, jawab: true,
                         kartu: Kartu(judul: "Tugas", sub: x.isEmpty ? "Tidak ada yang tertunda" : "\(x.count) belum selesai", jenis: "harga", baris: x.prefix(14).map { a in
                [a.title, a.due.isEmpty ? "" : keyFmt.date(from: String(a.due.prefix(10))).map { sebutHari($0, now: now) } ?? "", a.important ? "on" : ""] }))
        }
        if cocokPola(t, #"^(jadwal|agenda|acara|kegiatan)?( ?apa)?( ?(berikutnya|selanjutnya|habis ini|abis ini|setelah ini))( apa| ngapain| ada apa)?( aku)?$"#) {
            guard let n = isiHari(c, now).first(where: { $0.0 > kini }) else { return Hasil("Jadwal hari ini sudah selesai semua.", lengkap: true, jawab: true) }
            return Hasil("Berikutnya \(n.1) jam \(pukul(n.0 / 60, n.0 % 60)).", lengkap: true, jawab: true, kartu: Kartu(judul: n.1, sub: "Berikutnya, jam \(pukul(n.0 / 60, n.0 % 60))"))
        }
        let soal = cocokPola(t, #"(^|\s)(jadwal|jadwalku|agenda|agendaku|kegiatan|acara|ada apa|ngapain)(\s|$)"#)
        guard soal, ada(t, "apa|bacakan|bacain|sebutkan|sebutin|tampilkan|tampilin|lihat|cek|ngapain|gimana") || (cocokPola(t, #"^(jadwal|jadwalku|agenda|kegiatan)(\s|$)"#) && kata(tanpaWaktu(t)).isEmpty),
              !cocokPola(t, "^(ubah|ganti|geser|buat|bikin|pasang|hapus|tambah|pindah|matikan|nyalakan|ingatkan)") else { return nil }
        let hariIni = cal.isDate(d, inSameDayAs: now)
        let x = isiHari(c, d).filter { !hariIni || ada(t, "semua|lengkap|semuanya|tadi") || $0.0 >= kini }
        let sb = sebutHari(d, now: now), tg = cal.dateComponents([.weekday, .day, .month], from: d)
        let judulK = hariIni ? "Hari ini" : sb == "besok" ? "Besok" : namaHari(tg.weekday!)
        let subK = (hariIni || sb == "besok" ? namaHari(tg.weekday!) + ", " : "") + "\(tg.day!) \(nBulan[tg.month! - 1].capitalized)"
        guard !x.isEmpty else { return Hasil(hariIni ? "Jadwal hari ini sudah selesai semua." : "Belum ada jadwal \(sb).", lengkap: true, jawab: true, kartu: Kartu(judul: judulK, sub: hariIni ? "Sudah selesai semua" : "Belum ada jadwal")) }
        let ka = Kartu(judul: judulK, sub: subK, jenis: "waktu", baris: x.prefix(16).enumerated().map { [$1.1, pukul($1.0 / 60, $1.0 % 60), hariIni && $1.0 == x.first { $0.0 >= kini }?.0 && $1.1 == x.first { $0.0 >= kini }?.1 ? "on" : ""] })
        let pakai = x.count > 8 ? x.filter { !$0.1.lowercased().hasPrefix("minum air") } : x
        return Hasil("\(asli(sebutHari(d, now: now), in: "")): " + pakai.prefix(10).map { "\($0.1) \(pukul($0.0 / 60, $0.0 % 60))" }.joined(separator: ", ") + ".", lengkap: true, jawab: true, kartu: ka)
    }
    /// Detik sampai jadwal ini bunyi lagi
    static func jarak(_ r: Reminder, _ now: Date) -> Double {
        let cal = Calendar.current
        for n in 0..<8 {
            let d = cal.date(byAdding: .day, value: n, to: cal.startOfDay(for: now))!
            guard r.date.map({ $0 == keyFmt.string(from: d) }) ?? r.days.contains(cal.component(.weekday, from: d)) else { continue }
            let x = d.addingTimeInterval(Double(r.hour * 3600 + r.minute * 60)).timeIntervalSince(now)
            if x > 0 { return x }
        }
        return 1e9
    }

    // MARK: Buat jadwal

    static let polaBuat = #"^(buatkan|buatin|buat|bikinin|bikinkan|bikin|tambahkan|tambahin|tambah|pasangkan|pasangin|pasang|jadwalkan|jadwalin|ingatkan|ingetin|ingatin|setel|set|catat|bangunkan|bangunin)(\s|$)"#
    static func judul(_ t: String, _ raw: String) -> String {
        var x = " " + t + " "
        for s in [" terus ", " lalu ", " kemudian ", " karena ", " soalnya ", " dan tolong "] { if let r = x.range(of: s) { x = String(x[..<r.lowerBound]) + " " } }
        x = " " + tanpaWaktu(buang(x, #"\d+ (menit|jam) lagi"#)) + " "
        if let g = grup(x, #" (?:judulnya|namanya|acaranya|untuk acara|buat acara) (.+)$"#), let j = g[1] { x = " " + j }
        x = buang(x, #" selamat (pagi|siang|sore|malam)(?= )"#)
        if ada(t, "jadwal|agenda|acara"), let g = grup(x, #" (?:untuk|buat) (.+)$"#), let j = g[1] { x = " " + j + " " }
        for _ in 0..<3 { x = " " + rapat(buang(x, #" (buatkan|buatin|bikinin|bikinkan|bikin|tambahkan|tambahin|tambah|pasangkan|pasangin|pasang|jadwalkan|jadwalin|ingatkan|ingetin|ingatin|setel|set|catat|bangunkan|bangunin|jadwal|alarm|pengingat|agenda|aku pengen|aku ingin|pengen|ingin|mau|ada|dong|di|pada|yang|baru|aku|saya|selamat|penting|sekali|tolong|tersebut)(?= )"#)) + " " }
        x = rapat(buang(x, #"^\s*(untuk|buat|supaya|agar|kalau)\s|\s(untuk|buat|di|pada|yang|dan)\s*$"#))
        x = rapat(buang(x, #"^(untuk|buat) "#))
        return x.isEmpty ? "" : asli(x, in: raw)
    }

    static func buatJadwal(_ c: inout AppConfig, _ t: String, _ raw: String, _ now: Date) -> Hasil? {
        let kataJadwal = ada(t, "jadwal|jadwalkan|jadwalin|pengingat|alarm|ingatkan|ingetin|ingatin|agenda|bangunkan|bangunin")
        let verba = cocokPola(t, polaBuat) || cocokPola(t, #"(pengen|ingin|mau) ada "#) || cocokPola(t, #"(^|\s)(buatkan|ingatkan|jadwalkan|ingetin|pasang)(\s|$)"#) || cocokPola(t, #"^(jadwal|alarm|pengingat)( baru)? .*(jam|pukul) \d"#)
        guard kataJadwal, verba, cocokPola(t, "^(ingatkan|ingetin|ingatin)") || !ada(t, "ganti|ubah|geser|hapus|matikan") else { return nil }
        let penting = ada(t, "penting|prioritas|urgent")
        let cal = Calendar.current
        var h = 0, m = 0, tgl = now, lengkap = false
        var rel = false
        if let g = grup(t, #"(\d+|setengah) (menit|jam) lagi"#) {
            let n = g[1] == "setengah" ? 30 : (Int(g[1] ?? "") ?? 0) * (g[2] == "jam" ? 60 : 1)
            let x = now.addingTimeInterval(Double(n) * 60); h = cal.component(.hour, from: x); m = cal.component(.minute, from: x); tgl = x; rel = true; lengkap = true
        } else {
            guard let j = jam(t) else {
                if cocokPola(t, #"^(buat|bikin|set|catat|tambah)"#), !cocokPola(t, #"^\w+ (aku |saya |dong |sebuah |1 )*(jadwal|alarm|pengingat|agenda)"#) { return nil }
                return Hasil("Jam berapa? Sebut sekalian, misalnya: ingatkan minum obat jam 8 malam.", jawab: true)
            }
            h = j.h; m = j.m; lengkap = j.jelas
        }
        let nama = judul(t, raw)
        let ul = rel ? nil : ulang(t), hr = rel ? nil : hari(t, now: now)
        if !rel, let j = jam(t), !j.jelas, h < 12, !ada(t, "bangunkan|bangunin"), !ada(nama.lowercased(), "subuh|sahur|tahajud|bangun|sarapan") {
            // tanpa pagi/sore: jam 1–5 dianggap siang/sore; hari ini yang sudah lewat digeser ke sore/malam
            let lewat = ul == nil && (hr.map { cal.isDate($0.tgl, inSameDayAs: now) } ?? true) && h * 60 + m <= cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
            if (0...5).contains(h) || lewat { h += 12 }
        }
        if let x = hr?.tgl { tgl = x }
        else if !rel, ul == nil, h * 60 + m <= cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now) { tgl = cal.date(byAdding: .day, value: 1, to: now)! }   // jamnya sudah lewat hari ini
        let ttl = nama.isEmpty || ada(t, "bangunkan|bangunin") && nama.lowercased().hasPrefix("bangun") ? (ada(t, "alarm|bangunkan|bangunin") ? (ada(t, "bangunkan|bangunin") ? "Bangun" : "Alarm") : "Jadwal") : nama
        var r = Reminder(hour: h, minute: m, emoji: penting ? "⭐️" : "📌", title: ttl, days: ul ?? [cal.component(.weekday, from: tgl)])
        if ul == nil { r.date = keyFmt.string(from: tgl) }
        c.reminders.append(r); lastReminderID = r.id
        var say = "Siap, \(ttl) aku pasang \(ul.map(sebutUlang) ?? sebutHari(tgl, now: now)) jam \(pukul(h, m))"
        if cocokPola(t, #"(pindah|masuk|jadi|taruh|simpan)\w* .*(tugas|todo)"#) {
            tambahTugas(&c, ttl, due: r.date.map { "\($0) \(r.timeText)" } ?? "", penting: penting)
            say += ", dan sudah masuk ke Tugas" + (penting ? " sebagai tugas penting" : "")
        }
        return Hasil(say + ".", lengkap: lengkap && !nama.isEmpty)
    }

    static func keTugas(_ c: inout AppConfig, _ t: String, _ now: Date) -> Hasil? {
        guard ada(t, "tugas|todo"), cocokPola(t, #"^(pindah|masuk|jadi|taruh|simpan)\w* .*(jadwal|alarm|tadi|itu).*(tugas|todo)"#) else { return nil }
        guard let r = c.reminders.first(where: { $0.id == lastReminderID }) ?? c.reminders.last(where: { $0.date != nil }) else { return Hasil("Jadwal mana yang mau dipindahkan ke tugas?", jawab: true) }
        let p = ada(t, "penting|prioritas|urgent")
        tambahTugas(&c, r.title, due: r.date.map { "\($0) \(r.timeText)" } ?? "", penting: p)
        return Hasil("Oke, \(r.title) sudah masuk ke Tugas" + (p ? " sebagai tugas penting." : ".") + " Alarmnya tetap menyala.", lengkap: true)
    }
    static func tambahTugas(_ c: inout AppConfig, _ s: String, due: String, penting: Bool) {
        var x = TodoItem(title: s); x.important = penting; x.due = due; c.todos.insert(x, at: 0)
    }

    // MARK: Tugas

    static func tugas(_ c: inout AppConfig, _ t: String, _ raw: String, _ now: Date) -> Hasil? {
        let sebut = ada(t, "tugas|todo|tugasnya")
        if sebut, cocokPola(t, #"^(tambah|tambahkan|tambahin|buat|buatkan|buatin|bikin|bikinin|catat|masukkan|masukin)(\s|$)"#) {
            let p = ada(t, "penting|prioritas|urgent")
            var x = tanpaWaktu(t)
            x = buang(x, #"^(tambah|tambahkan|tambahin|buat|buatkan|buatin|bikin|bikinin|catat|masukkan|masukin) "#)
            x = rapat(buang(x, #"(^|\s)(ke tugas|ke todo|tugas baru|todo baru|tugas|todo|karena|soalnya|ini penting|yang penting|penting|prioritas|urgent)(?=\s|$)"#))
            x = rapat(buang(x, #"^(untuk|buat|namanya) "#))
            guard !x.isEmpty else { return Hasil("Tugasnya apa?", jawab: true) }
            let h = hari(t, now: now), j = jam(t)
            let due = h.map { keyFmt.string(from: $0.tgl) + (j.map { String(format: " %02d:%02d", $0.h, $0.m) } ?? "") } ?? ""
            let n = asli(x, in: raw)
            tambahTugas(&c, n, due: due, penting: p)
            return Hasil("Oke, tugas \(n) sudah ditambahkan" + (h.map { " untuk \(sebutHari($0.tgl, now: now))" } ?? "") + (p ? ", ditandai penting." : "."))
        }
        let selesai = cocokPola(t, #"^(centang|ceklis|tandai|selesaikan|contreng|selesai)(\s|$)"#) || cocokPola(t, #"^(aku |tugas )?.*(sudah|udah) (selesai|beres|kelar|dikerjakan|dikerjain|jadi)$"#) || cocokPola(t, #"^(aku )?(sudah|udah) "#) || cocokPola(t, #" (selesai|beres|kelar)$"#)
        let belum = cocokPola(t, #"belum (selesai|beres|kelar)$"#)
        let hapus = cocokPola(t, #"^(hapus|hapusin|hapuskan|buang|hilangkan)(\s|$)"#) && sebut
        let gantiPenting = cocokPola(t, #"^(tandai|jadikan|jadiin) .*(penting|prioritas)$"#)
        guard selesai || belum || hapus || gantiPenting else { return nil }
        let k = keyFmt.string(from: now)
        if hapus, cocokPola(t, #"(sudah|udah|yang) (selesai|beres|dicentang)$"#) {
            let n = c.todos.filter { !$0.daily && $0.done }.count
            c.todos.removeAll { !$0.daily && $0.done }
            return Hasil(n == 0 ? "Belum ada tugas yang selesai." : "Oke, \(n) tugas yang sudah selesai aku hapus.", lengkap: true)
        }
        let q = kata(buang(t, #"(^|\s)(centang|ceklis|tandai|selesaikan|contreng|selesai|beres|kelar|dikerjakan|dikerjain|belum|hapus|hapusin|hapuskan|buang|hilangkan|jadikan|jadiin|penting|prioritas|sebagai|jadi|sudah|udah|aku)(?=\s|$)"#))
        let x = terbaik(c.todos.filter { hapus || gantiPenting || $0.isDone(today: k) == belum }, q) { $0.title }
        guard let f = x.first else { return sebut ? Hasil("Tugas itu tidak kutemukan.", jawab: true) : nil }
        if Set(x.map(\.title)).count > 1 { return Hasil("Yang mana: \(x.prefix(4).map(\.title).joined(separator: ", atau "))?", jawab: true) }
        guard let i = c.todos.firstIndex(where: { $0.id == f.id }) else { return nil }
        if hapus { c.todos.remove(at: i); return Hasil("Oke, tugas \(f.title) aku hapus.", lengkap: true) }
        if gantiPenting { c.todos[i].important = true; return Hasil("Oke, \(f.title) ditandai penting.", lengkap: true) }
        c.todos[i].toggle(today: k)
        if !belum { return Hasil("Misi selesai, \(f.title).", lengkap: true, jawab: true, kartu: kartuSelesai(f.title, c, now, tambah: 0)) }
        return Hasil("Oke, \(f.title) aku tandai belum selesai.", lengkap: true)
    }

    // MARK: Ubah, geser, hapus, matikan jadwal

    static func ubahJadwal(_ c: inout AppConfig, _ kal: String, _ raw: String, _ now: Date) -> Hasil? {
        // "jadwal tidurnya diundur 1 jam"
        if let g = grup(kal, #"^(.+?) (?:di)?(undur|mundur|maju|mundurkan|majukan|geser)(?:kan|in)? (\S+ (?:menit|jam).*)$"#), !cocokPola(kal, #"^(ubah|ganti|geser|pindah|undur|mundur|maju|atur|set)"#) {
            return ubahJadwal(&c, "\(g[2]!.hasPrefix("maju") ? "majukan" : "undur") \(g[1]!) \(g[3]!)", raw, now)
        }
        // "sarapan jadi jam 7", "gym besok pindah ke jam 9"
        let t0 = cocokPola(kal, #"^\S.* (jadi|pindah ke|dipindah ke|geser ke|digeser ke|diganti ke|diganti jadi|diundur ke|mundur ke|maju ke|dimajukan ke) (jam|pukul|hari|besok|lusa|senin|selasa|rabu|kamis|jumat|sabtu)"#)
            && !cocokPola(kal, #"^(ubah|ganti|geser|pindah|undur|mundur|maju|atur|set)"#)
            ? "ubah " + buang(kal, #" (?:di)?(?:pindah|geser|ganti|undur|mundur|maju|majukan) (ke|jadi) "#, " $1 ") : kal
        let hapus = cocokPola(t0, #"^(hapus|hapusin|hapuskan|buang|batalkan|batalin|hilangkan|cancel)(\s|$)"#)
        let mati = cocokPola(t0, #"^(matikan|matiin|nonaktifkan)(\s|$)"#), nyala = cocokPola(t0, #"^(nyalakan|nyalain|hidupkan|hidupin|aktifkan|aktifin)(\s|$)"#)
        let ubah = cocokPola(t0, #"^(ubah|ubahin|ubahkan|ganti|gantiin|gantikan|geser|geserin|geserkan|pindah|pindahkan|pindahin|undur|undurkan|undurin|mundurkan|mundurin|mundur|majukan|majuin|maju|atur|set)(\s|$)"#)
        guard hapus || mati || nyala || ubah else { return nil }
        let sebut = ada(t0, "jadwal|jadwalnya|alarm|alarmnya|pengingat|pengingatnya|agenda")
        var t = rapat(buang(t0, #"^\S+ "#))

        // ganti nama
        if ubah, let g = grup(t, #"^(?:nama|judul) (.+) (?:jadi|menjadi|ke) (.+)$"#) {
            let x = terbaik(c.reminders, kata(g[1] ?? "")) { $0.title }, n = asli(g[2] ?? "", in: raw)
            if let f = x.first, Set(x.map(\.title)).count == 1 {
                for i in c.reminders.indices where x.contains(where: { $0.id == c.reminders[i].id }) { c.reminders[i].title = c.reminders[i].gymPlan == nil ? n : "Gym · " + n }
                for i in c.gymPlans.indices where x.contains(where: { $0.gymPlan == c.gymPlans[i].id.uuidString.lowercased() }) { c.gymPlans[i].name = n }
                return Hasil("Oke, \(inti(f.title)) sekarang namanya \(n).")
            }
            let y = terbaik(c.todos, kata(g[1] ?? "")) { $0.title }
            if y.count == 1, let i = c.todos.firstIndex(where: { $0.id == y[0].id }) { c.todos[i].title = n; return Hasil("Oke, tugas \(y[0].title) sekarang namanya \(n).") }
            return Hasil("Jadwal itu tidak kutemukan.", jawab: true)
        }

        // geser relatif: "undur gym 30 menit"
        var geser = 0
        if ubah, let g = grup(t, #"(\d+|setengah) (menit|jam)(?: lebih (awal|lambat))?(?: (lagi|setengah))?$"#) {
            geser = g[1] == "setengah" ? 30 : (Int(g[1] ?? "") ?? 0) * (g[2] == "jam" ? 60 : 1) + (g[4] == "setengah" ? 30 : 0)
            if cocokPola(t0, "^maju") || g[3] == "awal" { geser = -geser }
            t = rapat(buang(t, #"(selama )?(\d+|setengah) (menit|jam)( lebih (awal|lambat))?( lagi| setengah)?$"#))
        }
        // "X (hari A) (jam lama) ke/jadi (hari B) (jam baru)"
        var kiri = t, kanan = ""
        if ubah && geser == 0 {
            if let r = t.range(of: #" (ke|jadi|menjadi) (?=(hari|jam|pukul|besok|lusa|tanggal|senin|selasa|rabu|kamis|jumat|sabtu|setengah|\d))"#, options: [.regularExpression]) {
                // ambil pemisah terakhir
                var p = r
                while let n = t.range(of: #" (ke|jadi|menjadi) (?=(hari|jam|pukul|besok|lusa|tanggal|senin|selasa|rabu|kamis|jumat|sabtu|setengah|\d))"#, options: .regularExpression, range: p.upperBound..<t.endIndex) { p = n }
                kiri = String(t[..<p.lowerBound]); kanan = String(t[p.upperBound...])
                if cocokPola(kanan, #"^(setengah )?\d{1,2}([.:]\d{2})?(\s|$)"#) { kanan = "jam " + kanan }
            } else if let g = grup(t, "^(.*?)(" + polaJam + ")$"), jam(t) != nil { kiri = g[1] ?? ""; kanan = g[2] ?? "" }
            else { return sebut ? Hasil("Mau diganti ke jam berapa atau hari apa?", jawab: true) : nil }
        }
        let jBaru = jam(kanan), hBaru = hari(kanan, now: now)
        if ubah && geser == 0 && jBaru == nil && hBaru == nil { return sebut ? Hasil("Mau diganti ke jam berapa atau hari apa?", jawab: true) : nil }

        // cari jadwalnya
        let hLama = hari(kiri, now: now), jLama = jam(kiri), semua = ada(kiri, "semua|semuanya")
        let q = kata(tanpaWaktu(kiri))
        let tadi = q.isEmpty && ada(kiri, "tadi|itu|barusan|yang tadi")
        if q.isEmpty && !tadi && !(jLama != nil && sebut) { return sebut || ubah ? Hasil(hapus ? "Jadwal yang mana? Sebut namanya, misalnya: hapus jadwal rapat klien." : "Jadwal yang mana? Sebut namanya, misalnya: geser gym besok ke jam 9.", jawab: true) : nil }
        func kena(_ r: Reminder) -> Bool {
            if let h = hLama { guard r.date.map({ $0 == keyFmt.string(from: h.tgl) }) ?? r.days.contains(h.wd) else { return false } }
            if let j = jLama { guard r.minute == j.m, r.hour == j.h || (!j.jelas && r.hour == j.h + 12) else { return false } }
            if let d = r.date, d < keyFmt.string(from: now) { return false }
            return true
        }
        let calon = c.reminders.filter(kena)
        var x = tadi ? calon.filter { $0.id == lastReminderID } : q.isEmpty ? calon : terbaik(calon, q) { $0.title }
        if semua && !q.isEmpty {
            x = calon.filter { nilai(q, $0.title) > 0 }
            let depan = x.filter { r in kata(r.title).first.map { mirip(q[0], $0) } ?? false }
            if !depan.isEmpty { x = depan }
        }
        if mati || nyala { let y = x.filter { $0.enabled == mati }; if !y.isEmpty { x = y } }
        guard let f = x.first else {
            if hapus || ubah {
                let y = terbaik(c.todos.filter { !$0.done }, q) { $0.title }
                if hapus, y.count == 1 { c.todos.removeAll { $0.id == y[0].id }; return Hasil("Oke, tugas \(y[0].title) aku hapus.") }
                if ubah, y.count == 1, geser == 0, let i = c.todos.firstIndex(where: { $0.id == y[0].id }) {
                    let lama = c.todos[i].due.split(separator: " ").map(String.init)
                    let tg = hBaru.map { keyFmt.string(from: $0.tgl) } ?? lama.first ?? keyFmt.string(from: now)
                    let jm = jBaru.map { String(format: " %02d:%02d", $0.h, $0.m) } ?? (lama.count > 1 ? " " + lama[1] : "")
                    c.todos[i].due = tg + jm
                    return Hasil("Oke, tugas \(y[0].title) jadi \(sebutHari(keyFmt.date(from: tg) ?? now, now: now))\(jm.isEmpty ? "" : " jam" + jm.replacingOccurrences(of: ":", with: ".")).", lengkap: jBaru?.jelas ?? true)
                }
            }
            return sebut || ubah || (hapus && !q.isEmpty) ? Hasil("\(q.isEmpty ? "Jadwal itu" : "Jadwal " + q.joined(separator: " ")) \(hLama.map { "\(sebutHari($0.tgl, now: now)) " } ?? "")tidak kutemukan.", jawab: true) : nil
        }
        // lebih dari satu nama yang cocok → tanya, jangan menebak
        let nama = Set(x.map(\.title))
        if nama.count > 1 && !semua && !q.isEmpty { return Hasil("Yang mana: \(Array(nama).map(inti).sorted().prefix(6).joined(separator: ", "))? Sebut namanya atau harinya.", jawab: true) }
        // nama sama dan harinya bertumpuk (mis. Minum air 5× sehari): harus disebut jamnya, kecuali digeser bersama
        let jm = Set(x.map { $0.hour * 60 + $0.minute })
        if !semua && geser == 0 && jm.count > 1 && x.indices.contains(where: { i in x.indices.contains { j in i < j && (x[i].date ?? "") == (x[j].date ?? "") && !Set(x[i].days).isDisjoint(with: x[j].days) } }) {
            return Hasil("\(inti(f.title)) ada jam \(daftar(jm.sorted().map { pukul($0 / 60, $0 % 60) })). Yang jam berapa?", jawab: true)
        }
        if x.count > 1 && hBaru != nil && hLama == nil { return Hasil("\(inti(f.title)) ada di beberapa hari. Yang hari apa yang mau dipindah?", jawab: true) }

        let sebutNama = nama.count == 1 ? inti(f.title) : "\(x.count) jadwal", banyak = x.count > 1
        var ket = "", akhir = ""
        for r0 in x {
            guard let i0 = c.reminders.firstIndex(where: { $0.id == r0.id }) else { continue }
            // Alarm yang berulang di beberapa hari, tapi yang disebut cuma satu hari: pisahkan hari itu saja.
            let wd = r0.date == nil && r0.days.count > 1 ? hLama?.wd : nil
            if hapus {
                if let w = wd { atur(&c, i0) { $0.days.removeAll { $0 == w } }; ket = " tiap \(namaHari(w))" }
                else if let p = planIdx(c, r0) { c.gymPlans[p].remind = false; c.gymPlans[p].remId = nil; c.reminders.remove(at: i0); akhir = " Program latihannya tetap ada." }
                else { c.reminders.remove(at: i0) }
                if !banyak, ket.isEmpty, r0.date == nil, r0.days.count == 1 { ket = " tiap \(namaHari(r0.days[0]))" }
                continue
            }
            let i = wd.map { pisah(&c, i0, $0) } ?? i0
            if mati || nyala { c.reminders[i].enabled = nyala; if let w = wd { ket = " tiap \(namaHari(w))" }; continue }
            let r = c.reminders[i]
            var menit = r.hour * 60 + r.minute
            if geser != 0 { menit = (menit + geser + 1440) % 1440 }
            else if let j = jBaru {
                menit = j.h * 60 + j.m
                // tanpa pagi/sore: pilih yang paling dekat dengan jam sebelumnya
                let lama = r.hour * 60 + r.minute
                func biaya(_ m: Int) -> Int { abs(m - lama) + ((m >= 1230 || m < 300) && (300..<1230).contains(lama) ? 240 : 0) }
                if !j.jelas, j.h < 12, biaya(menit + 720) < biaya(menit) { menit += 720 }
            }
            atur(&c, i) { a in
                a.hour = menit / 60; a.minute = menit % 60
                if let h = hBaru { if a.date != nil { a.date = keyFmt.string(from: h.tgl); a.days = [h.wd] } else { a.days = [h.wd] } }
            }
            let z = c.reminders[i]
            ket = banyak ? (geser != 0 ? "\(abs(geser)) menit" : "jam \(pukul(z.hour, z.minute))") + (nama.count > 1 ? "" : " \(nama.count == 1 && Set(x.flatMap(\.days)).count == 7 ? "tiap hari" : "di \(x.count) jadwal")")
                : (z.date.flatMap { keyFmt.date(from: $0) }.map { sebutHari($0, now: now) } ?? sebutUlang(z.days)) + " jam \(pukul(z.hour, z.minute))"
        }
        let aman = !banyak || hLama != nil || jLama != nil || semua   // kalau kena banyak, tunggu dulu siapa tahu harinya masih mau disebut
        if hapus { return Hasil("Oke, \(sebutNama)\(ket) aku hapus" + (banyak ? ", \(x.count) jadwal." : ".") + akhir, lengkap: aman) }
        if mati || nyala { return Hasil("Oke, alarm \(sebutNama)\(ket) \(nyala ? "aku nyalakan" : "aku matikan").", lengkap: aman) }
        if geser != 0 && banyak { return Hasil("Oke, \(sebutNama) aku \(geser > 0 ? "undur" : "majukan") \(ket).", lengkap: aman) }
        return Hasil("Oke, \(sebutNama) sekarang \(ket).", lengkap: aman && (jBaru?.jelas ?? true))
    }

    static func planIdx(_ c: AppConfig, _ r: Reminder) -> Int? { r.gymPlan.flatMap { g in c.gymPlans.firstIndex { $0.id.uuidString.lowercased() == g.lowercased() } } }
    /// Ubah satu alarm; kalau milik program gym, programnya ikut disesuaikan.
    static func atur(_ c: inout AppConfig, _ i: Int, _ f: (inout Reminder) -> Void) {
        f(&c.reminders[i])
        let r = c.reminders[i]
        if let p = planIdx(c, r) { c.gymPlans[p].hour = r.hour; c.gymPlans[p].minute = r.minute; c.gymPlans[p].days = r.days }
    }
    static func pisah(_ c: inout AppConfig, _ i: Int, _ wd: Int) -> Int {
        var baru = c.reminders[i]; baru.id = UUID(); baru.days = [wd]; baru.updatedAt = 0
        if let p = planIdx(c, baru) {
            var g = c.gymPlans[p]; g.id = UUID(); g.days = [wd]; g.remId = baru.id.uuidString.lowercased(); g.updatedAt = 0
            baru.gymPlan = g.id.uuidString.lowercased(); c.gymPlans.append(g)
        }
        atur(&c, i) { $0.days.removeAll { $0 == wd } }
        c.reminders.append(baru)
        return c.reminders.count - 1
    }
}

/// Pengenal suara Apple kadang memulai teksnya dari nol lagi setelah jeda. Bagian sebelumnya disambung supaya tidak hilang.
struct PenyambungUcapan {
    private var dasar = "", lalu = ""
    mutating func terima(_ s: String) -> String {
        let a = lalu.lowercased().split(separator: " ").first, b = s.lowercased().split(separator: " ").first
        if !lalu.isEmpty, s.count < lalu.count / 2, a != b { dasar += lalu + " " }
        if !s.isEmpty { lalu = s }
        return dasar + s
    }
}
