import SwiftUI
import AppKit
import WebKit
import Combine

/// Layar utama minimalis: jam, jadwal berikutnya, dan bola cahaya yang bergetar mengikuti suara.
/// Gambarnya halaman lokal (Resources/jarvis), jadi tetap jalan tanpa internet.
enum LayarJarvis {
    static let kunci = "jagaku.layarJarvis"
    static var aktif: Bool { UserDefaults.standard.object(forKey: kunci) as? Bool ?? true }
}

struct JarvisHome: NSViewRepresentable {
    let store: Store
    let actions: AppActions
    let buka: (Page) -> Void
    let menu: () -> Void

    func makeCoordinator() -> Otak { Otak(self) }

    func makeNSView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration()
        c.userContentController.add(PenerimaLemah(context.coordinator), name: "jarvis")
        let w = WKWebView(frame: NSRect(x: 0, y: 0, width: 1060, height: 700), configuration: c)
        w.setValue(false, forKey: "drawsBackground")   // tidak berkedip putih saat dibuka
        context.coordinator.pasang(w)
        let dir = WidgetAssets.directory.map { URL(fileURLWithPath: $0) } ?? Bundle.main.resourceURL ?? URL(fileURLWithPath: "/")
        let f = dir.appendingPathComponent("jarvis/index.html")
        let mutlak = URL(fileURLWithPath: f.path)
        w.loadFileURL(mutlak, allowingReadAccessTo: mutlak.deletingLastPathComponent())
        return w
    }
    func updateNSView(_ w: WKWebView, context: Context) { context.coordinator.induk = self }
    static func dismantleNSView(_ w: WKWebView, coordinator: Otak) {
        coordinator.lepas()
        w.configuration.userContentController.removeScriptMessageHandler(forName: "jarvis")
    }

    /// WKUserContentController menahan penerimanya; perantara ini mencegah layar lama menumpuk di memori.
    final class PenerimaLemah: NSObject, WKScriptMessageHandler {
        weak var tujuan: Otak?
        init(_ t: Otak) { tujuan = t }
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
            guard m.frameInfo.isMainFrame, m.frameInfo.request.url?.isFileURL == true, let k = m.body as? String else { return }
            tujuan?.pesan(k)
        }
    }

    final class Otak: NSObject {
        var induk: JarvisHome
        private weak var web: WKWebView?
        private var pantau: Set<AnyCancellable> = []
        private var jam: Timer?
        private var siap = false
        private var suaraLama = ""

        /// true = hologram di luar aplikasi, bukan layar utama
        private let luar: Bool
        init(_ i: JarvisHome, luar: Bool = false) { induk = i; self.luar = luar }

        func pasang(_ w: WKWebView) {
            web = w
            let va = VoiceAssistant.shared
            if !luar { va.layarUtama = w; va.daftarBola(w, true) }
            va.objectWillChange
                .throttle(for: .milliseconds(60), scheduler: RunLoop.main, latest: true)
                .sink { [weak self] _ in DispatchQueue.main.async { self?.kirimSuara() } }
                .store(in: &pantau)
            va.pengukur.$nilai
                .sink { [weak self] n in if self?.siap == true, va.phase == .listening { self?.web?.evaluateJavaScript("jarvis.level(\(n))", completionHandler: nil) } }
                .store(in: &pantau)
            NotificationCenter.default.publisher(for: .jagaConfigChanged)
                .debounce(for: .milliseconds(200), scheduler: RunLoop.main)
                .sink { [weak self] _ in self?.kirimData() }
                .store(in: &pantau)
            NotificationCenter.default.publisher(for: Misi.perubahan).receive(on: RunLoop.main).sink { [weak self] _ in self?.kirimData() }.store(in: &pantau)
            NotificationCenter.default.publisher(for: Cuaca.perubahan).receive(on: RunLoop.main).sink { [weak self] _ in self?.kirimData() }.store(in: &pantau)
            NotificationCenter.default.publisher(for: .jagaWaktu).receive(on: RunLoop.main).sink { [weak self] _ in self?.kirimWaktu() }.store(in: &pantau)
            let t = Timer(timeInterval: 20, repeats: true) { [weak self] _ in self?.kirimData() }
            RunLoop.main.add(t, forMode: .common)
            jam = t
        }
        func lepas() {
            jam?.invalidate(); jam = nil; pantau.removeAll(); siap = false
            let va = VoiceAssistant.shared
            if let w = web {   // jangan sampai mematikan layar baru yang sudah menggantikannya
                if va.layarUtama === w { va.layarUtama = nil }
                va.daftarBola(w, false)
            }
        }

        func pesan(_ k: String) {
            let va = VoiceAssistant.shared
            switch k {
            case "siap": siap = true; suaraLama = ""; kirimData(); kirimWaktu(); kirimSuara()
            case "bola": if AppCommand.sedangBunyi() { AppCommand.diamkan() } else { va.toggle() }
            case let b where b.hasPrefix("waktu:"): aksiWaktu(b.split(separator: ":").map(String.init))
            case "luar:selesai": HologramLuar.shared.tutup()
            case let b where b.hasPrefix("bunyi:"):
                guard luar == HologramLuar.shared.terbuka else { break }   // hanya satu layar yang bersuara
                Bunyi(rawValue: String(b.dropFirst(6)))?.main()
            case let b where b.hasPrefix("air:"):
                let n = String(b.dropFirst(4)), c = induk.store.config
                if n == "batal" { Bunyi.klik.main(); Misi.batalMinum(Date()) } else { Misi.minum(c, Int(n), Date()) }
            case let b where b.hasPrefix("misi:"):
                let k = String(b.dropFirst(5)), c = induk.store.config, now = Date()
                guard let x = Misi.daftar(c, now).first(where: { $0.kunci == k }) else { break }
                (x.selesai ? Bunyi.klik : .selesai).main()
                if k.hasPrefix("tugas-"), let i = c.todos.firstIndex(where: { "tugas-" + $0.id.uuidString.lowercased() == k }) { induk.store.config.todos[i].toggle(today: Store.todayKey) }
                else if x.jenis == "minum", let r = c.reminders.first(where: { $0.id.uuidString.lowercased() == k }) { Misi.isiPenuh(r, now) }
                else { Misi.tandai(k, !x.selesai, now) }
            case "peta:buka":
                petaTerbuka = true; AppCommand.petaTampil = true; kirimPeta()
                let p = induk.store.config.prayer
                pesawat?.berhenti()
                pesawat = Pesawat(pusat: (p.latitude, p.longitude), terlihat: { [weak self] in self?.web?.window.map { $0.isVisible && $0.occlusionState.contains(.visible) } ?? false }) { [weak self] a in self?.panggil("pesawat", a) }
                pesawat?.mulai()
            case let b where b.hasPrefix("pesawat:"):
                let a = b.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
                if a.count == 3 { pesawat?.cariRute(hex: a[1], panggilan: a[2]) { [weak self] r in self?.panggil("pesawatRute", r) } }
            case "peta:tutup": petaTerbuka = false; AppCommand.petaTampil = false; pesawat?.berhenti(); pesawat = nil
            case "izin": va.mintaIzin(bukaPengaturan: true)
            case "tutup": if !luar { va.batalDengar() }
            case let b where b.hasPrefix("ketik:"): va.batalDengar(); va.send(String(b.dropFirst(6)), ketikan: true)
            case "menu": va.batalDengar(); induk.menu()
            case "belanja": va.batalDengar(); NotificationCenter.default.post(name: .jagaBukaBelanja, object: nil)
            case "jadwal": va.batalDengar(); induk.buka(.schedule)
            case "tugas": va.batalDengar(); induk.buka(.todo)
            case "sholat": va.batalDengar(); induk.buka(.prayer)
            case "latihan": va.batalDengar(); induk.buka(.gym)
            default: break
            }
        }

        private func panggil(_ f: String, _ isi: Any) {
            guard siap, let d = try? JSONSerialization.data(withJSONObject: isi), let j = String(data: d, encoding: .utf8) else { return }
            web?.evaluateJavaScript("jarvis.\(f)(\(j))", completionHandler: nil)
        }

        private func aksiWaktu(_ a: [String]) {
            let w = PengaturWaktu.shared; Bunyi.klik.main()
            switch (a.count > 1 ? a[1] : "", a.count > 2 ? a[2] : "") {
            case ("diam", _): AppCommand.diamkan()
            case ("jeda", "sw"): if w.stopwatch?.mulai != nil { w.stopwatchJeda() } else { w.stopwatchMulai() }
            case ("stop", "sw"): w.stopwatchHapus()
            case ("jeda", let id): w.jedaAtauLanjut(id)
            case ("stop", let id): w.hapus([id])
            default: break
            }
        }
        private func kirimWaktu() {
            let w = PengaturWaktu.shared
            var isi: [String: Any] = ["timer": w.timer.sorted { $0.sisa(Date()) < $1.sisa(Date()) }.map { t -> [String: Any] in
                ["id": t.id, "nama": t.sebutan, "durasi": t.durasi, "akhir": t.akhir.timeIntervalSince1970 * 1000, "jeda": t.jeda.map { $0 as Any } ?? NSNull(), "habis": t.habis] }]
            if let s = w.stopwatch { isi["sw"] = ["mulai": s.mulai.map { $0.timeIntervalSince1970 * 1000 as Any } ?? NSNull(), "simpan": s.simpan, "putaran": s.putaran] as [String: Any] }
            panggil("waktu", isi)
        }

        private func kirimSuara() {
            let v = VoiceAssistant.shared
            let fasa: String
            switch v.phase {
            case .idle: fasa = "idle"
            case .listening: fasa = "listening"
            case .working: fasa = "working"
            case .speaking: fasa = "speaking"
            }
            let akhir = v.entries.last
            var isi: [String: Any] = ["fasa": fasa, "teks": v.liveText, "jawab": akhir.map { $0.fromUser ? "" : $0.text } ?? "",
                                         "galat": v.lastError ?? "", "sapa": v.isFollowUp ? "Masih mendengarkan" : v.greeting.isEmpty ? "Ya, Aim?" : v.greeting, "n": "\(v.entries.count)", "awal": ""]
            let tanda = isi.sorted { $0.key < $1.key }.map { "\($0.value)" }.joined(separator: "\u{1}")
            // Saat layar baru dibuka, percakapan lama tidak ditampilkan lagi; jawaban yang baru saja keluar tetap tampil.
            if suaraLama.isEmpty, (akhir?.date).map({ Date().timeIntervalSince($0) > 12 }) ?? true { isi["awal"] = "1" }
            func isiKartu(_ k: AppCommand.Kartu) -> [String: Any] { ["judul": k.judul, "sub": k.sub, "jenis": k.jenis, "baris": k.baris] }
            if let k = v.kartu { isi["kartu"] = isiKartu(k).merging(["susul": v.susul.map(isiKartu), "ulang": v.ulangSusul]) { $1 } } else { isi["kartu"] = NSNull() }
            if siap, tanda != suaraLama { suaraLama = tanda; panggil("suara", isi) }
        }

        // MARK: Isi layar

        private static let hm: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH.mm"; return f }()
        static func judul(_ s: String) -> String {
            s.replacingOccurrences(of: #"\s*\(.*?\)"#, with: "", options: .regularExpression).replacingOccurrences(of: " · ", with: " ")
        }

        /// Belanja sengaja tidak ditampilkan di layar utama (tetap bisa ditanya lewat suara).
        static func soalBelanja(_ s: String) -> Bool { s.range(of: "belanja", options: .caseInsensitive) != nil }

        /// Agenda yang tersisa hari ini: latihan, sholat, jadwal harian, dan reminder. Tiap baris [jam, judul, jenis, waktu ms]; layar hanya menampilkan 3 terdekat.
        static func agenda(_ cfg: AppConfig, _ semua: [AgendaItem], now: Date) -> [[String]] {
            let cal = Calendar.current
            let gymRem = Set(cfg.reminders.filter { $0.gymPlan != nil }.map { "r-\($0.id)-" })
            var baris: [(Date, String, String)] = []
            for a in semua where !soalBelanja(a.title) {
                if a.kind == .prayer {
                    // jam sholatnya, bukan jam pengingatnya
                    let maju = a.id.hasPrefix("p-buka") ? 0 : Double(cfg.prayer.minutesBefore) * 60
                    let nama = a.title.replacingOccurrences(of: #"^(Waktunya |\d+ menit lagi )"#, with: "", options: .regularExpression)
                    baris.append((a.date.addingTimeInterval(maju), nama.prefix(1).uppercased() + nama.dropFirst(), "sholat"))
                } else {
                    let gym = gymRem.contains { a.id.hasPrefix($0) } || a.title.range(of: #"^(gym|latihan|siap-siap gym)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
                    baris.append((a.date, judul(a.title), gym ? "gym" : a.title.range(of: #"\b(minum|camilan)\b"#, options: [.regularExpression, .caseInsensitive]) != nil ? "ringan" : ""))
                }
            }
            // jadwal latihan yang pengingatnya mati tetap ditampilkan
            let w = cal.component(.weekday, from: now)
            for g in cfg.gymPlans where g.days.contains(w) && !cfg.reminders.contains(where: { $0.enabled && $0.gymPlan == g.id.uuidString.lowercased() }) {
                if let d = cal.date(bySettingHour: g.hour, minute: g.minute, second: 0, of: now) { baris.append((d, g.name, "gym")) }
            }
            return baris.filter { $0.0 > now }.sorted { $0.0 < $1.0 }.map { [hm.string(from: $0.0), $0.1, $0.2, String(Int($0.0.timeIntervalSince1970 * 1000))] }
        }

        static func isi(_ store: Store, _ actions: AppActions, now: Date = Date()) -> [String: Any] {
            let cal = Calendar.current, cfg = store.config
            let besok = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now))!
            let sekarang = actions.agendaFor(now)
            let hariIni = sekarang.first { $0.date > now && $0.kind != .prayer && !soalBelanja($0.title) }
            let next = hariIni ?? actions.agendaFor(besok).first { $0.kind != .prayer && !soalBelanja($0.title) }
            var out: [String: Any] = [:]
            // "Berikutnya" harus sama dengan baris teratas agenda, termasuk sholat
            let sholatDulu = sekarang.first { $0.kind == .prayer && $0.date > now }
            if let s = sholatDulu, s.date.addingTimeInterval(Double(cfg.prayer.minutesBefore) * 60) <= (hariIni?.date ?? .distantFuture), let b = agenda(cfg, sekarang, now: now).first {
                out["next"] = ["judul": b[1], "ts": s.date.addingTimeInterval(s.id.hasPrefix("p-buka") ? 0 : Double(cfg.prayer.minutesBefore) * 60).timeIntervalSince1970 * 1000]
            } else if let n = next { out["next"] = ["judul": judul(n.title), "ts": n.date.timeIntervalSince1970 * 1000] } else { out["next"] = NSNull() }

            let jadwal = next.map { (hariIni == nil ? "Besok " : "") + hm.string(from: $0.date) + ", " + judul($0.title) } ?? "Belum ada"
            var belanja = "Daftar belanja"
            if let b = cfg.budget, let l = b.berikutnya(now: now) {
                let tk = b.ticks[Anggaran.kunci(l, now: now)] ?? [:], sisa = l.items.filter { tk[$0.id] == nil }
                let d = Anggaran.tanggal(l, now: now)
                let hari = cal.isDate(d, inSameDayAs: now) ? "Hari ini" : cal.isDate(d, inSameDayAs: besok) ? "Besok" : l.name
                belanja = sisa.isEmpty ? "Sudah beres" : "\(hari), \(Anggaran.rp(sisa.reduce(0) { $0 + $1.p }))"
            }
            let n = cfg.todos.filter { !$0.isDone(today: Store.todayKey) }.count
            let sholat = actions.nextPrayer().map { "\($0.name) \(hm.string(from: $0.date))" } ?? "Pengingat mati"
            func latihan(_ d: Date) -> GymPlan? {
                let w = cal.component(.weekday, from: d)
                return cfg.gymPlans.filter { $0.days.contains(w) }.min { $0.hour * 60 + $0.minute < $1.hour * 60 + $1.minute }
            }
            let gym = latihan(now).map { "\($0.name), \($0.exercises.count) gerakan" } ?? latihan(besok).map { "Besok \($0.name)" } ?? "Libur hari ini"
            let tersisa = agenda(cfg, sekarang, now: now)
            out["besok"] = tersisa.isEmpty
            let tampil = tersisa.isEmpty ? agenda(cfg, actions.agendaFor(besok), now: besok) : tersisa
            out["agenda"] = tampil
            // "Berikutnya" selalu sama dengan baris teratas
            if let b = tampil.first, let ts = Double(b[3]) { out["next"] = ["judul": b[1], "ts": ts] }
            // langit mengikuti matahari dan cuaca di kota yang dipilih
            Cuaca.segarkan(cfg.prayer, now: now)
            var langit: [String: Any] = [:]
            for (n, d) in PrayerCalculator(settings: cfg.prayer).times(for: now) { langit["\(n)"] = d.timeIntervalSince1970 * 1000 }
            langit["lat"] = cfg.prayer.latitude; langit["lon"] = cfg.prayer.longitude   // untuk letak dan bentuk bulan
            out["langit"] = langit
            if let c = Cuaca.layar(cfg.prayer, now) { out["cuaca"] = c }
            out["misi"] = Misi.layar(cfg, now)
            out["kotaLain"] = PetaCuaca.kotaBesar
            out["item"] = [jadwal, belanja, n == 0 ? "Sudah beres" : "\(n) belum selesai", sholat, gym]
            return out
        }
        private func kirimData() {
            var d = Self.isi(induk.store, induk.actions)
            d["izin"] = VoiceAssistant.shared.masalahIzin ?? ""
            panggil("data", d)
            kirimPeta()
        }

        // MARK: Peta cuaca

        private var pesawat: Pesawat?
        private var petaTerbuka = false, kotaSiap = false, kotaTerkirim = "", petaMinta = Date.distantPast, petaLengkap = false
        /// Dipanggil tiap 20 detik; mengunduh hanya kalau layarnya kelihatan dan radar yang baru sudah waktunya terbit
        private func kirimPeta() {
            guard !luar, siap, let w = web?.window, w.isVisible, w.occlusionState.contains(.visible) else { return }
            let p = induk.store.config.prayer, now = Date()
            if petaTerbuka, let k = PetaCuaca.pusat(p), kotaTerkirim != k.name {
                kotaTerkirim = k.name
                PetaCuaca.kota(k) { [weak self] j in
                    guard let s = self else { return }
                    if let j = j { s.web?.evaluateJavaScript("jarvis.petaKota(\(j));1") { _, e in if let e = e { PetaCuaca.catatan += " js:\(e)" } } } else { s.kotaTerkirim = "" }
                }
            }
            if !kotaSiap, !petaTerbuka, let k = PetaCuaca.pusat(p) { kotaSiap = true; PetaCuaca.kota(k) { _ in } }   // supaya petanya langsung ada saat pertama dibuka
            guard now.timeIntervalSince(petaMinta) > 300 || petaTerbuka && !petaLengkap, let k = PetaCuaca.pusat(p) else { return }
            petaMinta = now; petaLengkap = petaTerbuka
            PetaCuaca.langsung(k, lengkap: petaTerbuka) { [weak self] d in if !d.isEmpty { self?.panggil("petaLangsung", d) } }
        }
    }
}

/// Penanda untuk halaman yang punya bola sendiri, supaya bola melayang tidak ikut muncul.
struct PenandaBola: NSViewRepresentable {
    final class Titik: NSView {
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); VoiceAssistant.shared.daftarBola(self, window != nil) }
    }
    func makeNSView(context: Context) -> NSView { Titik() }
    func updateNSView(_ v: NSView, context: Context) {}
    static func dismantleNSView(_ v: NSView, coordinator: ()) { VoiceAssistant.shared.daftarBola(v, false) }
}

/// Bola cahaya saja (tanpa jam dan menu), sama persis dengan yang di layar utama. Dipakai bola melayang dan halaman Asisten Suara.
struct BolaJarvis: NSViewRepresentable {
    final class Otak: NSObject, WKNavigationDelegate {
        weak var web: WKWebView?
        var pantau: AnyCancellable?
        var pantauLevel: AnyCancellable?
        private var fasa = ""
        func mulai(_ w: WKWebView) {
            web = w
            w.navigationDelegate = self
            pantauLevel = VoiceAssistant.shared.pengukur.$nilai.sink { [weak self] n in
                if VoiceAssistant.shared.phase == .listening { self?.web?.evaluateJavaScript("jarvis.level(\(n))", completionHandler: nil) }
            }
            pantau = VoiceAssistant.shared.objectWillChange
                .throttle(for: .milliseconds(60), scheduler: RunLoop.main, latest: true)
                .sink { [weak self] _ in DispatchQueue.main.async { self?.kirim() } }
        }
        func webView(_ w: WKWebView, didFinish n: WKNavigation!) { fasa = ""; kirim() }
        private func kirim() {
            let v = VoiceAssistant.shared, f: String
            switch v.phase { case .idle: f = "idle"; case .listening: f = "listening"; case .working: f = "working"; case .speaking: f = "speaking" }
            if f != fasa { fasa = f; web?.evaluateJavaScript("jarvis.suara({fasa:'\(f)'})", completionHandler: nil) }
        }
    }
    func makeCoordinator() -> Otak { Otak() }
    func makeNSView(context: Context) -> WKWebView {
        let w = WKWebView(frame: NSRect(x: 0, y: 0, width: 220, height: 220))
        w.setValue(false, forKey: "drawsBackground")
        context.coordinator.mulai(w)
        let dir = WidgetAssets.directory.map { URL(fileURLWithPath: $0) } ?? Bundle.main.resourceURL ?? URL(fileURLWithPath: "/")
        let f = dir.appendingPathComponent("jarvis/index.html")
        // Alamat harus mutlak: di dalam aplikasi, resourceURL itu relatif, dan WebKit menutup aplikasi kalau alamatnya bukan file://
        let mutlak = URL(fileURLWithPath: f.path), u = URL(string: mutlak.absoluteString + "#bola") ?? mutlak
        if u.isFileURL { w.loadFileURL(u, allowingReadAccessTo: mutlak.deletingLastPathComponent()) }
        return w
    }
    func updateNSView(_ w: WKWebView, context: Context) {}
    static func dismantleNSView(_ w: WKWebView, coordinator: Otak) { coordinator.pantau = nil; coordinator.pantauLevel = nil }
}
