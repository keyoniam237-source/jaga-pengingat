import Foundation

// MARK: - Timer dan stopwatch
// Berjalan sepenuhnya di Mac ini (tanpa internet) dan tetap ingat walau Jagaku ditutup lalu dibuka lagi.

extension Notification.Name { static let jagaWaktu = Notification.Name("jaga.waktu") }

struct TimerJaga: Codable, Equatable {
    var id = UUID().uuidString.lowercased()
    var nama = ""
    var durasi = 0.0
    var akhir = Date()
    /// sisa detik saat dijeda; nil = berjalan
    var jeda: Double?
    /// sudah habis dan sedang berbunyi
    var habis = false
    func sisa(_ now: Date) -> Double { habis ? 0 : max(0, jeda ?? akhir.timeIntervalSince(now)) }
    var sebutan: String { nama.isEmpty ? "Timer" : nama }
}

struct Stopwatch: Codable, Equatable {
    var mulai: Date?
    var simpan = 0.0
    var putaran: [Double] = []
    func lama(_ now: Date) -> Double { simpan + (mulai.map { max(0, now.timeIntervalSince($0)) } ?? 0) }
}

final class PengaturWaktu {
    static let shared = PengaturWaktu()
    private(set) var timer: [TimerJaga] = []
    private(set) var stopwatch: Stopwatch?
    /// Timer dibuat, dijeda, atau berhenti
    var onUbah: (() -> Void)?
    var onHabis: ((TimerJaga) -> Void)?
    /// Bunyi harus berhenti
    var onDiam: (() -> Void)?
    /// Tiap detik selama ada yang berjalan
    var onDetik: (() -> Void)?
    /// "Berapa lama?" baru saja ditanyakan
    var menungguLama: Date?
    var simpanData = true

    private static let kunci = "waktu.keadaan"
    private struct Simpanan: Codable { var timer: [TimerJaga]; var stopwatch: Stopwatch? }
    private var detak: Timer?
    private var kegiatan: NSObjectProtocol?

    var berbunyi: Bool { timer.contains(where: \.habis) }
    var berjalan: [TimerJaga] { timer.filter { !$0.habis }.sorted { $0.sisa(Date()) < $1.sisa(Date()) } }

    /// Dipanggil sekali saat aplikasi mulai.
    func pulihkan(now: Date = Date()) {
        if let d = UserDefaults.standard.data(forKey: Self.kunci), let s = try? JSONDecoder().decode(Simpanan.self, from: d) {
            stopwatch = s.stopwatch
            // yang habis saat Jagaku tertutup: dibunyikan kalau baru lewat sebentar, selebihnya dilupakan
            timer = s.timer.filter { !$0.habis && ($0.jeda != nil || now.timeIntervalSince($0.akhir) < 600) }
        }
        ubah()
    }

    func tambah(_ d: Double, nama: String = "", now: Date = Date()) {
        menungguLama = nil
        timer.append(TimerJaga(nama: nama, durasi: d, akhir: now.addingTimeInterval(d)))
        ubah()
    }
    func jedaAtauLanjut(_ id: String, jeda: Bool? = nil, now: Date = Date()) {
        guard let i = timer.firstIndex(where: { $0.id == id }), !timer[i].habis else { return }
        if let s = timer[i].jeda { if jeda != true { timer[i].akhir = now.addingTimeInterval(s); timer[i].jeda = nil } }
        else if jeda != false { timer[i].jeda = timer[i].sisa(now) }
        ubah()
    }
    func geser(_ id: String, _ d: Double, now: Date = Date()) {
        guard let i = timer.firstIndex(where: { $0.id == id }), !timer[i].habis else { return }
        let s = max(1, timer[i].sisa(now) + d)
        if timer[i].jeda != nil { timer[i].jeda = s } else { timer[i].akhir = now.addingTimeInterval(s) }
        timer[i].durasi = max(s, timer[i].durasi + d)
        ubah()
    }
    func hapus(_ ids: [String]) { let b = berbunyi; timer.removeAll { ids.contains($0.id) }; if b, !berbunyi { onDiam?() }; ubah() }
    /// Hentikan bunyi; timer yang habis selesai.
    func diam() { guard berbunyi else { return }; timer.removeAll(where: \.habis); onDiam?(); ubah() }

    func stopwatchMulai(now: Date = Date()) { var s = stopwatch ?? Stopwatch(); if s.mulai == nil { s.mulai = now }; stopwatch = s; ubah() }
    func stopwatchJeda(now: Date = Date()) { guard var s = stopwatch else { return }; s.simpan = s.lama(now); s.mulai = nil; stopwatch = s; ubah() }
    func stopwatchPutaran(now: Date = Date()) { guard var s = stopwatch else { return }; s.putaran.append(s.lama(now)); stopwatch = s; ubah() }
    func stopwatchHapus() { stopwatch = nil; ubah() }

    private func ubah() {
        if simpanData, let d = try? JSONEncoder().encode(Simpanan(timer: timer, stopwatch: stopwatch)) { UserDefaults.standard.set(d, forKey: Self.kunci) }
        let hidup = timer.contains { $0.jeda == nil } || stopwatch?.mulai != nil
        if hidup, detak == nil {
            let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in self?.tik() }
            RunLoop.main.add(t, forMode: .common); detak = t
        } else if !hidup { detak?.invalidate(); detak = nil }
        #if os(macOS)
        // selama timer berjalan, Mac tidak tidur sendiri supaya bunyinya tepat waktu
        let jaga = timer.contains { $0.jeda == nil }
        if jaga, kegiatan == nil { kegiatan = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleSystemSleepDisabled], reason: "Timer Jagaku") }
        else if !jaga, let k = kegiatan { ProcessInfo.processInfo.endActivity(k); kegiatan = nil }
        #endif
        onUbah?()
        NotificationCenter.default.post(name: .jagaWaktu, object: nil)
    }
    private var detik = -1
    func tik(now: Date = Date()) {
        let baru = timer.indices.filter { !timer[$0].habis && timer[$0].jeda == nil && timer[$0].akhir <= now }
        if !baru.isEmpty {
            for i in baru { timer[i].habis = true }
            let x = baru.map { timer[$0] }
            ubah(); x.forEach { onHabis?($0) }
        }
        let s = Int(now.timeIntervalSince1970)
        if s != detik { detik = s; onDetik?() }
    }

    // MARK: Tulisan

    /// 04:32 atau 1:04:32
    static func angka(_ d: Double, naik: Bool = true) -> String {
        let s = Int(naik ? d.rounded(.up) : d), j = s / 3600
        return j > 0 ? String(format: "%d:%02d:%02d", j, s / 60 % 60, s % 60) : String(format: "%02d:%02d", s / 60, s % 60)
    }
    static func sebut(_ d: Double) -> String {
        let s = Int(d.rounded()), x = [(s / 3600, "jam"), (s / 60 % 60, "menit"), (s % 60, "detik")].filter { $0.0 > 0 }
        return x.isEmpty ? "0 detik" : x.map { "\($0.0) \($0.1)" }.joined(separator: " ")
    }
    /// Untuk menu bar: hitungan yang paling dekat
    func teksBar(_ now: Date = Date()) -> (simbol: String, teks: String)? {
        if let t = berjalan.first { return (t.jeda != nil ? "pause.circle" : "timer", Self.angka(t.sisa(now))) }
        if let s = stopwatch, s.mulai != nil { return ("stopwatch", Self.angka(s.lama(now), naik: false)) }
        return nil
    }
}

// MARK: - Perintah "timer 5 menit", "stopwatch", "matikan alarm"

extension AppCommand {
    /// Alarm, azan, atau timer sedang berbunyi, dan cara mendiamkannya. Diisi aplikasi.
    static var sedangBunyi: () -> Bool = { PengaturWaktu.shared.berbunyi }
    static var diamkan: () -> Void = { PengaturWaktu.shared.diam() }

    /// Sedang di sela-sela bunyi alarm (hening)?
    static var selaBunyi: () -> Bool = { true }
    /// Selama alarm berbunyi, kata ini cukup diucapkan tanpa "Hai Jaga".
    static func mintaDiam(_ t: String) -> Bool { cocokPola(t.lowercased(), #"(^|\s)(stop|stok|stock|setop|matikan|matiin|berhenti|hentikan|diam|cukup)(\s|$|[.,!])"#) }

    static let kataTimer = #"timer|timernya|timerku|timer-nya|taimer|taymer|tymer|tamer|pewaktu|hitung mundur|hitungan mundur|countdown|count down"#
    private static let polaLama = #"(\d+(?:[.,]\d+)?) ?(jam|menit|detik|mnt|dtk|hours?|minutes?|seconds?)(?:an)?(?=\s|$)"#

    /// Semua lama waktu di kalimat. "1 jam 30 menit" = satu; "5 menit dan 10 menit" = dua.
    static func lama(_ t: String) -> (d: [Double], sisa: String)? {
        var x = " " + t + " "
        for (a, b) in [(#" sejam "#, " 1 jam "), (#" semenit "#, " 1 menit "), (#" seperempat jam "#, " 15 menit "), (#" (\d+) setengah (jam|menit) "#, " $1,5 $2 "),
                       (#" (\d+) (jam|menit) setengah "#, " $1,5 $2 "), (#" setengah jam "#, " 30 menit "), (#" setengah menit "#, " 30 detik "), (#" (\d+) jam (\d{1,2}) $"#, " $1 jam $2 menit ")] { x = buang(x, a, b) }
        guard let re = try? NSRegularExpression(pattern: polaLama) else { return nil }
        let ns = x as NSString
        var o: [Double] = [], ada = Set<Character>(), kini = 0.0
        for m in re.matches(in: x, range: NSRange(location: 0, length: ns.length)) {
            guard let n = Double(ns.substring(with: m.range(at: 1)).replacingOccurrences(of: ",", with: ".")) else { continue }
            let s = ns.substring(with: m.range(at: 2)), k: Character = s.hasPrefix("j") || s.hasPrefix("h") ? "j" : s.hasPrefix("m") ? "m" : "d"
            if ada.contains(k) { o.append(kini); kini = 0; ada = [] }
            ada.insert(k); kini += n * (k == "j" ? 3600 : k == "m" ? 60 : 1)
        }
        if !ada.isEmpty { o.append(kini) }
        o = o.map { $0.rounded() }.filter { $0 >= 1 }
        return o.isEmpty ? nil : (o, rapat(buang(x, polaLama)))
    }

    static func waktu(_ c: inout AppConfig, _ t: String, _ raw: String, _ now: Date) -> Hasil? {
        let w = PengaturWaktu.shared
        // sedang berbunyi: perintah sependek apa pun cukup untuk mendiamkannya
        if sedangBunyi() {
            if cocokPola(t, #"^(tunda|snooze|nanti)(\s|$)"#) || cocokPola(t, #"\d+ menit lagi$"#) {
                let d = lama(t)?.d.first ?? 300, n = w.timer.first(where: \.habis)?.nama ?? "Alarm"
                return Hasil("Oke, bunyi lagi \(PengaturWaktu.sebut(d)) lagi.", lengkap: lama(t) != nil, efek: { diamkan(); w.tambah(d, nama: n) })
            }
            if cocokPola(t, #"^(matikan|matiin|stop|stok|stock|setop|hentikan|berhenti|diam|diamkan|cukup|udah|sudah|oke|ok|iya|ya|bangun|selesai)( (alarm|alarmnya|timer|timernya|bunyi|bunyinya|suara|suaranya|azan|azannya|adzan|dulu|aja|saja|sudah|udah|bangun|aku|itu|ya))*$"#) {
                return Hasil("Oke, bunyinya aku matikan.", lengkap: true, efek: { diamkan() })
            }
        }
        if let h = perintahStopwatch(t, w, now) { return h }
        // "stop" saja: yang dimaksud hitungan yang sedang berjalan
        if cocokPola(t, "^(stop|setop|berhenti|hentikan)$"), let s = w.stopwatch, s.mulai != nil { return Hasil("Stopwatch berhenti di \(PengaturWaktu.sebut(s.lama(now))).", lengkap: true, jawab: true, kartu: Kartu(judul: "", sub: "Stopwatch", jenis: "stopwatch"), efek: { w.stopwatchJeda() }) }
        if cocokPola(t, "^(matikan|matiin|stop|hentikan) (alarm|alarmnya|bunyi|bunyinya)$") { return Hasil("Tidak ada alarm yang sedang berbunyi. Untuk mematikan satu alarm, sebut namanya, misalnya: matikan alarm tidur.", lengkap: true, jawab: true) }
        if cocokPola(t, #"^alarm .*(jam|pukul) \d"#), !ada(t, "apa|apa aja|ada|berapa|kapan|hapus|matikan|geser") { return buatJadwal(&c, "pasang " + t, raw, now) }
        let sebut = ada(t, kataTimer), l = lama(t)
        guard !ada(t, "fokus|pomodoro") else { return nil }

        // jawaban atas "Berapa lama?"
        if !sebut, let m = w.menungguLama, now.timeIntervalSince(m) < 45, let x = l, x.sisa.split(separator: " ").count <= 1 { return pasangTimer(x.d, "", w, now) }
        // "alarm 10 menit lagi", "bangunkan aku 20 menit lagi"
        if !sebut {
            guard let x = l, x.d.count == 1, ada(t, "alarm|bangunkan|bangunin"), ada(t, "lagi|dari sekarang"), namaTimer(x.sisa).isEmpty, !ada(t, "geser|undur|majukan|ubah|ganti") else { return nil }
            return pasangTimer(x.d, ada(t, "alarm") ? "Alarm" : "Bangun", w, now)
        }

        let semua = w.timer.sorted { $0.sisa(now) < $1.sisa(now) }
        func pilih(_ s: String) -> [TimerJaga] {
            if ada(t, "semua|semuanya") { return semua }
            let q = namaTimer(s).lowercased(), k = semua.filter { !q.isEmpty && !$0.nama.isEmpty && ($0.nama.lowercased().contains(q) || q.contains($0.nama.lowercased())) }
            return k.isEmpty ? semua : k
        }
        func satuSaja(_ x: [TimerJaga], _ f: (TimerJaga) -> Hasil) -> Hasil {
            if x.isEmpty { return Hasil("Belum ada timer yang berjalan.", lengkap: true, jawab: true) }
            if x.count > 1 { return Hasil("Ada \(x.count) timer: \(daftar(x.map { "\($0.sebutan) sisa \(PengaturWaktu.sebut($0.sisa(now)))" })). Yang mana? Sebut namanya, atau bilang semua.", jawab: true) }
            return f(x[0])
        }
        // tambah atau kurangi waktu yang sedang berjalan
        if let d = l?.d.first, !semua.isEmpty, cocokPola(t, #"^(tambah|tambahin|tambahkan|kurangi|kurangin|perpanjang|undur|mundurkan|majukan)(\s|$)"#), !ada(t, "baru|lagi satu") {
            let kurang = cocokPola(t, "^(kurang|maju)"), x = pilih(l?.sisa ?? "")
            return satuSaja(x) { a in Hasil("Oke, sisa \(PengaturWaktu.sebut(max(1, a.sisa(now) + (kurang ? -d : d)))).", lengkap: true, kartu: kartuTimer(a.sebutan), efek: { w.geser(a.id, kurang ? -d : d) }) }
        }
        if cocokPola(t, #"^(jeda|pause|pos|tahan|berhentikan sebentar)(\s|$)"#) {
            return satuSaja(pilih(t).filter { $0.jeda == nil && !$0.habis }) { a in Hasil("Oke, \(a.sebutan) dijeda, sisa \(PengaturWaktu.sebut(a.sisa(now))).", lengkap: true, efek: { w.jedaAtauLanjut(a.id, jeda: true) }) }
        }
        if cocokPola(t, #"^(lanjut|lanjutkan|lanjutin|teruskan|resume)(\s|$)"#) {
            return satuSaja(pilih(t).filter { $0.jeda != nil }) { a in Hasil("Oke, \(a.sebutan) dilanjutkan.", lengkap: true, kartu: kartuTimer(a.sebutan), efek: { w.jedaAtauLanjut(a.id, jeda: false) }) }
        }
        if cocokPola(t, #"^(stop|setop|hentikan|berhenti|matikan|matiin|batalkan|batalin|cancel|hapus|hapusin|tutup|selesai|udah|sudah)(\s|$)"#) {
            let x = pilih(t)
            if ada(t, "semua|semuanya"), !x.isEmpty { return Hasil("Oke, semua timer aku hentikan.", lengkap: true, efek: { w.hapus(x.map(\.id)) }) }
            return satuSaja(x) { a in Hasil("Oke, \(a.sebutan) aku hentikan.", lengkap: true, efek: { w.hapus([a.id]) }) }
        }
        if let x = l, !ada(t, "berapa") { return pasangTimer(x.d, namaTimer(x.sisa), w, now) }
        // "timer 5" = 5 menit
        if let g = grup(t, #"(?:^| )(?:"# + kataTimer + #")(?: selama)? (\d{1,3})$"#), let n = Double(g[1] ?? ""), n > 0 { return pasangTimer([n * 60], "", w, now) }
        if ada(t, "berapa|sisa|sisanya|lihat|tampilkan|cek|mana|kapan") || t == "timer" && !semua.isEmpty {
            guard let a = pilih(t).first else { return Hasil("Belum ada timer yang berjalan.", lengkap: true, jawab: true) }
            return Hasil("Sisa \(PengaturWaktu.sebut(a.sisa(now))).", lengkap: true, jawab: true, kartu: kartuTimer(a.sebutan))
        }
        // "timer jam 5 sore" = alarm
        if jam(t) != nil { return buatJadwal(&c, "pasang alarm " + rapat(buang(t, #"(^|\s)(pasang|buat|buatkan|bikin|set|setel|"# + kataTimer + #")(?=\s|$)"#)), raw, now) }
        if cocokPola(t, "^(buka|lihat) ") { return nil }
        if cocokPola(t, #"^(pasang|pasangkan|pasangin|buat|buatkan|buatin|bikin|bikinin|set|setel|nyalakan|nyalain|mulai|jalankan|timer|aku|hidupkan)(\s|$)"#) {
            return Hasil("Berapa lama timernya? Bilang saja, misalnya: 5 menit.", jawab: true, efek: { w.menungguLama = Date() })
        }
        return nil
    }

    private static func namaTimer(_ s: String) -> String {
        var x = " " + s + " "
        x = buang(x, #"(^|\s)("# + kataTimer + #")(?=\s|$)"#)
        for _ in 0..<3 {
            x = buang(x, #"(^|\s)(pasang|pasangkan|pasangin|buatkan|buatin|bikin|bikinin|bikinkan|setel|set|nyalakan|nyalain|hidupkan|mulai|jalankan|jalanin|start|tambah|tambahin|tambahkan|kurangi|kurangin|stop|hentikan|matikan|matiin|batalkan|cancel|hapus|jeda|pause|lanjut|lanjutkan|selama|aku|saya|dong|ya|deh|tolong|lagi|dari sekarang|sekarang|baru|namanya|yang|alarm|alarmnya|bangunkan|bangunin|berapa|sisa|sisanya|waktu|waktunya|semua|semuanya|nya|dan|satu|sama)(?=\s|$)"#)
            x = buang(x, #"^\s*(untuk|buat|di|ke)(?=\s|$)|\s(untuk|buat|di|ke)\s*$"#)
        }
        x = rapat(x); guard x.count > 1 else { return "" }
        return String((x.prefix(1).uppercased() + x.dropFirst()).prefix(28))
    }
    private static func kartuTimer(_ n: String) -> Kartu { Kartu(judul: "", sub: n, jenis: "timer") }

    private static func pasangTimer(_ d: [Double], _ nama: String, _ w: PengaturWaktu, _ now: Date) -> Hasil {
        guard d.allSatisfy({ $0 <= 86400 }) else { return Hasil("Timer paling lama 24 jam. Untuk lebih dari itu, bilang: ingatkan aku besok jam 7.", jawab: true) }
        let c = Calendar.current.dateComponents([.hour, .minute], from: now.addingTimeInterval(d[0])), n = nama.isEmpty ? "Timer" : nama
        let say = d.count == 1 ? "Oke, \(n) \(PengaturWaktu.sebut(d[0])), bunyi jam \(pukul(c.hour!, c.minute!))." : "Oke, \(d.count) timer: \(daftar(d.map(PengaturWaktu.sebut)))."
        return Hasil(say, kartu: kartuTimer(n), efek: { d.forEach { w.tambah($0, nama: nama) } })
    }

    private static func perintahStopwatch(_ t: String, _ w: PengaturWaktu, _ now: Date) -> Hasil? {
        // pengenal suara sering memotong "stopwatch" jadi "stop", "stop what", "stop live"; "mulai stop …" hanya bisa berarti itu
        if let g = grup(t, #"^(mulai|nyalakan|nyalain|jalankan|start|lanjutkan) (?:stop|stok|setop|hitung waktu|hitung|menghitung)(?: [a-z]+)?$"#), !ada(t, "stopwatch|mundur") { return perintahStopwatch("\(g[1]!) stopwatch", w, now) }
        guard ada(t, "stopwatch|stopwatchnya|stopwatchku") else {
            if let s = w.stopwatch, s.mulai != nil, cocokPola(t, #"^(catat )?(putaran|lap|split)( baru| berikutnya)?$"#) {
                return Hasil("Putaran \(s.putaran.count + 1).", lengkap: true, kartu: Kartu(judul: "", sub: "Putaran \(s.putaran.count + 1)", jenis: "stopwatch"), efek: { w.stopwatchPutaran() })
            }
            return nil
        }
        let k = Kartu(judul: "", sub: "Stopwatch", jenis: "stopwatch")
        func hasilnya(_ s: Stopwatch) -> String { PengaturWaktu.sebut(s.lama(now)) }
        if cocokPola(t, #"^(stop|setop|hentikan|berhenti|jeda|pause|tahan|selesai)(\s|$)"#) || cocokPola(t, " (stop|berhenti|jeda|pause|selesai)$") {
            guard let s = w.stopwatch else { return Hasil("Stopwatch belum berjalan.", lengkap: true, jawab: true) }
            return Hasil("Stopwatch berhenti di \(hasilnya(s)).", lengkap: true, jawab: true, kartu: k, efek: { w.stopwatchJeda() })
        }
        if cocokPola(t, #"^(matikan|matiin|hapus|tutup|hilangkan|batalkan|cancel)(\s|$)"#) {
            guard let s = w.stopwatch else { return Hasil("Stopwatch belum berjalan.", lengkap: true, jawab: true) }
            return Hasil("Oke, stopwatch dimatikan. Terakhir \(hasilnya(s)).", lengkap: true, efek: { w.stopwatchHapus() })
        }
        if ada(t, "reset|ulang|ulangi|nol|nolkan|dari awal") { return Hasil("Oke, stopwatch mulai lagi dari nol.", lengkap: true, kartu: k, efek: { w.stopwatchHapus(); w.stopwatchMulai() }) }
        if ada(t, "putaran|lap|split"), w.stopwatch != nil { return Hasil("Putaran \(w.stopwatch!.putaran.count + 1).", lengkap: true, kartu: k, efek: { w.stopwatchPutaran() }) }
        if ada(t, "berapa|lihat|tampilkan|cek|sudah"), let s = w.stopwatch { return Hasil("Sudah \(hasilnya(s)).", lengkap: true, jawab: true, kartu: k) }
        if ada(t, "berapa") { return Hasil("Stopwatch belum berjalan.", lengkap: true, jawab: true) }
        if let s = w.stopwatch, s.mulai != nil { return Hasil("Stopwatch sudah berjalan \(hasilnya(s)).", lengkap: true, jawab: true, kartu: k) }
        return Hasil(w.stopwatch == nil ? "Oke, stopwatch jalan." : "Oke, stopwatch dilanjutkan.", lengkap: true, kartu: k, efek: { w.stopwatchMulai() })
    }
}
