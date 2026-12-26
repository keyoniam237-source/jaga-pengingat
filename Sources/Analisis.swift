import Foundation

// MARK: - Analisis dari data Jagaku sendiri (tanpa internet, tanpa Claude)
// Setiap temuan dihitung dari data yang tercatat. Kalau datanya belum ada, dikatakan apa adanya.

extension AppCommand {
    /// Satu temuan: kesimpulan singkat, alasannya, dan apakah perlu perhatian.
    struct Temuan { var inti: String; var alasan: String; var penting = false }

    static let kataAnalisis = #"analisis|analisisnya|analisa|analisanya|analisakan|analisiskan|menganalisis|menganalisa|analysis|analis|evaluasi|evaluasikan"#

    static func analisis(_ c: AppConfig, _ t: String, _ now: Date) -> Hasil? {
        let minta = ada(t, kataAnalisis)
        let menilai = ada(t, "menurutmu|menurut kamu|boros|hemat|aman|cukup|kurang|berlebihan|perkembangan|perkembanganku|progres|progress|progresku|saran|sarannya|sehat") && !cocokPola(t, #"\d"#)
        guard minta || menilai, !cocokPola(t, #"^(catat|tambah|ingatkan|buat|pasang|geser|ubah|ganti|hapus|centang|beli)(\s|$)"#) else { return nil }
        // butuh penalaran bebas: diteruskan ke Claude (yang juga menerima hitungan ini)
        if ada(t, "kenapa|mengapa|kalau|kalo|seandainya|misalnya|bandingkan|dibanding|sebaiknya|gimana caranya|bagaimana cara|website|web|kasir|kosan|bisnis|kode|foto|file") { return nil }
        let uang = ada(t, "uang|uangku|keuangan|keuanganku|pengeluaran|pengeluaranku|budget|budgetku|anggaran|belanja|belanjaku|boros|hemat|tabungan")
        let gym = ada(t, "gym|latihan|latihanku|olahraga|program|programku")
        let tubuh = ada(t, "badan|badanku|berat|berat badan|beratku|tubuh|tubuhku|perut|perutku")
        let hariku = ada(t, "jadwal|jadwalku|hariku|waktu|waktuku|kegiatan|kegiatanku|rutinitas|rutinitasku|tidur|tidurku|agenda|agendaku") || cocokPola(t, "hari ini|besok")
        let tugasku = ada(t, "tugas|tugasku|kerjaan|todo")
        let sebut = [uang, gym, tubuh, hariku, tugasku].filter { $0 }.count
        guard minta || sebut > 0 else { return nil }
        if minta, sebut == 0, !cocokPola(t, "^(\(kataAnalisis)|tolong|buat|buatkan|bikin|kasih|coba)( (\(kataAnalisis)|dong|semua|semuanya|data|dataku|datanya|aku|saya|ku|hidupku|kondisiku|keadaanku|minggu ini|bulan ini|lengkap|tentang|soal|untuk|keseluruhan|jagaku))*$") { return nil }

        let d = hari(t, now: now)?.tgl ?? now
        var isi: [(String, [Temuan])] = []
        if uang { isi.append(("keuangan", analisisUang(c, now))) }
        if gym { isi.append(("latihan", analisisLatihan(c, now))) }
        if tubuh { isi.append(("badan", analisisBadan(c, now))) }
        if hariku { isi.append(("jadwal", analisisHari(c, d, now))) }
        if tugasku { isi.append(("tugas", analisisTugas(c, now))) }
        if isi.isEmpty {   // menyeluruh: yang paling perlu perhatian dari tiap bagian
            let s = semuaTemuan(c, now), p = s.filter(\.penting)
            isi = [("menyeluruh", Array((p + s.filter { !$0.penting }).prefix(6)))]
        }
        let x = isi.flatMap { $0.1.filter(\.penting) + $0.1.filter { !$0.penting } }, n = x.filter(\.penting).count
        let k = Kartu(judul: "Analisis " + daftar(isi.map(\.0)), sub: n == 0 ? "Semuanya masih aman" : "\(n) hal perlu perhatian", jenis: "rinci", baris: x.map { [$0.alasan, $0.inti, $0.penting ? "on" : ""] })
        return Hasil(x.map { "\($0.inti). \($0.alasan)." }.joined(separator: " "), lengkap: sebut > 0 || cocokPola(t, "(semua|lengkap|dataku)$"), jawab: true, kartu: k)
    }

    static func semuaTemuan(_ c: AppConfig, _ now: Date) -> [Temuan] {
        // satu yang terpenting dulu dari tiap bagian, supaya seimbang
        let b = [analisisUang(c, now), analisisLatihan(c, now), analisisHari(c, now, now), analisisBadan(c, now), analisisTugas(c, now)].map { $0.filter(\.penting) + $0.filter { !$0.penting } }
        return (0..<6).flatMap { i in b.compactMap { i < $0.count ? $0[i] : nil } }
    }

    // MARK: Uang

    /// Berapa kali hari belanja `l` jatuh antara dua tanggal
    static func kaliBelanja(_ l: DaftarBelanja, dari: Date, sampai: Date) -> Int {
        let cal = Calendar.current; var d = cal.startOfDay(for: dari), n = 0
        while d < sampai { if cal.component(.weekday, from: d) == l.day, (l.mulai ?? "") <= Anggaran.tgl(d) { n += 1 }; d = cal.date(byAdding: .day, value: 1, to: d)! }
        return n
    }

    static func analisisUang(_ c: AppConfig, _ now: Date) -> [Temuan] {
        guard let b = c.budget else { return [Temuan(inti: "Data belum ada", alasan: "Belum ada budget yang tercatat")] }
        let cal = Calendar.current, ym = String(Anggaran.tgl(now).prefix(7)), awalDepan = cal.dateInterval(of: .month, for: now)!.end
        let k = b.keluar(ym), rp = Anggaran.rp; var o: [Temuan] = []
        func rencana(_ dari: Date, _ sampai: Date) -> Double { b.lists.reduce(0) { a, l in a + Double(kaliBelanja(l, dari: dari, sampai: sampai)) * l.items.reduce(0) { $0 + $1.p } } }

        // kategori yang sudah lewat
        for x in Anggaran.kategori { let u = k[x.id] ?? 0, p = b.budget(x.id, ym); if p > 0, u > p { o.append(Temuan(inti: "\(x.nama) lewat \(rp(u - p))", alasan: "Terpakai \(rp(u)) dari \(rp(p))", penting: true)) } }
        // makan bulan ini: yang sudah keluar + belanja terjadwal yang tersisa
        let pm = b.budget("makan", ym)
        if pm > 0 {
            let sisaRencana = b.lists.reduce(0.0) { a, l in
                let tk = b.ticks[Anggaran.kunci(l, now: now)] ?? [:], tot = l.items.reduce(0) { $0 + $1.p }, tgl = Anggaran.tanggal(l, now: now)
                let n = kaliBelanja(l, dari: now, sampai: awalDepan), sudah = n > 0 && tgl >= cal.startOfDay(for: now) && tgl < awalDepan ? l.items.filter { tk[$0.id] != nil }.reduce(0) { $0 + $1.p } : 0
                return a + Double(n) * tot - sudah }
            let akhir = (k["makan"] ?? 0) + sisaRencana, hari = max(1, cal.dateComponents([.day], from: cal.startOfDay(for: now), to: awalDepan).day ?? 1)
            if akhir > pm, (k["makan"] ?? 0) <= pm { o.append(Temuan(inti: "Makan bakal lewat \(rp(akhir - pm))", alasan: "Sudah keluar \(rp(k["makan"] ?? 0)), belanja terjadwal masih \(rp(sisaRencana)), budgetnya \(rp(pm))", penting: true)) }
            else if akhir <= pm { o.append(Temuan(inti: "Makan bulan ini aman", alasan: "Sampai akhir bulan kira-kira \(rp(akhir)) dari \(rp(pm)), masih bisa jajan sekitar \(rp((pm - akhir) / Double(hari))) per hari")) }
        }
        // bulan depan
        let ymd = Anggaran.bulanPlus(ym, 1), pd = b.budget("makan", ymd), rd = rencana(awalDepan, cal.date(byAdding: .month, value: 1, to: awalDepan)!)
        if rd > 0, pd > 0, let bl = Int(ymd.suffix(2)) {
            let nm = nBulan[bl - 1].capitalized, l = b.lists.max { $0.items.reduce(0) { $0 + $1.p } < $1.items.reduce(0) { $0 + $1.p } }!, n = kaliBelanja(l, dari: awalDepan, sampai: cal.date(byAdding: .month, value: 1, to: awalDepan)!)
            if rd > pd { o.append(Temuan(inti: "\(nm) kurang \(rp(rd - pd))", alasan: "Ada \(n) kali belanja \(namaHari(l.day)), totalnya \(rp(rd)), budget makan \(rp(pd))", penting: true)) }
            else { o.append(Temuan(inti: "\(nm) sisa \(rp(pd - rd))", alasan: "Belanja terjadwal \(rp(rd)), budget makan \(rp(pd))")) }
        }
        // tagihan yang belum tercatat
        let blm = ["kos", "listrik"].filter { b.budget($0, ym) > 0 && (k[$0] ?? 0) == 0 }
        if !blm.isEmpty, cal.component(.day, from: now) > 5 { o.append(Temuan(inti: "\(daftar(blm.map(Anggaran.nama))) belum dicatat", alasan: "Jumlahnya \(rp(blm.reduce(0) { $0 + b.budget($1, ym) })), kalau sudah dibayar bilang: catat bayar \(blm[0])", penting: true)) }
        let tot = k.values.reduce(0, +), pt = Anggaran.kategori.reduce(0) { $0 + b.budget($1.id, ym) }
        if pt > 0 { o.append(Temuan(inti: "Terpakai \(Int((tot / pt * 100).rounded())) persen", alasan: "Tercatat \(rp(tot)) dari \(rp(pt))" + (k.max { $0.value < $1.value }.map { ", terbesar \(Anggaran.nama($0.key)) \(rp($0.value))" } ?? ""))) }
        return o
    }

    // MARK: Latihan

    static func analisisLatihan(_ c: AppConfig, _ now: Date) -> [Temuan] {
        let cal = Calendar.current, p = c.gymPlans.filter { !$0.days.isEmpty }
        guard !p.isEmpty else { return [Temuan(inti: "Program belum ada", alasan: "Belum ada jadwal latihan yang tercatat")] }
        var o: [Temuan] = []
        func kunciHari(_ n: Int) -> String { keyFmt.string(from: cal.date(byAdding: .day, value: -n, to: now)!) }
        let log = c.gymLogs.filter { $0.type == "workout" }, a = log.filter { $0.date > kunciHari(7) }, l = log.filter { $0.date > kunciHari(14) && $0.date <= kunciHari(7) }
        let rencana = p.reduce(0) { $0 + $1.days.count }
        if log.isEmpty { o.append(Temuan(inti: "Hasil latihan belum tercatat", alasan: "Tanpa catatan beban, kemajuannya belum bisa dihitung, catat repetisi dan beban tiap selesai latihan", penting: true)) }
        else {
            let h = Set(a.map(\.date)).count
            o.append(Temuan(inti: "Latihan \(h) dari \(rencana) sesi", alasan: h * 10 < rencana * 7 ? "Tujuh hari terakhir di bawah 70 persen, kejar yang belum atau kurangi jadwalnya" : "Tujuh hari terakhir konsisten", penting: h * 10 < rencana * 7))
            let va = a.reduce(0) { $0 + $1.volume }, vl = l.reduce(0) { $0 + $1.volume }
            if va > 0, vl > 0 { let x = (va / vl - 1) * 100; o.append(Temuan(inti: "Beban total \(x >= 0 ? "naik" : "turun") \(Int(abs(x).rounded())) persen", alasan: "Minggu ini \(ribuan(va)) kg, minggu lalu \(ribuan(vl)) kg", penting: x < -15)) }
        }
        // hari latihan beban beruntun; lari santai atau kardio dihitung sebagai hari ringan
        func ringan(_ q: GymPlan) -> Bool { cocokPola((q.name + " " + q.type).lowercased(), "lari|kardio|cardio|jalan|rest|pemulihan|stretch|yoga") }
        let hr = Set(p.filter { !ringan($0) }.flatMap(\.days)), rg = Set(p.filter(ringan).flatMap(\.days)).subtracting(hr); var beruntun = 0, kini = 0
        for i in 0..<14 { if hr.contains(i % 7 + 1) { kini += 1; beruntun = max(beruntun, kini) } else { kini = 0 } }
        let libur = (1...7).filter { !hr.contains($0) && !rg.contains($0) }
        if hr.count == 7 { o.append(Temuan(inti: "Belum ada hari istirahat", alasan: "Ketujuh hari terisi latihan beban, sisakan minimal satu hari supaya otot pulih", penting: true)) }
        else { o.append(Temuan(inti: "\(hr.count) hari latihan beban", alasan: (rg.isEmpty ? "" : "\(daftar(rg.sorted().map(namaHari))) hari ringan, ") + (libur.isEmpty ? "" : "istirahat \(daftar(libur.map(namaHari))), ") + "paling lama \(beruntun) hari beruntun", penting: beruntun > 5)) }
        let s = p.map { q in (q.name, q.exercises.reduce(0) { $0 + $1.sets } * q.days.count) }.filter { $0.1 > 0 }, tot = s.reduce(0) { $0 + $1.1 }
        if tot > 0, let mx = s.max(by: { $0.1 < $1.1 }), let mn = s.min(by: { $0.1 < $1.1 }) { o.append(Temuan(inti: "\(tot) set per minggu", alasan: "Terbanyak \(mx.0) \(mx.1) set" + (mn.0 != mx.0 ? ", paling sedikit \(mn.0) \(mn.1) set" : ""))) }
        if let n = c.todos.filter({ !$0.done && !$0.due.isEmpty && $0.title.lowercased().contains("gym") && $0.due >= keyFmt.string(from: now) && $0.title.lowercased().contains("naik") }).min(by: { $0.due < $1.due }), let d = keyFmt.date(from: String(n.due.prefix(10))) {
            o.append(Temuan(inti: "Naik beban \(sebutHari(d, now: now))", alasan: inti(n.title).replacingOccurrences(of: "Gym ", with: "").prefix(1).uppercased() + inti(n.title).replacingOccurrences(of: "Gym ", with: "").dropFirst()))
        }
        return o
    }
    static func ribuan(_ v: Double) -> String { Anggaran.rp(v).replacingOccurrences(of: "Rp", with: "") }
    static func desimal(_ v: Double) -> String { String(format: v == v.rounded() ? "%.0f" : "%.1f", v).replacingOccurrences(of: ".", with: ",") }

    // MARK: Badan

    static func analisisBadan(_ c: AppConfig, _ now: Date) -> [Temuan] {
        let x = BodyCalc(profile: c.body, logs: c.gymLogs); var o: [Temuan] = []
        let cal = Calendar.current, batas = keyFmt.string(from: cal.date(byAdding: .day, value: -42, to: now)!)
        let b = c.gymLogs.filter { $0.type == "body" && $0.weight > 0 && $0.date >= batas }.sorted { $0.date < $1.date }
        guard x.w > 0 else { return [Temuan(inti: "Berat badan belum tercatat", alasan: "Timbang pagi setelah bangun, lalu bilang: berat badanku 70 kilo", penting: true)] }
        if let m = x.bmi, let k = x.bmiCat, let i = x.ideal { o.append(Temuan(inti: "BMI \(desimal((m * 10).rounded() / 10)), \(k.lowercased())", alasan: "Berat \(desimal(x.w)) kg, rentang normal untuk tinggimu \(desimal(i.0.rounded())) sampai \(desimal(i.1.rounded())) kg")) }
        let ti = b.compactMap { l in keyFmt.date(from: l.date).map { ($0.timeIntervalSince(now) / 604800, l.weight) } }
        if ti.count >= 2, let a = ti.first?.0, let z = ti.last?.0, z - a >= 0.8 {
            let n = Double(ti.count), sx = ti.reduce(0) { $0 + $1.0 } / n, sy = ti.reduce(0) { $0 + $1.1 } / n
            let g = ti.reduce(0) { $0 + ($1.0 - sx) * ($1.1 - sy) } / max(1e-9, ti.reduce(0) { $0 + ($1.0 - sx) * ($1.0 - sx) })
            let cepat = abs(g) / x.w > 0.01, arah = abs(g) < 0.1 ? "stabil" : g < 0 ? "turun \(desimal((abs(g) * 10).rounded() / 10)) kg per minggu" : "naik \(desimal((g * 10).rounded() / 10)) kg per minggu"
            o.append(Temuan(inti: "Berat \(arah)", alasan: "Dihitung dari \(ti.count) kali timbang" + (cepat ? ", ini cukup cepat, pelankan supaya otot terjaga" : ""), penting: cepat))
        } else { o.append(Temuan(inti: "Arah berat belum kelihatan", alasan: "Baru \(ti.count) catatan dalam enam minggu, timbang rutin minimal dua minggu")) }
        return o
    }

    // MARK: Jadwal harian

    static func analisisHari(_ c: AppConfig, _ d: Date, _ now: Date) -> [Temuan] {
        let x = isiHari(c, d), nm = namaTgl(d, now).judul, cal = Calendar.current; var o: [Temuan] = []
        guard !x.isEmpty else { return [Temuan(inti: "\(nm) kosong", alasan: "Belum ada jadwal yang tercatat")] }
        // jam tidur
        let bsk = isiHari(c, cal.date(byAdding: .day, value: 1, to: d)!)
        if let t = x.last(where: { $0.1.lowercased().contains("tidur") })?.0, let b = bsk.first(where: { $0.1.lowercased().contains("bangun") })?.0 {
            let l = Double((b - t + 1440) % 1440) / 60
            o.append(Temuan(inti: "Tidur \(desimal((l * 10).rounded() / 10)) jam", alasan: "Dari jam \(pukul(t / 60, t % 60)) sampai \(pukul(b / 60, b % 60))" + (l < 7 ? ", kurang dari anjuran 7 jam untuk dewasa, majukan jam tidur" : l > 9 ? ", lebih dari 9 jam" : ", sudah cukup untuk pemulihan"), penting: l < 7))
        }
        // bentrok: dua kegiatan berbeda di jam yang sama (minum air tidak dihitung)
        let berat = x.filter { !cocokPola($0.1.lowercased(), "minum") }
        for i in berat.indices.dropFirst() where berat[i].0 == berat[i - 1].0 && berat[i].1 != berat[i - 1].1 { o.append(Temuan(inti: "Bentrok jam \(pukul(berat[i].0 / 60, berat[i].0 % 60))", alasan: "\(berat[i - 1].1) dan \(berat[i].1), geser salah satunya", penting: true)) }
        // jeda makan ke latihan
        if let g = x.first(where: { cocokPola($0.1.lowercased(), "^(gym|latihan|siap-siap gym)") }), let m = x.last(where: { $0.0 < g.0 && cocokPola($0.1.lowercased(), "^(sarapan|makan)") }) {
            let j = g.0 - m.0
            if j < 60 { o.append(Temuan(inti: "Makan terlalu dekat latihan", alasan: "Jaraknya cuma \(j) menit, beri jeda satu sampai dua jam setelah makan besar", penting: true)) }
            else if j <= 240 { o.append(Temuan(inti: "Makan sebelum latihan pas", alasan: "\(m.1) \(PengaturWaktu.sebut(Double(j) * 60)) sebelum \(g.1)")) }
        }
        // waktu kosong terpanjang
        var kos = (0, 0); for i in berat.indices.dropFirst() where berat[i].0 - berat[i - 1].0 > kos.1 - kos.0 { kos = (berat[i - 1].0, berat[i].0) }
        if kos.1 - kos.0 >= 120 { o.append(Temuan(inti: "Celah terpanjang \(PengaturWaktu.sebut(Double(kos.1 - kos.0) * 60))", alasan: "Jam \(pukul(kos.0 / 60, kos.0 % 60)) sampai \(pukul(kos.1 / 60, kos.1 % 60)), cocok untuk tugas yang butuh fokus")) }
        o.append(Temuan(inti: "\(x.count) kegiatan", alasan: "\(nm) mulai \(pukul(x[0].0 / 60, x[0].0 % 60)), terakhir \(pukul(x.last!.0 / 60, x.last!.0 % 60))"))
        return o
    }

    // MARK: Tugas

    static func analisisTugas(_ c: AppConfig, _ now: Date) -> [Temuan] {
        let k = keyFmt.string(from: now), x = c.todos.filter { !$0.isDone(today: k) }; var o: [Temuan] = []
        guard !x.isEmpty else { return [Temuan(inti: "Tugas beres semua", alasan: "Tidak ada yang tertunda")] }
        let lewat = x.filter { !$0.due.isEmpty && $0.due.prefix(10) < k[...] }, tanpa = x.filter { $0.due.isEmpty && !$0.daily }
        if !lewat.isEmpty { o.append(Temuan(inti: "\(lewat.count) tugas lewat tanggal", alasan: lewat.prefix(3).map { inti($0.title) }.joined(separator: ", "), penting: true)) }
        if !tanpa.isEmpty { o.append(Temuan(inti: "\(tanpa.count) tugas tanpa tanggal", alasan: tanpa.prefix(3).map { inti($0.title).replacingOccurrences(of: ",", with: "") }.joined(separator: ", ") + ", beri tanggal atau hapus kalau sudah lewat", penting: tanpa.count > 2)) }
        if let n = x.filter({ $0.due.prefix(10) >= k[...] }).min(by: { $0.due < $1.due }), let d = keyFmt.date(from: String(n.due.prefix(10))) { o.append(Temuan(inti: "Terdekat \(sebutHari(d, now: now))", alasan: inti(n.title))) }
        o.append(Temuan(inti: "\(x.count) belum selesai", alasan: "\(x.filter(\.important).count) di antaranya penting"))
        return o
    }
}
