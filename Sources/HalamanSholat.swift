import SwiftUI
import AppKit

// Halaman Sholat bergaya Jarvis: hitung mundur di cincin, perjalanan matahari dari Subuh sampai Isya,
// dan pengaturan yang baru muncul kalau diminta.

struct PrayerPage: View {
    @ObservedObject var store: Store
    let actions: AppActions
    @State private var atur = false
    @AppStorage(SuaraPengingat.kunci) private var suaraIngat = true

    private static let fTanggal: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "id_ID"); f.dateFormat = "EEEE, d MMMM yyyy"; return f }()
    private static let fHari: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "id_ID"); f.dateFormat = "EEEE, d MMMM"; return f }()

    private var pr: PrayerSettings { store.config.prayer }
    private func jam(_ d: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "HH.mm"; f.timeZone = PrayerCalculator(settings: pr).timeZone; return f.string(from: d)
    }
    private func nama(_ n: PrayerName, _ d: Date) -> String { n == .dzuhur && Calendar.current.component(.weekday, from: d) == 6 ? "Jumat" : n.rawValue }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 5) {
                        TeksSandi(atur ? "Pengaturan sholat" : "Sholat").font(.jaga(size: 36, weight: .bold)).id(atur)
                        Text("\(pr.city), \(Self.fTanggal.string(from: Date())), \(Hijri.text(for: Date(), offset: pr.hijriOffset))").font(.jaga(size: 15)).foregroundColor(.redup)
                    }
                    Spacer()
                    Button(atur ? "Selesai" : "Pengaturan") { withAnimation(.easeOut(duration: 0.28)) { atur.toggle() } }
                }
                if atur { PengaturanSholat(store: store, actions: actions) } else { utama }
            }
            .padding(.horizontal, 28).padding(.vertical, 22)
            .frame(maxWidth: 1240, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color.neonLatar)
    }

    // MARK: Layar utama

    @ViewBuilder private var utama: some View {
        let waktu = PrayerCalculator(settings: pr).times(for: Date())
        TimelineView(.periodic(from: Date(), by: 1)) { c in
            HStack(alignment: .center, spacing: 30) {
                cincin(c.date, waktu).frame(width: 272, height: 272)
                LangitSholat(waktu: waktu.map { (nama($0.0, $0.1), $0.1, $0.0 == .terbit) }, kini: c.date, jam: jam).frame(height: 330)
            }
        }
        .padding(.horizontal, 26).padding(.vertical, 20)
        .background(PanelBG(20))
        .muncul()
        HStack(alignment: .top, spacing: 18) { puasa; azan; sebelum }
    }

    private func cincin(_ now: Date, _ hari: [(PrayerName, Date)]) -> some View {
        let calc = PrayerCalculator(settings: pr), cal = Calendar.current
        let semua = (-1...1).flatMap { k in cal.date(byAdding: .day, value: k, to: now).map { calc.times(for: $0).filter { $0.0 != .terbit } } ?? [] }
        let lalu = semua.last { $0.1 <= now }, nanti = semua.first { $0.1 > now }
        let sisa = nanti.map { max(0, Int($0.1.timeIntervalSince(now).rounded(.up))) } ?? 0
        let maju = lalu.flatMap { l in nanti.map { now.timeIntervalSince(l.1) / max(1, $0.1.timeIntervalSince(l.1)) } } ?? 0
        let dekat = sisa <= 900
        return ZStack {
            CincinJarvis(maju: maju, warna: dekat ? .emasJ : .cahaya)
            VStack(spacing: 3) {
                Text(nanti.map { nama($0.0, $0.1) } ?? "").font(.jaga(size: 27)).foregroundColor(dekat ? .emasJ : .primary)
                Text(sisa >= 3600 ? String(format: "%d:%02d:%02d", sisa / 3600, sisa / 60 % 60, sisa % 60) : String(format: "%02d:%02d", sisa / 60, sisa % 60))
                    .font(.jaga(size: 42)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).frame(width: 196)
                Text(nanti.map { "pukul \(jam($0.1)) \(pr.zoneLabel)" } ?? "").font(.jaga(size: 15)).foregroundColor(.redup)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Tiga panel bawah

    private func panel<V: View>(_ ikon: String, _ judul: String, @ViewBuilder _ isi: () -> V) -> some View {
        HStack(alignment: .top, spacing: 15) {
            IkonHologram(symbol: ikon, size: 48)
            VStack(alignment: .leading, spacing: 5) {
                Text(judul).font(.jaga(size: 14)).foregroundColor(.redup)
                isi()
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 128, alignment: .topLeading)
        .background(PanelBG(18))
        .muncul()
    }
    private func besar(_ t: String) -> some View { Text(t).font(.jaga(size: 20)).lineLimit(2).fixedSize(horizontal: false, vertical: true) }
    private func kecil(_ t: String) -> some View { Text(t).font(.jaga(size: 13.5)).foregroundColor(.redup).lineLimit(2).fixedSize(horizontal: false, vertical: true) }

    private var puasa: some View {
        let cal = Calendar.current, h = Hijri.components(for: Date(), offset: pr.hijriOffset)
        let sunnah = (0...40).lazy.compactMap { k -> (Int, Date, [String])? in
            guard let d = cal.date(byAdding: .day, value: k, to: Date()) else { return nil }
            let a = Scheduler.puasaSunnah(d, offset: pr.hijriOffset); return a.isEmpty ? nil : (k, d, a)
        }.first
        return panel("moon", h.month == 9 ? "Ramadhan" : "Puasa sunnah berikutnya") {
            if h.month == 9 {
                besar("Hari ke-\(h.day)")
                kecil("Buka pukul " + (PrayerCalculator(settings: pr).times(for: Date()).first { $0.0 == .maghrib }.map { jam($0.1) } ?? ""))
            } else if let s = sunnah {
                besar(Self.fHari.string(from: s.1))
                kecil(s.2.joined(separator: " dan ") + (s.0 == 0 ? ", hari ini" : s.0 == 1 ? ", besok" : ", \(s.0) hari lagi"))
            }
        }
    }

    private var azan: some View {
        panel("speaker.wave.2", "Azan") {
            besar(!pr.enabled ? "Dimatikan" : pr.sound.hasPrefix("/") ? "Azan pilihanmu" : "Nada \(pr.sound)")
            HStack(spacing: 10) {
                Button("Dengarkan") { AksiSholat.tes(store, actions) }
                Toggle("Aktif", isOn: $store.config.prayer.enabled)
            }.padding(.top, 3)
        }
    }

    private var sebelum: some View {
        panel("bell", "Sebelum masuk waktu") {
            besar(pr.minutesBefore > 0 ? "\(pr.minutesBefore) menit sebelumnya" : suaraIngat ? "5 menit sebelumnya" : "Tidak diingatkan")
            if pr.minutesBefore == 0 { Toggle("Dengan suara", isOn: $suaraIngat).padding(.top, 3) }
        }
    }
}

// MARK: - Perjalanan matahari

/// Garis naik turunnya matahari hari ini. Waktu sholat jadi titik di garis itu, dan matahari atau bulan berjalan di atasnya.
private struct LangitSholat: View {
    let waktu: [(String, Date, Bool)]
    let kini: Date
    let jam: (Date) -> String

    private struct Skala {
        let a, b, terbit, maghrib: Double, uk: CGSize
        var hor: CGFloat { uk.height * 0.68 }
        var tinggi: CGFloat { uk.height * 0.44 }
        func x(_ s: Double) -> CGFloat { 26 + (uk.width - 52) * CGFloat((s - a) / (b - a)) }
        func y(_ s: Double) -> CGFloat {
            let v = sin(Double.pi * (s - terbit) / (maghrib - terbit))
            return hor - CGFloat(v >= 0 ? v * Double(tinggi) : -0.42 * (1 - exp(v / 0.42)) * Double(uk.height) * 0.42)
        }
        func titik(_ s: Double) -> CGPoint { CGPoint(x: x(s), y: y(s)) }
        func jalur(_ p: Double, _ q: Double) -> Path {
            Path { j in for i in 0...90 { let k = titik(p + (q - p) * Double(i) / 90); if i == 0 { j.move(to: k) } else { j.addLine(to: k) } } }
        }
        var ufuk: Path {
            Path { j in
                j.move(to: CGPoint(x: 26, y: hor)); j.addLine(to: CGPoint(x: uk.width - 26, y: hor))
                var s = (a / 3600).rounded(.up) * 3600
                while s < b { j.move(to: CGPoint(x: x(s), y: hor - 3)); j.addLine(to: CGPoint(x: x(s), y: hor + 3)); s += 3600 }
            }
        }
    }

    var body: some View {
        GeometryReader { geo in
            if waktu.count >= 6 { isi(geo.size) }
        }
        .accessibilityElement()
        .accessibilityLabel(waktu.map { "\($0.0) \(jam($0.1))" }.joined(separator: ", "))
    }

    private func isi(_ uk: CGSize) -> some View {
        let t = waktu.map { $0.1.timeIntervalSince1970 }
        let k = Skala(a: t[0] - 2700, b: t[5] + 2700, terbit: t[1], maghrib: t[4], uk: uk)
        let now = min(max(kini.timeIntervalSince1970, k.a), k.b), siang = now > k.terbit && now < k.maghrib
        let warna: Color = siang ? .emasJ : .cahaya, m = k.titik(now)
        return ZStack {
            k.ufuk.stroke(Color.cahaya.opacity(0.32), lineWidth: 1)
            k.jalur(k.terbit, k.maghrib).fill(LinearGradient(colors: [Color.emasJ.opacity(0.15), Color.emasJ.opacity(0)], startPoint: .top, endPoint: .bottom))
            k.jalur(k.a, k.b).stroke(Color.cahaya.opacity(0.28), style: StrokeStyle(lineWidth: 1.4, dash: [2, 5]))
            k.jalur(k.a, now).stroke(Color.cahaya.opacity(0.10), style: StrokeStyle(lineWidth: 9, lineCap: .round))
            k.jalur(k.a, now).stroke(Color.cahaya.opacity(0.9), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            ForEach(waktu.indices, id: \.self) { i in tanda(i, k.titik(t[i])) }
            Circle().fill(RadialGradient(colors: [warna.opacity(0.55), warna.opacity(0)], center: .center, startRadius: 2, endRadius: 34)).frame(width: 68, height: 68).position(m)
            Circle().fill(siang ? Color(red: 1, green: 0.93, blue: 0.72) : Color(red: 0.86, green: 0.96, blue: 1)).frame(width: 18, height: 18).position(m)
        }
    }

    /// Titik satu waktu sholat. Subuh dan Isya ditulis di bawah garis, sisanya di atas; yang berdekatan digeser menjauh.
    private func tanda(_ i: Int, _ p: CGPoint) -> some View {
        let w = waktu[i], lewat = w.1 <= kini, pilih = w.0 == waktu.first { !$0.2 && $0.1 > kini }?.0
        let c: Color = pilih ? .emasJ : lewat ? .cahaya : Color(red: 0.80, green: 0.93, blue: 0.99), r: CGFloat = w.2 ? 6 : 11
        let bawah = i == 0 || i == 5, geser: CGFloat = i == 1 ? -8 : i == 4 ? 8 : 0, jauh: CGFloat = w.2 ? 39 : 47
        return ZStack {
            Circle().fill(pilih ? c : Color(red: 0.02, green: 0.06, blue: 0.09)).frame(width: r, height: r).position(p)
            Circle().stroke(c.opacity(lewat ? 0.75 : 1), lineWidth: 1.5).frame(width: r, height: r).position(p)
            if pilih { Circle().stroke(c.opacity(0.5), lineWidth: 1).frame(width: 24, height: 24).position(p) }
            VStack(spacing: 0) {
                Text(w.0).font(.jaga(size: w.2 ? 13 : 16)).foregroundColor(pilih ? .emasJ : lewat ? .redup : Color(red: 0.80, green: 0.91, blue: 0.97))
                Text(jam(w.1)).font(.jaga(size: w.2 ? 17 : 27)).monospacedDigit().foregroundColor(pilih ? .emasJ : lewat ? .redup : .white)
            }
            .fixedSize().position(x: p.x + geser, y: bawah ? p.y + jauh : p.y - jauh)
        }
    }
}

// MARK: - Pengaturan

enum AksiSholat {
    static func tes(_ store: Store, _ actions: AppActions) {
        let p = store.config.prayer, calc = PrayerCalculator(settings: p)
        let f = DateFormatter(); f.dateFormat = "HH:mm"; f.timeZone = calc.timeZone
        let t = calc.times(for: Date()).first { $0.0 == .maghrib }?.1 ?? Date()
        actions.testItem(Scheduler.prayerItem(name: .maghrib, time: t, settings: p, formatter: f, key: "tes"))
    }

    static func pilihAzan(_ store: Store) {
        let panel = NSOpenPanel()
        panel.allowedFileTypes = ["mp3", "m4a", "wav", "aiff", "aif", "caf"]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard NSSound(contentsOf: url, byReference: true) != nil else {
            let a = NSAlert()
            a.messageText = "File itu tidak bisa diputar"
            a.informativeText = "Coba file azan lain dalam format MP3 atau M4A."
            a.runModal()
            return
        }
        let dest = store.directory.appendingPathComponent("adzan." + url.pathExtension.lowercased())
        if url.standardizedFileURL != dest.standardizedFileURL {
            guard let isi = try? Data(contentsOf: url), (try? isi.write(to: dest, options: .atomic)) != nil else { return }
        }
        store.config.prayer.sound = dest.path
    }
}

/// Sakelar geser bergaya Jarvis
struct SakelarJarvis: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { withAnimation(.easeOut(duration: 0.16)) { configuration.isOn.toggle() }; Bunyi.klik.main() } label: {
            ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                Kapsul().fill(Color.cahaya.opacity(configuration.isOn ? 0.28 : 0.05))
                Kapsul().stroke(Color.cahaya.opacity(configuration.isOn ? 0.95 : 0.4), lineWidth: 1)
                Kapsul().fill(configuration.isOn ? Color.cahaya : Color.redup).frame(width: 19, height: 14).padding(3)
            }.frame(width: 46, height: 21).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

struct PengaturanSholat: View {
    @ObservedObject var store: Store
    let actions: AppActions

    private struct Baris<V: View>: View {
        let judul: String, ket: String, isi: V
        init(_ j: String, _ k: String = "", @ViewBuilder _ i: () -> V) { judul = j; ket = k; isi = i() }
        var body: some View {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(judul).font(.jaga(size: 15))
                    if !ket.isEmpty { Text(ket).font(.jaga(size: 12.5)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: 8)
                isi
            }
            .padding(.vertical, 11)
            .overlay(alignment: .bottom) { Rectangle().fill(Color.cahaya.opacity(0.12)).frame(height: 1) }
        }
    }
    private struct Angka: View {
        @Binding var n: Int
        let batas: ClosedRange<Int>, langkah: Int, teks: (Int) -> String
        var body: some View {
            HStack(spacing: 8) {
                Button { n = max(batas.lowerBound, n - langkah) } label: { Image(systemName: "minus") }.disabled(n <= batas.lowerBound).accessibilityLabel("Kurangi")
                Text(teks(n)).font(.jaga(size: 15)).monospacedDigit().frame(minWidth: 88)
                Button { n = min(batas.upperBound, n + langkah) } label: { Image(systemName: "plus") }.disabled(n >= batas.upperBound).accessibilityLabel("Tambah")
            }
        }
    }
    private func sakelar(_ b: Binding<Bool>, _ nama: String) -> some View { Toggle(nama, isOn: b).toggleStyle(SakelarJarvis()).accessibilityLabel(nama) }
    private func panel<V: View>(_ ikon: String, _ judul: String, @ViewBuilder _ isi: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) { IkonHologram(symbol: ikon, size: 36); Text(judul).font(.jaga(size: 19)) }.padding(.bottom, 8)
            isi()
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .topLeading).background(PanelBG(18)).muncul()
    }

    private var kustom: Bool { !CityPreset.all.contains { $0.name == store.config.prayer.city } }

    var body: some View {
        let p = $store.config.prayer, v = store.config.prayer
        HStack(alignment: .top, spacing: 18) {
            VStack(spacing: 18) {
                panel("speaker.wave.2", "Azan") {
                    Baris("Pengingat waktu sholat") { sakelar(p.enabled, "Pengingat waktu sholat") }
                    Baris("Suara", Azan.terakhir.isEmpty ? "" : "Terakhir: " + Azan.terakhir) {
                        Picker("Suara", selection: p.sound) {
                            ForEach(systemSounds, id: \.self) { Text($0).tag($0) }
                            if v.sound.hasPrefix("/") { Text("Azan pilihanmu").tag(v.sound) }
                        }.labelsHidden().frame(width: 170)
                    }
                    Baris("Ganti berkas azan", "MP3 atau M4A") { HStack { Button("Dengarkan") { AksiSholat.tes(store, actions) }; Button("Pilih berkas") { AksiSholat.pilihAzan(store) } } }
                    Baris("Majukan pengingat", "Nol berarti azan tepat waktu") { Angka(n: p.minutesBefore, batas: 0...60, langkah: 1) { "\($0) menit" } }
                    Baris("Nama panggilan") { TextField("Nama", text: p.userName).frame(width: 170) }
                }
                Text("Azan berbunyi selama Jagaku terbuka dan Mac tidak ditidurkan. Layar boleh mati.").font(.jaga(size: 13)).foregroundColor(.redup).frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(spacing: 18) {
                panel("location", "Lokasi") {
                    Baris("Ikuti lokasi terkini", "Dicek saat aplikasi dibuka dan tiap jam") { sakelar(otomatis, "Ikuti lokasi terkini") }
                    if v.autoLocation {
                        Baris("Kota sekarang", status) { Button("Perbarui") { actions.location?.refresh() } }
                    } else {
                        Baris("Kota") {
                            Picker("Kota", selection: kota) { ForEach(CityPreset.all) { c in Text("\(c.name) (\(c.label))").tag(c.name) }; Text("Kustom").tag("Kustom") }.labelsHidden().frame(width: 220)
                        }
                        if kustom {
                            Baris("Titik lokasi") {
                                HStack { TextField("Lintang", value: p.latitude, format: .number).frame(width: 90); TextField("Bujur", value: p.longitude, format: .number).frame(width: 90); TextField("UTC", value: p.timezone, format: .number).frame(width: 50); TextField("Zona", text: p.zoneLabel).frame(width: 60) }
                            }
                        }
                    }
                }
                panel("moon", "Puasa") {
                    Baris("Ingatkan puasa sunnah", "Malam sebelumnya") { sakelar(p.puasaSunnah, "Ingatkan puasa sunnah") }
                    Baris("Jam pengingat malam") { Angka(n: p.eveningHour, batas: 17...23, langkah: 1) { "\($0).00" } }
                    Baris("Mode Ramadhan", "Sahur, imsak, dan berbuka") { sakelar(p.ramadhanMode, "Mode Ramadhan") }
                    Baris("Pengingat sahur", "Sebelum Subuh") { Angka(n: p.sahurMinutes, batas: 20...120, langkah: 5) { "\($0) menit" } }
                    Baris("Koreksi tanggal Hijriah", "Kalau beda sehari dengan Kemenag") { Angka(n: p.hijriOffset, batas: -2...2, langkah: 1) { ($0 > 0 ? "+" : "") + "\($0) hari" } }
                }
            }
        }
    }

    private var otomatis: Binding<Bool> {
        Binding(get: { store.config.prayer.autoLocation }, set: { on in store.config.prayer.autoLocation = on; if on { actions.location?.refresh() } })
    }
    private var status: String { let s = actions.location?.status ?? ""; return s.isEmpty ? store.config.prayer.city : s }
    private var kota: Binding<String> {
        Binding(get: { kustom ? "Kustom" : store.config.prayer.city }, set: { name in
            guard let c = CityPreset.all.first(where: { $0.name == name }) else { if name == "Kustom" { store.config.prayer.city = "Lokasiku" }; return }
            var q = store.config.prayer
            q.city = c.name; q.latitude = c.lat; q.longitude = c.lon; q.timezone = c.tz; q.zoneLabel = c.label
            store.config.prayer = q
        })
    }
}
