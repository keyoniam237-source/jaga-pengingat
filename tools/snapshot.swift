// Membuat gambar pratinjau widget desktop (dipakai CI). Bukan bagian aplikasi.
import AppKit
import SwiftUI
import Vision
import WebKit
import AVFoundation

@available(macOS 13.0, *)
@MainActor
func run() {
    WidgetAssets.directory = FileManager.default.currentDirectoryPath + "/Resources"
    let store = Store.shared
    var cfg = store.config
    let now = Date()
    let cal = Calendar.current
    let wd = cal.component(.weekday, from: now)
    let c = cal.dateComponents([.hour, .minute], from: now)
    let n = (c.hour ?? 12) * 60 + (c.minute ?? 0)
    func t(_ m: Int) -> String { let x = max(0, min(1439, m)); return String(format: "%02d:%02d", x / 60, x % 60) }
    var prof = SchoolProfile(name: "Budi kelas 5A")
    func L(_ a: Int, _ b: Int, _ s: String, _ g: String) -> Lesson { var l = Lesson(day: wd, start: t(n + a), end: t(n + b), subject: s); l.teacher = g; return l }
    prof.lessons = [L(-60, -20, "Matematika", "Bu Rina"), L(-12, 28, "Bahasa Indonesia", "Bu Sari"), L(32, 72, "Bahasa Inggris", "Ms. Laila")]
    cfg.schools = [prof]
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
    func day(_ k: Int) -> String { f.string(from: cal.date(byAdding: .day, value: k, to: now)!) }
    var h1 = Homework(profileId: prof.id.uuidString.lowercased(), subject: "Matematika", title: "Hal. 45 no 1–10", kind: "pr", due: day(1))
    h1.dueTime = "07:00"
    let h2 = Homework(profileId: prof.id.uuidString.lowercased(), subject: "IPA", title: "Ulangan bab 3", kind: "ujian", due: day(3))
    let h3 = Homework(profileId: prof.id.uuidString.lowercased(), subject: "Bahasa Inggris", title: "Latihan vocabulary", kind: "latihan", due: day(5))
    cfg.homework = [h1, h2, h3]
    cfg.prayer.city = "Surakarta"; cfg.prayer.latitude = -7.5755; cfg.prayer.longitude = 110.8243
    store.config = cfg
    let sched = Scheduler(store: store)

    func render<V: View>(_ v: V, _ size: NSSize, _ scale: CGFloat, _ name: String) {
        let w = size.width * scale, h = size.height * scale
        let card = ZStack {
            LinearGradient(colors: [Color(red: 0.86, green: 0.78, blue: 0.70), Color(red: 0.45, green: 0.47, blue: 0.50)], startPoint: .top, endPoint: .bottom)
            v.frame(width: size.width, height: size.height).scaleEffect(scale).frame(width: w, height: h)
                .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
        }
        .frame(width: w + 40, height: h + 40)
        let r = ImageRenderer(content: card)
        r.scale = 2
        guard let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { print("gagal", name); return }
        try? FileManager.default.createDirectory(atPath: "build/snapshots", withIntermediateDirectories: true)
        try? png.write(to: URL(fileURLWithPath: "build/snapshots/\(name).png"))
        print("ok", name)
    }
    func theme(_ t: String) { store.config.general.widgetTheme = t }
    theme("auto")
    render(PrayerWidgetView(store: store, scheduler: sched), DesktopWidgets.prayerSize, 1, "1-sholat-otomatis")
    render(TodayWidgetView(store: store, scheduler: sched), DesktopWidgets.todaySize, 1, "2-hari-ini-otomatis")
    theme("jaga")
    render(PrayerWidgetView(store: store, scheduler: sched), DesktopWidgets.prayerSize, 1.25, "3-sholat-biru-besar")
    theme("ungu")
    render(TodayWidgetView(store: store, scheduler: sched), DesktopWidgets.todaySize, 0.85, "4-hari-ini-ungu-kecil")
    theme("hijau")
    render(PrayerWidgetView(store: store, scheduler: sched), DesktopWidgets.prayerSize, 0.85, "5-sholat-hijau-kecil")
    theme("bata")
    render(TodayWidgetView(store: store, scheduler: sched), DesktopWidgets.todaySize, 1, "6-hari-ini-bata")
    // tanpa PR: kolom kanan berisi hadis sunnah sesuai jam
    store.config.homework = []
    theme("auto")
    render(TodayWidgetView(store: store, scheduler: sched), DesktopWidgets.todaySize, 1, "11-hari-ini-hadis")
    render(TodayWidgetView(store: store, scheduler: sched), DesktopWidgets.todaySize, 0.85, "12-hari-ini-hadis-kecil")
}

// Uji halaman Ibadah di WebKit asli: gambar, huruf, muat halaman, olah suara, simpan.
@available(macOS 13.0, *)
@MainActor
func ibadah() {
    WidgetAssets.directory = FileManager.default.currentDirectoryPath + "/Resources"
    try? FileManager.default.createDirectory(atPath: "build/snapshots", withIntermediateDirectories: true)
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.accessory)
    let store = Store.shared
    let c = IbadahCenter.shared
    c.start(store: store)
    let f = DateFormatter(); f.dateFormat = "HH:mm"
    print("== pengingat hari ini")
    for r in c.reminders(for: Date(), config: store.config) { print(f.string(from: r.date), r.title, "|", r.detail, "|", r.tujuan) }
    for (t, x) in [("Bangun pagi", "bangun"), ("Tidur siang", "siang"), ("Waktunya tidur", "tidur"), ("Gym dada", "olahraga"), ("Meeting tim", "-")] {
        print("cocok", t, SunnahPlan.match(t) ?? "-", (SunnahPlan.match(t) ?? "-") == x ? "ok" : "SALAH")
    }
    let w = c.view()
    let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1240, height: 820), styleMask: [.titled], backing: .buffered, defer: false)
    win.appearance = NSAppearance(named: .aqua)
    win.contentView = w
    win.orderFrontRegardless()
    func tunggu(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    func js(_ s: String, batas: Double = 90) -> String {
        var hasil: String?
        w.callAsyncJavaScript(s, arguments: [:], in: nil, in: .page) { r in
            switch r { case .success(let v): hasil = "\(v)"; case .failure(let e): hasil = "GALAT \(e)" }
        }
        let akhir = Date().addingTimeInterval(batas)
        while hasil == nil && Date() < akhir { tunggu(0.05) }
        return hasil ?? "GALAT waktu habis"
    }
    func foto(_ n: String) {
        tunggu(0.6)
        var beres = false
        let k = WKSnapshotConfiguration(); k.snapshotWidth = 1240
        w.takeSnapshot(with: k) { img, _ in
            if let t = img?.tiffRepresentation, let r = NSBitmapImageRep(data: t), let p = r.representation(using: .png, properties: [:]) {
                try? p.write(to: URL(fileURLWithPath: "build/snapshots/\(n).png")); print("ok", n)
            } else { print("gagal", n) }
            beres = true
        }
        let akhir = Date().addingTimeInterval(15)
        while !beres && Date() < akhir { tunggu(0.05) }
    }
    c.request("sunnah:bangun"); c.show("sunnah"); tunggu(3)
    print("muat:", js("await SIAP; return [S.length, D.V.length, sun.id, document.fonts.check('20px Madinah'), location.href].join(' ')"))
    foto("7-sunnah")
    c.show("quran"); foto("8-quran")
    _ = js("buka(149); return 1"); foto("9-mushaf")
    _ = js("pilihAyat(151); tandai(); return 1")
    tunggu(0.5)
    print("tersimpan:", UserDefaults.standard.string(forKey: "ibadah.quran") ?? "KOSONG", UserDefaults.standard.string(forKey: "ibadah.lanjut") ?? "KOSONG")
    print("604 halaman:", js("const t0=performance.now();let mn=99,bad=[],a=new Set();for(let p=1;p<=604;p+=2){lihat.p=p;gambarBaca();document.querySelectorAll('.teks').forEach(t=>{const e=t.firstElementChild,f=parseFloat(e.style.fontSize);mn=Math.min(mn,f);if(e.offsetHeight>t.clientHeight+1||e.scrollWidth>t.clientWidth+1)bad.push(p)});document.querySelectorAll('.a').forEach(x=>a.add(x.dataset.a))}return Math.round((performance.now()-t0)/302)+' ms per lembar, huruf terkecil '+mn+' meluap '+bad.length+' ayat '+a.size", batas: 200))
    print("hadis:", js("let o=[];tab='sunnah';for(const s of S)for(let i=0;i<s.k.length;i++){sun.id=s.id;sun.i=i;sun.bag=0;gambarSunnah();const e=[...document.querySelectorAll('.hadis>div')];if(e.some(x=>x.scrollHeight>x.clientHeight+2))o.push(s.id+i);else if(sun.jml>1)o.push(s.id+i+' x'+sun.jml)}return o.join(', ')"))
    _ = js("tab='sunnah';sun.id='bangun';sun.i=1;sun.bag=0;gambarSunnah();geserSunnah(1);return 1"); foto("9b-hadis-panjang")
    c.show("rekam"); tunggu(0.5)
    print("olah suara:", js("const c=new OfflineAudioContext(1,44100*4,44100),b=c.createBuffer(2,44100*4,44100);for(let h=0;h<2;h++){const d=b.getChannelData(h);for(let i=0;i<d.length;i++)d[i]=0.3*Math.sin(i*0.03)*(i%22050<11025?1:0)}const u=wav(b);await proses(async()=>u.buffer);return [rek.st,rek.msg,rek.simpan,rek.hasil&&rek.hasil.duration].join(' | ')"))
    let musik = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Music/Jagaku")
    if let n = (try? FileManager.default.contentsOfDirectory(atPath: musik.path))?.first(where: { $0.hasSuffix(".m4a") }) {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("jagaku-rekaman.m4a")
        try? FileManager.default.removeItem(at: tmp)
        try? FileManager.default.copyItem(at: musik.appendingPathComponent(n), to: tmp)
        print("baca m4a:", js("await proses(async()=>(await fetch('jagaku://app/rekaman.m4a?1')).arrayBuffer());return [rek.st,rek.msg,rek.hasil&&rek.hasil.duration].join(' | ')"))
    } else { print("m4a TIDAK ADA") }
    foto("10-rekam")
}

@available(macOS 13.0, *)
@MainActor
func menuSnap() {
    WidgetAssets.directory = FileManager.default.currentDirectoryPath + "/Resources"
    try? FileManager.default.createDirectory(atPath: "build/snapshots", withIntermediateDirectories: true)
    // layar semua menu (jendela utama)
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.accessory)
    let store = Store.shared
    var cfg = store.config
    cfg.prayer.city = "Surakarta"; cfg.prayer.latitude = -7.5755; cfg.prayer.longitude = 110.8243
    var t1 = TodoItem(title: "Kirim poster Natal Mas Senno"); t1.done = true
    cfg.todos = [TodoItem(title: "Cek laporan Jaga Kasir"), t1, TodoItem(title: "Olahraga 30 menit", daily: true), TodoItem(title: "Balas pesan klien cleaning")]
    var r1 = Reminder(); r1.hour = 9; r1.minute = 0; r1.title = "Meeting tim JAGA"
    var r2 = Reminder(); r2.hour = 19; r2.minute = 30; r2.title = "Gym: dada dan bahu"
    cfg.reminders = [r1, r2]
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
    let d2 = f.string(from: Calendar.current.date(byAdding: .day, value: 2, to: Date())!)
    let d6 = f.string(from: Calendar.current.date(byAdding: .day, value: 6, to: Date())!)
    cfg.homework = [Homework(profileId: "", subject: "Jaga Kosan", title: "Rilis fitur tagihan", kind: "tugas", due: d2),
                    Homework(profileId: "", subject: "Udang Keju", title: "Konten Tahun Baru", kind: "tugas", due: d6)]
    store.config = cfg
    // uji perintah suara
    for q in ["Halo Jagaku selamat sore, aku pengen ada jadwal dong di tanggal 26 jam 10 pagi untuk rapat klien Mas Senno, terus jadwal tersebut tolong dipindahin ke tugas karena ini penting",
              "buatkan jadwal besok jam setengah 8 malam untuk makan malam keluarga",
              "ingatkan aku hari senin jam 9 buat bayar listrik",
              "tambah tugas kirim invoice cleaning besok, penting",
              "pindahkan jadwal tadi ke tugas"] {
        print("CMD:", q); print("  ->", AppCommand.handle(q) ?? "nil")
    }
    for r in store.config.reminders where r.date != nil { print("  REM", r.title, r.date ?? "", r.timeText, r.days) }
    for d in store.config.todos { print("  TODO", d.title, d.due, d.important) }
    let sched = Scheduler(store: store)
    let acts = AppActions()
    acts.agendaToday = { sched.agenda(for: Date()) }
    acts.agendaFor = { sched.agenda(for: $0) }
    acts.nextPrayer = { sched.nextPrayer() }
    let v = MenuLauncher(name: "Aim", header: AnyView(DailyDashboard(store: store, actions: acts, name: "Aim", open: { _ in }))) { _ in }
        .frame(width: 1280, height: 1500).preferredColorScheme(.dark)
    let host = NSHostingView(rootView: v)
    host.frame = NSRect(x: 0, y: 0, width: 1280, height: 1500)
    host.appearance = NSAppearance(named: .darkAqua)
    let win = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
    win.contentView = host
    win.orderFront(nil); host.layoutSubtreeIfNeeded()
    RunLoop.current.run(until: Date().addingTimeInterval(1.0))
    if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
        host.cacheDisplay(in: host.bounds, to: rep)
        if let png = rep.representation(using: .png, properties: [:]) { try? png.write(to: URL(fileURLWithPath: "build/snapshots/0-menu.png")); print("ok menu") }
    }
    win.orderOut(nil)
    // layar penuh (MacBook 16")
    let big = MenuLauncher(name: "Aim", header: AnyView(DailyDashboard(store: store, actions: acts, name: "Aim", open: { _ in })),
                           wideHeader: AnyView(DailyDashboard(store: store, actions: acts, name: "Aim", open: { _ in }, wide: true))) { _ in }
        .frame(width: 1728, height: 1500).preferredColorScheme(.dark)
    let h2 = NSHostingView(rootView: big)
    h2.frame = NSRect(x: 0, y: 0, width: 1728, height: 1500); h2.appearance = NSAppearance(named: .darkAqua)
    let w2 = NSWindow(contentRect: h2.frame, styleMask: [.borderless], backing: .buffered, defer: false)
    w2.contentView = h2; w2.orderFront(nil); h2.layoutSubtreeIfNeeded()
    RunLoop.current.run(until: Date().addingTimeInterval(1.0))
    if let rep = h2.bitmapImageRepForCachingDisplay(in: h2.bounds) {
        h2.cacheDisplay(in: h2.bounds, to: rep)
        if let png = rep.representation(using: .png, properties: [:]) { try? png.write(to: URL(fileURLWithPath: "build/snapshots/0-menu-penuh.png")); print("ok menu penuh") }
    }
    w2.orderOut(nil)
    func foto<V: View>(_ v: V, _ w: CGFloat, _ h: CGFloat, _ name: String) {
        let hv = NSHostingView(rootView: v.frame(width: w, height: h).preferredColorScheme(.dark))
        hv.frame = NSRect(x: 0, y: 0, width: w, height: h); hv.appearance = NSAppearance(named: .darkAqua)
        let ww = NSWindow(contentRect: hv.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        ww.contentView = hv; ww.orderFront(nil); hv.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        if let rep = hv.bitmapImageRepForCachingDisplay(in: hv.bounds) {
            hv.cacheDisplay(in: hv.bounds, to: rep)
            if let png = rep.representation(using: .png, properties: [:]) { try? png.write(to: URL(fileURLWithPath: "build/snapshots/\(name).png")); print("ok", name) }
        }
        ww.orderOut(nil)
    }
    var rr = store.config.reminders
    rr.append(Reminder(hour: 5, minute: 0, emoji: "🕌", title: "Bangun, sholat Subuh", days: [1, 2, 3, 4, 5, 6, 7]))
    rr.append(Reminder(hour: 13, minute: 0, emoji: "🍽️", title: "Makan siang", message: "Istirahat dulu", days: [2, 3, 4, 5, 6]))
    store.config.reminders = rr
    foto(SchedulePage(store: store, actions: acts), 1100, 980, "0-jadwal")
    var dr = Reminder(hour: 10, minute: 0, emoji: "💼", title: "Rapat klien Mas Senno"); dr.date = "2026-12-26"
    foto(ReminderForm(draft: dr, baru: true, onSave: { _, _, _ in }, onDelete: {}, onTest: { _ in }, onCancel: {}), 480, 680, "0-jadwal-form")
}

/// Potret semua halaman Mac dalam tema Jarvis (data contoh)
@available(macOS 13.0, *)
@MainActor
func semuaHalaman() {
    WidgetAssets.directory = FileManager.default.currentDirectoryPath + "/Resources"
    try? FileManager.default.createDirectory(atPath: "build/snapshots", withIntermediateDirectories: true)
    _ = NSApplication.shared; NSApp.setActivationPolicy(.accessory)
    HurufJaga.daftar(); JagaTheme.applyAppearance()
    print("huruf:", NSFont(name: "JagakuSora-Light", size: 12)?.fontName ?? "TIDAK ADA")
    let store = Store.shared, sched = Scheduler(store: store), acts = AppActions(), router = Router(), sync = SyncService(store: store)
    acts.agendaToday = { sched.agenda(for: Date()) }; acts.agendaFor = { sched.agenda(for: $0) }; acts.nextPrayer = { sched.nextPrayer() }
    var rr: [Reminder] = []
    for (h, m, e, t, p) in [(4, 0, "🕌", "Bangun dan Subuh", ""), (6, 30, "🍽️", "Sarapan", "Telur dadar, bayam, nasi"), (7, 15, "💧", "Minum air", "300 ml"), (9, 0, "💼", "Rapat tim", ""), (12, 15, "🍽️", "Makan siang", "Ayam panggang, tumis sawi"), (16, 0, "🏋️", "Gym Push", ""), (18, 15, "🍽️", "Makan malam", "Sup tahu"), (21, 0, "🛏️", "Tidur", "")] {
        rr.append(Reminder(hour: h, minute: m, emoji: e, title: t, message: p, days: [1, 2, 3, 4, 5, 6, 7]))
    }
    store.config.reminders = rr
    var td = ["Kirim laporan mingguan", "Bayar listrik", "Pesan tiket kereta untuk akhir bulan", "Beli kabel HDMI"].map { TodoItem(title: $0, daily: false) }
    td[0].important = true; td[0].due = AlarmStyle.fKey.string(from: Date()) + " 15:00"; td[1].due = "2027-01-05"
    store.config.todos = td
    let ex = [("Chest press", 3, 10), ("Shoulder press", 3, 10), ("Lateral raise", 2, 12)].map { GymExercise(name: $0.0, sets: $0.1, reps: $0.2, weight: 20) }
    var g = GymPlan(); g.name = "Push"; g.days = [2, 5, 7]; g.hour = 16; g.exercises = ex; store.config.gymPlans = [g]
    let v = MainView(router: router, store: store, sync: sync, watcher: NotificationWatcher(), tasbih: TasbihModel(), focus: FocusTimer(), actions: acts)
    let uk = NSSize(width: 1440, height: 900)
    router.page = .todo
    let hv = NSHostingView(rootView: v.frame(width: uk.width, height: uk.height)); hv.frame = NSRect(origin: .zero, size: uk)
    let win = NSWindow(contentRect: hv.frame, styleMask: [.titled], backing: .buffered, defer: false)
    win.contentView = hv; win.orderFrontRegardless()
    func tunggu(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    func foto(_ n: String) {
        tunggu(2.2); hv.layoutSubtreeIfNeeded()
        guard let rep = hv.bitmapImageRepForCachingDisplay(in: hv.bounds) else { return }
        hv.cacheDisplay(in: hv.bounds, to: rep)
        // dikecilkan dan dijadikan JPEG supaya cepat dibaca
        if let d = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.72]) { try? d.write(to: URL(fileURLWithPath: "build/snapshots/h-\(n).jpg")); print("ok", n, rep.pixelsWide) }
    }
    foto("todo")
    for p in [Page.web, .quran, .home, .schedule, .gym, .school, .prayer, .tasbih, .focus, .notif, .voice, .account, .settings, .sunnah] { router.page = p; foto(p.rawValue) }
    router.semua = true; router.page = nil; foto("menu")
    // cuaca sungguhan dari BMKG
    var ps = PrayerSettings(); if let k = CityPreset.all.first(where: { $0.name == "Solo" }) { ps.city = "Solo"; ps.latitude = k.lat; ps.longitude = k.lon }
    store.config.prayer = ps; Cuaca.segarkan(ps); for _ in 0..<20 where Cuaca.tersimpan(ps) == nil { tunggu(1) }
    print("CUACA:", Cuaca.tersimpan(ps).map { "\($0.tempat) \($0.jam.count)" } ?? "gagal", Cuaca.layar(ps, Date()) as Any)
    var sudah: [String] = []; let grup = DispatchGroup()
    for k in CityPreset.all { if let kd = Cuaca.kodeKota[k.name] { grup.enter(); Cuaca.ambil((k.name, kd), (k.lat, k.lon), ["01.1001", "02.1001", "03.1001", "01.1002", "04.1001"]) { h in DispatchQueue.main.async { if h == nil { sudah.append(k.name) }; grup.leave() } } } }
    var beres = false; grup.notify(queue: .main) { beres = true }; for _ in 0..<40 where !beres { tunggu(1) }
    print("CUACA tanpa data:", sudah)
    router.page = nil; router.semua = false; tunggu(9)
    if let g = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(win.windowNumber), [.boundsIgnoreFraming, .bestResolution]), let d = NSBitmapImageRep(cgImage: g).representation(using: .jpeg, properties: [.compressionFactor: 0.85]) { try? d.write(to: URL(fileURLWithPath: "build/snapshots/h-utama.jpg")); print("ok utama", g.width) }
    router.page = .web; tunggu(4); foto("web"); router.page = .todo; foto("todo2")
    // kendali HP: tampilan dengan isi contoh, lalu mesin sungguhan diunduh dan dijalankan
    do {
        let hp = PusatHP.shared; hp.contoh = true
        print("HP pilih", PusatHP.pilih(PusatHP.baca("List of devices attached\n10.0.0.5:5555\tdevice\nR58\tunauthorized\nABC123\tdevice\n\n"))?.seri ?? "-", PusatHP.pilih(PusatHP.baca("List of devices attached\n")) == nil, PusatHP.pilih(PusatHP.baca("x1 unauthorized\n"))?.status ?? .kosong)
        router.page = .hp; hp.mesin = .belum; foto("hp0"); hp.mesin = .siap; hp.alat = nil; foto("hp1")
        hp.alat = .init(seri: "ABC", status: .siap, nama: "vivo V30", versi: "14", baterai: 82)
        let g = NSImage(size: NSSize(width: 540, height: 1200)); g.lockFocus(); NSGradient(colors: [NSColor(red: 0.10, green: 0.16, blue: 0.32, alpha: 1), NSColor(red: 0.55, green: 0.33, blue: 0.36, alpha: 1)])!.draw(in: NSRect(x: 0, y: 0, width: 540, height: 1200), angle: -80)
        ("13.46" as NSString).draw(at: NSPoint(x: 150, y: 860), withAttributes: [.font: NSFont.systemFont(ofSize: 92, weight: .thin), .foregroundColor: NSColor.white]); ("Selasa, 29 Desember" as NSString).draw(at: NSPoint(x: 140, y: 820), withAttributes: [.font: NSFont.systemFont(ofSize: 27), .foregroundColor: NSColor.white]); g.unlockFocus()
        hp.potret = g; hp.rekaman = ["Kamera HP 2026-12-29 13.20.11", "Kamera HP 2026-12-28 16.42.05"].map { PusatHP.folderRekaman.appendingPathComponent($0 + ".mp4") }; foto("hp2")
        hp.sesi = .kamera; hp.rekamSejak = Date().addingTimeInterval(-83); foto("hp3")
        for q in ["berhenti merekam", "buka hp", "kendalikan hp ku", "buka kunci hp", "kunci hp", "buka galeri hp", "lihat foto di hp", "buka kamera hp", "buka kamera depan hp", "rekam pakai hp", "mulai rekam video hp", "rekam layar hp", "tutup hp", "ganti kamera", "buka quran", "rekam bacaan"] { var c = store.config; print("HP suara", q, "→", AppCommand.satu(&c, q, q, Date())?.say ?? "-") }
        hp.sesi = nil; hp.rekamSejak = nil; hp.alat = nil; hp.potret = nil; hp.rekaman = []; hp.pesan = nil; hp.contoh = false; hp.mesin = .belum
        hp.pasangMesin(); for _ in 0..<90 where hp.mesin == .unduh { tunggu(1) }; print("HP mesin", hp.mesin); tunggu(8); print("HP alat", hp.alat?.seri ?? "tidak ada", hp.pesan ?? "-")
        hp.layar(); tunggu(6); print("HP tanpa alat →", hp.pesan ?? "-")
        // urutan buka, rekam, berhenti, dan tutup, dengan mesin tiruan yang berperilaku seperti aslinya
        let catat = hp.dir.appendingPathComponent("catat.txt").path; try? FileManager.default.removeItem(atPath: catat)
        func tiru(_ n: String, _ isi: String) { let u = hp.dir.appendingPathComponent(n); try? FileManager.default.removeItem(at: u); try? ("#!/bin/bash\n" + isi).write(to: u, atomically: true, encoding: .utf8); try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: u.path) }
        tiru("adb", #"""
        C='@@'
        [ -f "$C.mati" ] && case "$*" in *shell*|*exec-out*) exec sleep 60;; "connect "*) echo "adb $* (gagal)" >> "$C"; echo "failed to connect to $2"; exit 1;; esac
        case "$*" in
        *"echo jaga"*) echo jaga;;
        "disconnect "*) echo "adb $*" >> "$C"; rm -f "$C.ip";;
        devices) echo 'List of devices attached'; if [ -f "$C.cabut" ]; then [ -f "$C.ip" ] && printf "$(cat "$C.ip")\tdevice\n"; else printf 'TIRU1\tdevice\n'; fi;;
        *serialno*) echo SERI9;;
        *getprop*) printf 'vivo Tiruan\n|\n\n|\nV1\n|\n14\n';;
        *battery*) echo '  level: 77';;
        *"inet addr"*) printf '2: wlan0\n    inet 192.168.1.7/24 brd x\n9: tun0\n    inet 100.101.2.3/32 scope global tun0\n';;
        "connect "*) echo "adb $*" >> "$C"; echo "connected to $2"; echo "$2" > "$C.ip";;
        *) echo "adb $*" >> "$C";;
        esac

        """#.replacingOccurrences(of: "@@", with: catat))
        tiru("scrcpy", "echo \"mesin $*\" >> '\(catat)'\nfor a in \"$@\"; do case $a in --record=*) f=${a#--record=}; echo isi > \"$f\"; echo 'INFO: Recording started';; --camera-facing=front) echo 'ERROR: No matching camera found' >&2; exit 1;; esac; done\nsleep 1; echo 'INFO: Texture: 720x1280'\ntrap 'exit 0' TERM; while :; do sleep 0.2; done\n")
        func lapor(_ n: String) { print("HP alur", n, "|", hp.sesi?.rawValue ?? "-", "membuka", hp.membuka, "rekam", hp.merekam, "file", hp.rekaman.count, "|", hp.pesan ?? "-") }
        hp.kameraDepan = false; hp.tegak = true; hp.tajam = false; hp.tampil(true); tunggu(2); print("HP alat", hp.alat as Any)
        hp.bukaKunci(); tunggu(3.5); lapor("buka kunci"); hp.kamera(); tunggu(3.5); lapor("ganti ke kamera"); hp.rekam(); tunggu(1.5); print("HP hitung", hp.hitung); tunggu(5); lapor("merekam")
        foto("hp4"); hp.berhenti(); tunggu(4); lapor("berhenti, kamera terbuka lagi"); hp.rekam(.layar); tunggu(4); lapor("rekam layar"); hp.berhenti(); tunggu(2); lapor("berhenti rekam layar")
        hp.kamera(depan: true); tunggu(3); lapor("kamera depan tidak ada"); hp.rekam(); tunggu(6); lapor("rekam gagal"); hp.kameraDepan = false; hp.galeri(); tunggu(3); hp.tutupJendela(); tunggu(2); lapor("ditutup")
        // dari luar rumah: siapkan, cabut kabel, lalu tersambung sendiri lewat alamat Tailscale
        print("HP alamat", PusatHP.alamatTailscale("100.101.2.3:5555"), PusatHP.alamatTailscale("192.168.1.7:5555"), PusatHP.alamatTailscale("100.20.1.1"), "mac", PusatHP.tailscaleDiMac())
        hp.siapkanLuar(); tunggu(1); lapor("luar tanpa Tailscale Mac"); hp.paksaLuar = true; hp.tailscaleMac = true; hp.siapkanLuar(); tunggu(6); lapor("luar disiapkan"); print("HP luar", hp.alamatLuar ?? "-"); foto("hp5")
        try? "x".write(toFile: catat + ".cabut", atomically: true, encoding: .utf8); try? FileManager.default.removeItem(atPath: catat + ".ip"); tunggu(20); print("HP setelah kabel dicabut", hp.alat as Any, hp.alat?.luar ?? false)
        foto("hp6"); hp.layar(); tunggu(3); hp.tutupJendela(); tunggu(2); hp.rekam(); tunggu(8); lapor("rekam dari luar"); hp.berhenti(); tunggu(3); hp.tutupJendela(); tunggu(2)
        // jaringan hilang tanpa kabar saat layar terbuka, lalu kembali
        hp.layar(); tunggu(4); lapor("layar sebelum putus"); try? "x".write(toFile: catat + ".mati", atomically: true, encoding: .utf8)
        let m1 = Date(); while !hp.mencari, Date().timeIntervalSince(m1) < 70 { tunggu(1) }; print("HP putus ketahuan", Int(Date().timeIntervalSince(m1)), "detik"); lapor("putus"); foto("hp8")
        try? FileManager.default.removeItem(atPath: catat + ".mati"); let m2 = Date(); while hp.sesi == nil, Date().timeIntervalSince(m2) < 60 { tunggu(1) }; print("HP pulih", Int(Date().timeIntervalSince(m2)), "detik"); tunggu(3); lapor("pulih"); hp.tutupJendela(); tunggu(3)
        // mati saat tidak ada jendela terbuka, lalu tombol ditekan
        try? "x".write(toFile: catat + ".mati", atomically: true, encoding: .utf8); tunggu(25); lapor("mati, tanpa jendela"); print("HP alat saat mati", hp.alat?.seri ?? "tidak ada"); try? FileManager.default.removeItem(atPath: catat + ".mati")
        let m3 = Date(); hp.kamera(); while hp.sesi == nil, Date().timeIntervalSince(m3) < 60 { tunggu(0.5) }; print("HP kamera terbuka setelah", Int(Date().timeIntervalSince(m3)), "detik"); hp.tutupJendela(); tunggu(3)
        try? FileManager.default.removeItem(atPath: catat + ".ip"); try? FileManager.default.removeItem(at: hp.dir.appendingPathComponent("adb")); tiru("adb", "case \"$*\" in devices) echo 'List of devices attached';; esac\n"); tunggu(8); foto("hp7")
        for k in ["hp.wifi", "hp.luar", "hp.seri"] { UserDefaults.standard.removeObject(forKey: k) }; hp.alamatLuar = nil
        print("HP catatan:\n" + ((try? String(contentsOfFile: catat, encoding: .utf8)) ?? "-").split(separator: "\n").map { "HP   " + $0.prefix(330) }.joined(separator: "\n"))
        router.page = .todo; tunggu(1); hp.tampil(false)
    }
    // ruang baca: buku PDF contoh di folder sementara
    do {
        let f = FileManager.default.temporaryDirectory.appendingPathComponent("rak-uji"); try? FileManager.default.removeItem(at: f)
        let rak = RakBuku(folder: f), contoh = URL(fileURLWithPath: "tools/contoh-buku.pdf")
        print("BUKU kosong", rak.buku.count, "tambah:", rak.tambah(contoh) ?? "ok", "| ulang:", rak.tambah(contoh) ?? "ok", "| salah:", rak.tambah(URL(fileURLWithPath: "build.sh")) ?? "ok")
        rak.ubahJudul(rak.buku[0].id, "Lentera di Pulau Sunyi")
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1440, height: 900), styleMask: [.borderless], backing: .buffered, defer: false); w.isReleasedWhenClosed = false
        w.contentView = NSHostingView(rootView: RuangBacaPage(rak: rak)); w.orderFrontRegardless(); w.level = .floating
        func potret(_ n: String) { if let g = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(w.windowNumber), [.boundsIgnoreFraming, .bestResolution]), let d = NSBitmapImageRep(cgImage: g).representation(using: .jpeg, properties: [.compressionFactor: 0.85]) { try? d.write(to: URL(fileURLWithPath: "build/snapshots/h-\(n).jpg")); print("ok", n) } }
        tunggu(4); potret("buku0"); let id = rak.buku[0].id
        RuangBacaPage.aktif?.buka(id); tunggu(3); potret("buku1")
        RuangBacaPage.aktif?.jalankan(.balik(1)); tunggu(3); potret("buku2")
        for q in ["halaman berikutnya", "halaman 12", "halaman sebelumnya"] { print("BUKU", q, "→", AppCommand.jalankan(q)?.say ?? "-"); tunggu(2.5); print("BUKU ke", rak.buku[0].ke) }
        print("BUKU lanjut →", AppCommand.jalankan("tutup buku")?.say ?? "-"); tunggu(2); print("BUKU terbuka", RuangBacaPage.membaca, "halaman berikutnya →", AppCommand.jalankan("halaman berikutnya")?.say ?? "-")
        let simpanan = ["ibadah.quran", "ibadah.lanjut", "ibadah.beres"].map { ($0, UserDefaults.standard.object(forKey: $0)) }
        UserDefaults.standard.set("{\"pos\":18,\"dayFrom\":1,\"day\":\"2026-1-1\",\"log\":[]}", forKey: "ibadah.quran")
        for (q, n) in [("lanjut baca quran", "mushaf1"), ("halaman berikutnya", ""), ("tandai sampai sini", ""), ("surat yasin", "mushaf2"), ("juz 30", ""), ("buka surah al mulk", ""), ("surat arrahman", ""), ("halaman 1", "mushaf3"), ("tutup mushaf", "")] {
            print("QURAN", q, "→", AppCommand.jalankan(q)?.say ?? "-"); tunggu(3); if !n.isEmpty { potret(n) }
            print("QURAN catatan", Mushaf.posisi, UserDefaults.standard.string(forKey: "ibadah.lanjut") ?? "-", RuangBacaPage.membaca)
        }
        for (k, v) in simpanan { UserDefaults.standard.set(v, forKey: k) }
        let lain = RakBuku(folder: f); print("BUKU dibaca ulang", lain.buku.map { "\($0.judul) \($0.ke)/\($0.halaman)" }, lain.cari("lentera pulau")?.judul ?? "-"); potret("buku3"); w.orderOut(nil); w.contentView = nil
    }
    // gelas air, misi, dan notifikasi kristal
    do {
        func R(_ h: Int, _ m: Int, _ t: String, _ p: String = "") -> Reminder { Reminder(hour: h, minute: m, emoji: t.hasPrefix("Minum") ? "💧" : "🍽️", title: t, message: p) }
        store.config.reminders = [R(6, 30, "Sarapan"), R(7, 15, "Minum air", "500 ml, persiapan gym"), R(11, 0, "Minum air", "300 ml"), R(12, 15, "Makan siang"), R(13, 30, "Minum air", "400 ml"), R(15, 30, "Minum air", "300 ml"), R(19, 30, "Minum air", "300 ml"), R(21, 0, "Tidur")]
        let c = store.config, now = Date(); Misi.isiPenuh(c.reminders[1], now); Misi.tandai(c.reminders[0].id.uuidString.lowercased(), true, now); Misi.minum(c, 150, now)
        print("MISI:", Misi.gelas(c, now).map { "\($0.isi)/\($0.target)" }, Misi.hitung(Misi.daftar(c, now)))
        router.page = .schedule; foto("misi")
        router.page = nil; router.semua = false; tunggu(4)
        func layar(_ n: String) { if let g = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(win.windowNumber), [.boundsIgnoreFraming, .bestResolution]), let d = NSBitmapImageRep(cgImage: g).representation(using: .jpeg, properties: [.compressionFactor: 0.85]) { try? d.write(to: URL(fileURLWithPath: "build/snapshots/h-\(n).jpg")); print("ok", n) } }
        layar("bola")
        for (q, n) in [("jadwal minum", "gelas"), ("misi hari ini", "papan"), ("sudah makan siang", "selesai")] { if let h = AppCommand.jalankan(q) { VoiceAssistant.shared.sampaikan(h) }; tunggu(4.5); layar(n) }
        let kr = KristalBanner(); var hasil: [String] = []
        kr.tampil(Banner(kind: .alarm, title: "Minum air", detail: "300 ml", duration: 10), onClose: { hasil.append("oke") }, onOpen: nil, onSudah: { hasil.append("sudah") }, gagal: { hasil.append("GAGAL") }); tunggu(4)
        print("KRISTAL", kr.keadaan, hasil)
        if let w = NSApp.windows.first(where: { $0.frame.size == KristalBanner.ukuran }), let g = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(w.windowNumber), [.boundsIgnoreFraming, .bestResolution]) {
            let r = NSBitmapImageRep(cgImage: g); if let d = r.representation(using: .png, properties: [:]) { try? d.write(to: URL(fileURLWithPath: "build/snapshots/h-kristal.png")); print("ok kristal", g.width) } }
        kr.tutup(); tunggu(1.5); print("KRISTAL ditutup", kr.keadaan)
        // hologram di luar aplikasi: di atas jendela putih
        do {
            let latar = NSWindow(contentRect: NSScreen.main!.frame, styleMask: [.borderless], backing: .buffered, defer: false); latar.isReleasedWhenClosed = false
            let t = NSTextView(frame: latar.contentView!.bounds); t.appearance = NSAppearance(named: .aqua); t.string = String(repeating: "Laporan penjualan minggu ini. Total pesanan naik dibanding minggu lalu, terutama di hari Sabtu. ", count: 60); t.font = .systemFont(ofSize: 18); latar.contentView = t; latar.level = .floating; latar.orderFrontRegardless()
            HologramLuar.shared.actions = AppActions(); HologramLuar.shared.siapkan(); tunggu(3)
            for (q, n) in [("jadwal hari ini", "luar"), ("sholat maghrib jam berapa", "luar2")] {
                if let h = AppCommand.jalankan(q) { VoiceAssistant.shared.sampaikan(h) }; HologramLuar.shared.tampil(); tunggu(3.5)
                print("LUAR", HologramLuar.shared.keadaan)
                if let g = CGWindowListCreateImage(NSScreen.main!.frame, .optionOnScreenOnly, kCGNullWindowID, [.bestResolution]), let d = NSBitmapImageRep(cgImage: g).representation(using: .jpeg, properties: [.compressionFactor: 0.85]) { try? d.write(to: URL(fileURLWithPath: "build/snapshots/h-\(n).jpg")); print("ok", n) }
            }
            for _ in 0..<3 { tunggu(8); HologramLuar.shared.periksa { print("LUAR isi", $0, HologramLuar.shared.keadaan) }; tunggu(1) }; print("LUAR akhir", HologramLuar.shared.keadaan); latar.orderOut(nil)
        }
    }
    // peragaan gerakan: lembar di halaman Gym dan kartu di layar bola
    do { let sv = NSHostingView(rootView: PeragaanSheet(judul: "Push", isi: ex, tutup: {}).gayaJaga().preferredColorScheme(.dark)); sv.frame = NSRect(origin: .zero, size: sv.fittingSize)
        let w2 = NSWindow(contentRect: sv.frame, styleMask: [.titled], backing: .buffered, defer: false); w2.contentView = sv; w2.orderFrontRegardless(); tunggu(2)
        if let c = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(w2.windowNumber), [.boundsIgnoreFraming, .bestResolution]), let d = NSBitmapImageRep(cgImage: c).representation(using: .jpeg, properties: [.compressionFactor: 0.85]) { try? d.write(to: URL(fileURLWithPath: "build/snapshots/h-peraga.jpg")); print("ok peraga", c.width) }
        w2.orderOut(nil) }
    router.page = nil; tunggu(3); if let h = AppCommand.jalankan("contoh gerakan push") { VoiceAssistant.shared.sampaikan(h, ulang: false) }; tunggu(5)
    if let c = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(win.windowNumber), [.boundsIgnoreFraming, .bestResolution]), let d = NSBitmapImageRep(cgImage: c).representation(using: .jpeg, properties: [.compressionFactor: 0.85]) { try? d.write(to: URL(fileURLWithPath: "build/snapshots/h-gerak.jpg")); print("ok gerak", c.width) }
    tunggu(1)
    router.page = nil; router.semua = false; tunggu(4)
    // laporan pagi: urutan kartunya
    let pagi = Calendar.current.date(bySettingHour: 6, minute: 30, second: 0, of: Date())!
    let lap = AppCommand.laporan(store.config, pagi); print("LAPORAN:", lap.say, lap.susul.map { "\($0.judul) \($0.baris.count)" })
    print("WAKTU:", PenjagaLaporan.waktunya(pagi, menit: 390, terakhir: nil), PenjagaLaporan.waktunya(pagi, menit: 390, terakhir: AppCommand.keyFmt.string(from: pagi)), PenjagaLaporan.waktunya(pagi.addingTimeInterval(-60), menit: 390, terakhir: nil), PenjagaLaporan.waktunya(pagi.addingTimeInterval(4 * 3600), menit: 390, terakhir: nil), PenjagaLaporan.waktunya(pagi.addingTimeInterval(6 * 3600), menit: 390, terakhir: nil))
    func cari(_ v: NSView) -> WKWebView? { (v as? WKWebView) ?? v.subviews.lazy.compactMap(cari).first }
    guard let w = cari(hv) else { print("LAPORAN: web tidak ada"); return }
    func js(_ s: String) -> String { var h: String?; w.evaluateJavaScript(s) { v, e in h = v.map { "\($0)" } ?? "nil \(e.map { "\($0)" } ?? "")" }; let a = Date().addingTimeInterval(8); while h == nil && Date() < a { tunggu(0.03) }; return h ?? "habis" }
    VoiceAssistant.shared.sampaikan(lap); tunggu(2.5); print("LAPORAN suara:", VoiceAssistant.shared.phase, VoiceAssistant.suaraInggris()?.name ?? "-", VoiceAssistant.suaraInggris()?.language ?? "-", lap.ucap ?? "-")
    var urut: [String] = []; let batas = Date().addingTimeInterval(170), t0 = Date(); var bicara = true
    while Date() < batas { let j = js("kartu?kartu.judul+' ['+(kartu.pakai||[]).join('+')+'] sisa '+antre.length:'-'"); if urut.last != j { urut.append(j); print("LAPORAN tampil:", Int(Date().timeIntervalSince(t0)), j) }; let b = VoiceAssistant.shared.phase == .speaking; if b != bicara { bicara = b; print("LAPORAN bicara:", b, Int(Date().timeIntervalSince(t0))) }; if urut.count > 2, urut.suffix(1) == ["-"], Date().timeIntervalSince(t0) > 150 { break }; tunggu(1) }
    _ = js("document.body.click();1"); tunggu(1); print("LAPORAN ditutup:", js("(kartu?kartu.judul:'-')+' '+antre.length+' '+urut.length"))
}

/// Peta cuaca dengan data sungguhan: BMKG, radar, satelit, dan peta kota yang diunduh saat itu juga
@available(macOS 13.0, *)
@MainActor
func ujiPesawat() {
    WidgetAssets.directory = FileManager.default.currentDirectoryPath + "/Resources"
    try? FileManager.default.createDirectory(atPath: "build/snapshots", withIntermediateDirectories: true)
    _ = NSApplication.shared; NSApp.setActivationPolicy(.regular); NSApp.activate(ignoringOtherApps: true); HurufJaga.daftar(); JagaTheme.applyAppearance()
    let store = Store.shared, sched = Scheduler(store: store), acts = AppActions()
    acts.agendaFor = { sched.agenda(for: $0) }; acts.agendaToday = { sched.agenda(for: Date()) }; acts.nextPrayer = { sched.nextPrayer() }
    var ps = PrayerSettings(); if let k = CityPreset.all.first(where: { $0.name == "Solo" }) { ps.city = "Solo"; ps.latitude = k.lat; ps.longitude = k.lon }; ps.sound = "/tmp/adzan.mp3"; ps.userName = "Aim"; store.config.prayer = ps
    func tunggu(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1440, height: 860), styleMask: [.titled], backing: .buffered, defer: false)
    func foto(_ n: String) { if let c = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(win.windowNumber), [.boundsIgnoreFraming, .bestResolution]), let d = NSBitmapImageRep(cgImage: c).representation(using: .jpeg, properties: [.compressionFactor: 0.85]) { try? d.write(to: URL(fileURLWithPath: "build/snapshots/h-\(n).jpg")); print("ok", n) } }
    func pasang<V: View>(_ v: V) { win.contentView = NSHostingView(rootView: v.frame(width: 1440, height: 860)); win.makeKeyAndOrderFront(nil); win.orderFrontRegardless() }
    let router = Router(); router.page = .prayer
    pasang(MainView(router: router, store: store, sync: SyncService(store: store), watcher: NotificationWatcher(), tasbih: TasbihModel(), focus: FocusTimer(), actions: acts)); tunggu(3.5); foto("sholat")
    pasang(ScrollView { PengaturanSholat(store: store, actions: acts).padding(28) }.background(LatarJarvis()).gayaJaga()); tunggu(2.5); foto("sholat-atur")
    if ProcessInfo.processInfo.environment["HANYA"] == "sholat" {
        for i in 1...8 { let u = URL(fileURLWithPath: WidgetAssets.directory!).appendingPathComponent("bunyi/burung/\(i).m4a"); print("PSW burung", i, NSSound(contentsOf: u, byReference: false)?.duration ?? -1) }
        for q in ["matikan suara burung", "nyalakan kicau burung", "matikan suara pengingat", "nyalakan suara pengingat"] { print("PSW kalimat", q, "→", AppCommand.jalankan(q)?.say ?? "nil") }
        pasang(JarvisHome(store: store, actions: acts, buka: { _ in }, menu: { })); tunggu(7)
        do { let c = DateComponents(year: 2027, month: 1, day: 2, hour: 5, minute: 40), t = Calendar.current.date(from: c)!.timeIntervalSince1970 * 1000
            if let w = (win.contentView!.subviews.lazy.compactMap { v -> WKWebView? in func c(_ v: NSView) -> WKWebView? { (v as? WKWebView) ?? v.subviews.lazy.compactMap(c).first }; return c(v) }.first) { w.evaluateJavaScript("Langit.paksa(\(t));1") { _, _ in }; tunggu(20); foto("pagi"); w.evaluateJavaScript("Langit.nama()+' '+Langit.burung") { v, e in print("PSW langit", v ?? "", e ?? "") }; tunggu(1) } }
        func cr(_ v: NSView) -> WKWebView? { (v as? WKWebView) ?? v.subviews.lazy.compactMap(cr).first }
        guard let w = cr(win.contentView!) else { print("PSW web tidak ada"); return }
        func js(_ s: String) -> String { var h: String?; w.evaluateJavaScript(s) { v, e in h = v.map { "\($0)" } ?? "nil \(e.map { "\($0)" } ?? "")" }; let a = Date().addingTimeInterval(12); while h == nil && Date() < a { tunggu(0.03) }; return h ?? "habis" }
        print("PSW terlihat:", win.occlusionState.contains(.visible), js("webkit.messageHandlers.jarvis.postMessage('peta:buka');Pesawat.semua")); tunggu(15)
        print("PSW sampai di layar:", js("Pesawat.semua"), "catatan", Pesawat.catatan)
        print("PSW minta rute:", js("window.RR=[];{const r=jarvis.pesawatRute;jarvis.pesawatRute=x=>{RR.push(x.c+' '+(x.dari?x.dari.kode+'-'+x.ke.kode:'tanpa rute'));r(x)}};webkit.messageHandlers.jarvis.postMessage('pesawat:8a0375:CTV716');1")); tunggu(6); print("PSW rute sampai:", js("RR.join()"))
        print("PSW tutup:", js("webkit.messageHandlers.jarvis.postMessage('peta:tutup');1"), AppCommand.petaTampil)
        return
    }
    Cuaca.segarkan(ps); for _ in 0..<25 where Cuaca.tersimpan(ps) == nil { tunggu(1) }
    pasang(JarvisHome(store: store, actions: acts, buka: { _ in }, menu: { }))
    func cari(_ v: NSView) -> WKWebView? { (v as? WKWebView) ?? v.subviews.lazy.compactMap(cari).first }
    tunggu(6); guard let w = cari(win.contentView!) else { print("PSW web tidak ada"); return }
    func js(_ s: String) -> String { var h: String?; w.evaluateJavaScript(s) { v, e in h = v.map { "\($0)" } ?? "nil \(e.map { "\($0)" } ?? "")" }; let a = Date().addingTimeInterval(12); while h == nil && Date() < a { tunggu(0.03) }; return h ?? "habis" }
    _ = js("window.EE=[];addEventListener('error',e=>EE.push(e.message));{const l=console.log;console.log=(...a)=>{EE.push(a.join(' '));l(...a)}};1")
    func suara(_ q: String) { guard let h = AppCommand.jalankan(q) else { print("PSW suara TIDAK DIKENALI:", q); return }
        print("PSW suara:", q, "→", h.say, "|", h.kartu?.jenis ?? "-"); VoiceAssistant.shared.kartu = h.kartu; VoiceAssistant.shared.entries.append(.init(fromUser: false, text: h.say)); VoiceAssistant.shared.objectWillChange.send(); tunggu(0.6) }
    suara("tampilkan pesawat yang lewat"); tunggu(16); print("PSW", js("[Peta.status,'layar '+Pesawat.jumlah,'semua '+Pesawat.semua].join(' | ')"), "catatan", Pesawat.catatan); foto("psw1")
    _ = js("{let n=0;const f=()=>{n++;requestAnimationFrame(f)};f();window.NN=()=>n};1"); tunggu(4); print("PSW fps:", js("NN()/4"))
    // klik sungguhan di beberapa pesawat
    let klik = "(i=>{const a=Pesawat.letakDi().filter(q=>q[0]>innerWidth*.34&&q[0]<innerWidth*.66&&q[1]>innerHeight*.15&&q[1]<innerHeight*.78);if(!a[i])return 'tidak ada';const [x,y]=a[i],t=document.elementFromPoint(x,y);for(const k of ['pointermove','pointerdown','pointerup'])t.dispatchEvent(new PointerEvent(k,{bubbles:true,clientX:x,clientY:y,pointerId:1}));return Pesawat.pilih})"
    for i in 0..<4 { print("PSW klik", i, js("try{HTMLElement.prototype.setPointerCapture=()=>{}}catch(e){};" + klik + "(\(i))")); tunggu(3.5); print("PSW panel:", js("(document.querySelector('.pw.on')||{innerText:'tidak tampil'}).innerText.replace(/\\n+/g,' / ')")); if i < 2 { foto("psw2\(i)") } }
    print("PSW rute penuh:", js("{const b=document.querySelector('.pw.on button');b&&b.click();String(!!b)}")); tunggu(5); foto("psw3")
    _ = js("Pesawat.lepas();1"); suara("zoom out"); tunggu(8); print("PSW", js("['layar '+Pesawat.jumlah,'semua '+Pesawat.semua].join(' | ')"), js("document.querySelector('#Pt .ka').innerText.replace(/\\n+/g,' / ')")); foto("psw4"); print("PSW fps jauh:", js("window.N0=NN();1")); tunggu(4); print("PSW fps jauh:", js("(NN()-N0)/4"))
    let a0 = js("JSON.stringify(Pesawat.letakDi().slice(0,3))"); tunggu(5); print("PSW bergerak:", a0, "→", js("JSON.stringify(Pesawat.letakDi().slice(0,3))"))
    suara("perbesar"); tunggu(3); suara("perbesar"); tunggu(6); foto("psw5"); suara("sembunyikan pesawat"); tunggu(1); print("PSW disembunyikan:", js("!Pesawat.nyala+' '+Peta.buka")); suara("tampilkan pesawat"); suara("tutup peta"); tunggu(1); print("PSW tertutup:", js("Peta.buka"))
    for q in ["tampilkan pesawat", "ada pesawat lewat nggak", "lihat pesawat di peta", "pesawat yang di atas sekarang", "mana pesawatnya", "harga tiket pesawat ke Pekanbaru", "ingatkan pesan tiket pesawat besok", "nyalakan mode pesawat", "jadwal pesawat Iky", "cuaca sekarang", "tampilkan cuaca lewat peta"] { let h = AppCommand.jalankan(q); print("PSW kalimat", q, "→", h?.say ?? "nil", "|", h?.kartu?.jenis ?? "-") }
    print("PSW kesalahan:", js("JSON.stringify(EE)"), Pesawat.catatan)
}

@MainActor
/// Tangan buatan: jari yang terbuka lurus, yang lain menekuk. Sudut dalam derajat, 90 = ke atas
func tanganContoh(_ buka: [Bool], _ c: CGPoint = CGPoint(x: 0.66, y: 0.4), oke: Bool = false, jempol: CGFloat = 145, u: CGFloat = 0.16, goyang: CGFloat = 0) -> Tangan {
    func g(_ p: CGPoint, _ a: CGFloat, _ r: CGFloat) -> CGPoint { CGPoint(x: p.x + cos(a * .pi / 180) * r + .random(in: -goyang...goyang), y: p.y + sin(a * .pi / 180) * r + .random(in: -goyang...goyang)) }
    var t = [c]; let sudut: [CGFloat] = [jempol, 104, 90, 77, 63], pj: [CGFloat] = [0, 0.95, 1, 0.94, 0.85], ruas: [CGFloat] = [0.3, 0.42, 0.46, 0.42, 0.34]
    let m = g(c, 128, u * 0.38), a = buka[0] ? jempol : 75
    t += [m, g(m, buka[0] ? a : 100, u * 0.36), g(g(m, buka[0] ? a : 100, u * 0.36), buka[0] ? a : 45, u * 0.3), g(g(g(m, buka[0] ? a : 100, u * 0.36), buka[0] ? a : 45, u * 0.3), buka[0] ? a : 10, u * 0.26)]
    for j in 1...4 { let p = g(c, sudut[j], u * pj[j]), q = g(p, sudut[j], u * ruas[j]), on = buka[j]
        let r = on ? g(q, sudut[j], u * 0.27) : g(q, sudut[j] + 160, u * 0.24); t += [p, q, r, on ? g(r, sudut[j], u * 0.22) : g(r, sudut[j] + 185, u * 0.3)] }
    if oke { t[4] = CGPoint(x: (t[5].x + t[2].x) / 2 - u * 0.12, y: t[5].y + u * 0.1); t[3] = CGPoint(x: t[4].x - u * 0.1, y: t[4].y - u * 0.25); t[8] = CGPoint(x: t[4].x + u * 0.05, y: t[4].y + u * 0.04); t[7] = CGPoint(x: t[5].x - u * 0.1, y: t[5].y + u * 0.35) }
    return Tangan(t: t)
}
func putarTangan(_ h: Tangan, _ d: CGFloat) -> Tangan { let c = h.t[0], a = d * .pi / 180; return Tangan(t: h.t.map { CGPoint(x: c.x + ($0.x - c.x) * cos(a) - ($0.y - c.y) * sin(a), y: c.y + ($0.x - c.x) * sin(a) + ($0.y - c.y) * cos(a)) }) }
@available(macOS 13.0, *)
@MainActor func ujiTangan() {
    WidgetAssets.directory = FileManager.default.currentDirectoryPath + "/Resources"; _ = NSApplication.shared; NSApp.setActivationPolicy(.accessory); HurufJaga.daftar(); JagaTheme.applyAppearance()
    try? FileManager.default.createDirectory(atPath: "build/snapshots", withIntermediateDirectories: true)
    let f = false, y = true
    let bentuk: [(Isyarat, () -> [Tangan])] = [(.satu, { [tanganContoh([f, y, f, f, f], goyang: 0.003)] }), (.dua, { [tanganContoh([f, y, y, f, f], goyang: 0.003)] }), (.tiga, { [tanganContoh([f, y, y, y, f], goyang: 0.003)] }), (.tiga, { [tanganContoh([y, y, y, f, f], goyang: 0.003)] }), (.empat, { [tanganContoh([f, y, y, y, y], goyang: 0.003)] }),
        (.lima, { [tanganContoh([y, y, y, y, y], goyang: 0.003)] }), (.sepuluh, { [tanganContoh([y, y, y, y, y], CGPoint(x: 0.35, y: 0.4), goyang: 0.003), tanganContoh([y, y, y, y, y], CGPoint(x: 0.95, y: 0.4), goyang: 0.003)] }), (.oke, { [tanganContoh([y, f, y, y, y], oke: true, goyang: 0.002)] }),
        (.jempol, { [putarTangan(tanganContoh([y, f, f, f, f], jempol: 165, goyang: 0.002), -80)] }), (.jempolBawah, { [putarTangan(tanganContoh([y, f, f, f, f], jempol: 165, goyang: 0.002), 100)] }), (.metal, { [tanganContoh([f, y, f, f, y], goyang: 0.003)] }), (.telepon, { [tanganContoh([y, f, f, f, y], goyang: 0.003)] }), (.kepal, { [tanganContoh([f, f, f, f, f], goyang: 0.003)] })]
    var gagal = 0
    for (i, buat) in bentuk {
        var n = PenilaiTangan(), o: [(Double, PenilaiTangan.Hasil)] = []; for k in 0..<45 { let t = Double(k) / 30; if let h = n.masuk(buat(), 10 + t) { o.append((t, h)) } }
        let p = o.first { if case .perintah = $0.1 { return true }; return $0.1 == .genggam }
        let benar = i == .lima ? o.isEmpty : i == .kepal ? p?.1 == .genggam : p?.1 == .perintah(i) && (i == .jempol || i == .jempolBawah || o.count == 1)
        if !benar { gagal += 1 }; print("TANGAN", i.nama, benar ? "benar" : "SALAH", p.map { String(format: "%.2f detik", $0.0) } ?? "-", o.count, buat()[0].terbuka)
    }
    for (fps, u) in [(30.0, 0.06), (12.0, 0.16), (7.0, 0.1)] as [(Double, CGFloat)] {   // berdiri jauh, dan Mac yang lambat
        for (nama, b, h) in [("3 jari", [f, y, y, y, f], PenilaiTangan.Hasil.perintah(.tiga)), ("ayun", [y, y, y, y, y], .geser(1)), ("genggam", [f, f, f, f, f], .genggam)] {
            var n = PenilaiTangan(), o: [PenilaiTangan.Hasil] = [], w = 0.0; for k in 0..<Int(fps) { let t = Double(k) / fps; let px: CGFloat = nama == "ayun" ? 1.0 - min(1, max(0, CGFloat(t) - 0.3) / 0.3) * u * 3.5 : 0.7
                if let r = n.masuk([tanganContoh(b, CGPoint(x: px, y: 0.4), u: u)], 10 + t) { if o.isEmpty { w = t }; o.append(r) } }
            let ok = o.first == h && (nama == "genggam" || o.count == 1); if !ok { gagal += 1 }; print("TANGAN", Int(fps), "gambar/detik, ukuran", u, nama, ok ? "benar" : "SALAH", String(format: "%.2f", w), o.prefix(2))
        }
    }
    func jalan(_ nama: String, _ n: Int, _ posisi: (Double) -> [Tangan]) -> [PenilaiTangan.Hasil] { var p = PenilaiTangan(), o: [PenilaiTangan.Hasil] = []; for k in 0..<n { if let h = p.masuk(posisi(Double(k) / 30), 20 + Double(k) / 30) { if case .seret = h, case .seret? = o.last { o.removeLast() }; o.append(h) } }; print("TANGAN gerak", nama, o); return o }
    let L = [y, y, y, y, y]
    func x(_ v: CGFloat, _ b: [Bool]) -> [Tangan] { [tanganContoh(b, CGPoint(x: v, y: 0.4), goyang: 0.002)] }
    /// posisi berpindah halus dari a ke b mulai detik m selama d
    func pindah(_ t: Double, _ a: Double, _ b: Double, _ m: Double, _ d: Double) -> Double { let k: Double = min(1, max(0, (t - m) / d)); return a + (b - a) * k }
    typealias H = [PenilaiTangan.Hasil]
    let kiri: H = jalan("ayun kiri", 30) { t in x(CGFloat(pindah(t, 1.0, 0.4, 0.3, 0.25)), L) }
    let kanan: H = jalan("ayun kanan", 30) { t in x(CGFloat(pindah(t, 0.35, 0.95, 0.3, 0.25)), L) }
    let balik: H = jalan("ayun dan balik", 50) { t in let v: Double = t < 0.7 ? pindah(t, 1.0, 0.4, 0.3, 0.25) : pindah(t, 0.4, 1.0, 0.75, 0.25); return x(CGFloat(v), L) }
    let dua: H = jalan("dua ayun", 80) { t in let u = t.truncatingRemainder(dividingBy: 1.3); let v: Double = u < 0.6 ? pindah(u, 1.0, 0.4, 0.2, 0.25) : pindah(u, 0.4, 1.0, 0.7, 0.3); return x(CGFloat(v), L) }
    let pelan: H = jalan("pelan", 60) { t in x(CGFloat(1.0 - t * 0.3), L) }
    let kepal = [f, f, f, f, f]
    let g: H = jalan("genggam", 70) { t in if t < 0.3 { return x(1.0, L) }; if t < 1.4 { return x(CGFloat(pindah(t, 1.0, 0.5, 0.5, 0.6)), kepal) }; return x(0.5, L) }
    var gBenar = false; if g.count == 3, g[0] == .genggam, case .lepas(let a, _) = g[2] { gBenar = a < -0.3 }
    var cek: [(String, Bool)] = []
    cek.append(("ayun ke kiri", kiri == [.geser(1)])); cek.append(("ayun ke kanan", kanan == [.geser(-1)])); cek.append(("ayun lalu kembali", balik == [.geser(1)]))
    cek.append(("dua kali ayun", dua == [.geser(1), .geser(1)])); cek.append(("gerak pelan diam saja", pelan.isEmpty)); cek.append(("genggam tarik lepas", gBenar))
    for (n, b) in cek { print("TANGAN", n, b ? "benar" : "SALAH"); if !b { gagal += 1 } }
    print("TANGAN urutan", GeserLayar.urutan.map { GeserLayar.tujuan($0, 1)?.rawValue ?? "utama" }); print("TANGAN gagal:", gagal)
    for s in ["nyalakan mode tangan", "matikan kamera", "matikan mode tangan", "buka kendali tangan", "lihat gerakan tanganku"] { var c = Store.shared.config; print("TANGAN suara", s, "→", AppCommand.olah(&c, s, now: Date())?.say ?? "-") }
    // gambar
    func tunggu(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    func simpan(_ v: NSView, _ n: String) { guard let l = v.layer, let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(v.bounds.width), pixelsHigh: Int(v.bounds.height), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0), let g = NSGraphicsContext(bitmapImageRep: r) else { return }
        g.cgContext.setFillColor(CGColor(red: 0.03, green: 0.06, blue: 0.1, alpha: 1)); g.cgContext.fill(v.bounds); l.render(in: g.cgContext); try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "build/snapshots/h-\(n).png")); print("ok", n) }
    let lap = LapisanTangan(); lap.tampil(nil); tunggu(2)
    lap.gambar([tanganContoh([f, y, y, y, f], CGPoint(x: 0.66, y: 0.28), u: 0.24)], 4.0 / 3, .tiga, 0.7); tunggu(0.3); if let v = lap.tampilan { simpan(v, "tangan3") }
    lap.gambar([tanganContoh(L, CGPoint(x: 0.3, y: 0.3), u: 0.2), tanganContoh(L, CGPoint(x: 0.95, y: 0.3), u: 0.2)], 4.0 / 3, .sepuluh, 0.5); tunggu(0.3); if let v = lap.tampilan { simpan(v, "tangan10") }; lap.tutup()
    let hv = NSHostingView(rootView: ZStack { Color(red: 0.02, green: 0.05, blue: 0.08); KendaliTanganPage() }.frame(width: 1440, height: 900).gayaJaga()); hv.frame = NSRect(x: 0, y: 0, width: 1440, height: 900)
    let w = NSWindow(contentRect: hv.frame, styleMask: [.titled], backing: .buffered, defer: false); w.contentView = hv; w.orderFrontRegardless(); tunggu(1.5)
    if let r = hv.bitmapImageRepForCachingDisplay(in: hv.bounds) { hv.cacheDisplay(in: hv.bounds, to: r); try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "build/snapshots/h-tangan-hal.png")) }
    // layar digenggam dan ditarik, difoto dari layar sungguhan
    GeserLayar.jendela = w
    func potretLayar(_ n: String) { tunggu(0.5); if let c = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(w.windowNumber), [.boundsIgnoreFraming]) { try? NSBitmapImageRep(cgImage: c).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "build/snapshots/h-\(n).png")); print("ok", n, c.width, c.height) } }
    potretLayar("g0"); GeserLayar.susun(0, 0, 0.95, 0.18); potretLayar("g1"); GeserLayar.susun(-0.3, 0.05, 0.95, 0.05); potretLayar("g2"); GeserLayar.susun(0, 0, 1, 0.3); potretLayar("g3")
    for p in CommandLine.arguments.dropFirst() + (((try? FileManager.default.contentsOfDirectory(atPath: "tools/tangan")) ?? []).sorted().map { "tools/tangan/" + $0 }) {
        guard let im = NSImage(contentsOfFile: p)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { continue }
        let q = VNDetectHumanHandPoseRequest(); q.maximumHandCount = 2; let t0 = Date(); do { try VNImageRequestHandler(cgImage: im, options: [:]).perform([q]) } catch { print("FOTO galat", error) }
        let h = (q.results ?? []).sorted { $0.confidence > $1.confidence }.compactMap { PusatTangan.urai($0, CGFloat(im.width) / CGFloat(im.height)) }; for o in (q.results ?? []) { if let x = PusatTangan.titik(o, CGFloat(im.width) / CGFloat(im.height)) { print("TITIK", p, String(format: "%.2f", o.confidence), x.map { String(format: "%.4f,%.4f,%.2f", $0.x, $0.y, $0.k) }.joined(separator: " ")) } }; print("FOTO", p, "tangan", q.results?.count ?? 0, "terbaca", h.map { "\($0.bentuk?.nama ?? "-") \($0.terbuka)" }, String(format: "%.0f ms", -t0.timeIntervalSinceNow * 1000))
    }
}
func ujiTanya() {
    WidgetAssets.directory = FileManager.default.currentDirectoryPath + "/Resources"
    let store = Store.shared, cal = Calendar.current
    var ps = PrayerSettings(); if let k = CityPreset.all.first(where: { $0.name == "Solo" }) { ps.city = "Solo"; ps.latitude = k.lat; ps.longitude = k.lon }; store.config.prayer = ps
    func r(_ j: String, _ h: Int, _ m: Int, _ hari: [Int], _ t: String? = nil) -> Reminder { var x = Reminder(hour: h, minute: m, emoji: "", title: j, message: "isi " + j); x.days = .init(hari); x.date = t; return x }
    let semua = Array(1...7)
    store.config.reminders = [r("Bangun dan Subuh", 4, 0, semua), r("Sarapan", 6, 30, semua), r("Minum air", 7, 15, semua), r("Gym · A Dada", 8, 0, [3]), r("Makan siang", 12, 15, semua), r("Minum air", 15, 30, semua), r("Tidur", 23, 0, semua), r("Bayar gym Thunder", 7, 30, [], "2027-01-26")]
    func di(_ y: Int, _ b: Int, _ d: Int, _ h: Int) -> Date { cal.date(from: DateComponents(year: y, month: b, day: d, hour: h, minute: 40))! }
    let now = di(2027, 1, 2, 22)
    let q = ["kapan ramadhan", "Hai Jaga, kapan Ramadan?", "berapa hari lagi puasa", "kapan puasa", "puasa berikutnya kapan", "kapan lebaran", "kapan lebaran haji", "idul adha 2027 tanggal berapa", "kapan isra mi'raj", "kapan maulid nabi", "nisfu sya'ban kapan", "kapan malam lailatul qadar", "tahun baru islam kapan", "kapan tahun baru", "hari besar islam apa aja",
        "tanggal merah berikutnya", "tanggal merah bulan mei", "besok libur nggak", "kapan nyepi", "kapan imlek", "libur nasional", "imsak jam berapa", "imsak besok", "buka puasa jam berapa", "buka puasa hari senin jam berapa", "besok buka puasa jam berapa", "hari ini hari besar apa", "libur bulan depan", "kapan 17 agustus", "kapan puasa asyura", "lagi bulan apa hijriah", "ramadhan tahun ini tanggal berapa", "ramadhan berapa lama lagi", "cek isi aplikasi", "cek uang", "cek gym", "cek cuaca", "cek badan", "cek menu besok", "cek belanja", "jadwal imsakiyah", "sepertiga malam jam berapa", "sholat dhuha jam berapa", "arah kiblat", "matahari terbit jam berapa",
        "cek semua", "cek semua isi jagaku", "periksa semua yang ada di aplikasi jagaku", "berapa hari lagi bayar gym", "sampai mana bacaan quran aku", "buku apa aja di rak", "status sinkron", "baterai hp berapa", "rekaman hp apa aja", "pengaturan jagaku apa aja", "perangkat apa aja yang tersambung", "tanggal hijriah hari ini",
        // yang lama harus tetap sama
        "jadwal besok apa aja", "sholat maghrib jam berapa", "jadwal sholat", "jam berapa sekarang", "hari ini tanggal berapa", "buka puasa", "buka jadwal", "doa buka puasa", "hadis puasa", "ingatkan sahur besok jam 3 pagi", "sudah sholat subuh", "gym hari ini libur", "cek jadwal", "cek tugas", "cek semua tugas", "baca semua di layar", "kalender bulan depan", "tambah tugas beli kue lebaran", "catat belanja lebaran 50 ribu", "timer 5 menit", "tidur jam berapa", "kapan bayar gym", "puasa sunnah", "lihat semua menu", "analisis", "menu buka puasa apa", "buat website ramadhan", "tugas", "jadwal", "sholat", "gym", "belanja", "cuaca", "misi", "puasa", "menu", "ramadhan", "badan", "kalender", "dashboard", "timer", "azan", "buku", "sunnah", "pengaturan"]
    let simpan = store.config
    for s in q { let l = AppCommand.sudahLengkap(s, now: now), h = AppCommand.jalankan(s, now: now); store.config = simpan
        var o = "(ke Claude)"
        if let x = h {
            if let k = x.kartu { let b: [String] = k.baris.map { $0.prefix(2).joined(separator: " = ") }; o = "[" + k.judul + "] " + k.sub + " :: " + b.joined(separator: " | ") } else { o = x.say + " {buka " + (x.buka ?? "-") + "}" }
        }
        print("TANYA", s, "→", o, l ? "" : "~") }
    for (n, d) in [("awal puasa", di(2027, 2, 8, 10)), ("tengah", di(2027, 2, 20, 10)), ("9 maret", di(2027, 3, 9, 10)), ("lebaran", di(2027, 3, 10, 10)), ("sesudah", di(2027, 3, 12, 10)), ("isra", di(2027, 1, 5, 10)), ("2028", di(2028, 1, 10, 10))] {
        for s in ["kapan ramadhan", "kapan lebaran", "kapan isra miraj", "tanggal merah"] { let h = AppCommand.jalankan(s, now: d); let k = h?.kartu; print("WAKTU", n, s, "→", k?.judul ?? "-", "/", k?.sub ?? "", "/", k?.baris.first ?? []) } }
    var lalu: (day: Int, month: Int, year: Int)?, aneh = 0
    for n in 0..<800 { let d = cal.date(byAdding: .day, value: n, to: di(2026, 11, 1, 12))!, h = Hijri.components(for: d, offset: 0)
        if let l = lalu, !(h.day == l.day + 1 && h.month == l.month) && !(h.day == 1 && (29...30).contains(l.day) && h.month == l.month % 12 + 1) { aneh += 1; print("HIJRI loncat", AppCommand.keyFmt.string(from: d), l, h) }
        if h.day == 1 { print("HIJRI", AppCommand.keyFmt.string(from: d), h.month, h.year) }; lalu = h }
    print("HIJRI aneh:", aneh, "| dilarang puasa 9, 10 Maret:", Hijri.isForbiddenFast(Hijri.components(for: di(2027, 3, 9, 5), offset: 0)), Hijri.isForbiddenFast(Hijri.components(for: di(2027, 3, 10, 5), offset: 0)))
    print("BEKAL", AppCommand.ringkasan(store.config, now: now).prefix(2600))
}
func ujiUcap() {
    WidgetAssets.directory = FileManager.default.currentDirectoryPath + "/Resources"
    _ = NSApplication.shared
    let store = Store.shared, sched = Scheduler(store: store), cal = Calendar.current
    var ps = PrayerSettings(); if let k = CityPreset.all.first(where: { $0.name == "Solo" }) { ps.city = "Solo"; ps.latitude = k.lat; ps.longitude = k.lon }; store.config.prayer = ps
    let semua = Set(1...7)
    func r(_ j: String, _ h: Int, _ m: Int, _ hari: Set<Int>, _ tgl: String? = nil) -> Reminder {
        var x = Reminder(hour: h, minute: m, emoji: "", title: j, message: ""); x.days = .init(hari); x.date = tgl; return x
    }
    store.config.reminders = [
        r("Bangun, Subuh, timbang", 4, 0, [2, 4, 6]), r("Bangun dan Subuh", 4, 0, [1, 3, 5, 7]), r("Ukur lingkar pinggang", 4, 10, [1]), r("Jangan tidur lagi", 4, 15, semua),
        r("Kena sinar matahari", 6, 0, semua), r("Sarapan", 6, 30, semua), r("Minum air", 7, 15, semua), r("Bayar gym Thunder", 7, 30, [], "2027-01-26"), r("Kenalan alat gym", 8, 0, [], "2027-01-03"),
        r("Gym · A Dada dan punggung", 8, 0, [3]), r("Gym · B Kaki dan perut", 8, 0, [4]), r("Belanja segar (Rp20.000)", 8, 0, [5]), r("Gym · C Bahu dan lengan", 8, 0, [6]), r("Gym · D Kaki dan lengan", 8, 0, [7]),
        r("Whey", 9, 30, [1, 2, 5]), r("Whey setelah gym", 9, 30, [3, 4, 6, 7]), r("Belanja mingguan (Rp180.000)", 10, 0, [7]), r("Mulai kerja", 10, 0, [2, 3, 4, 5, 6]), r("Minum air", 11, 0, semua),
        r("Makan siang", 12, 15, [1, 2, 3, 4, 5, 7]), r("Makan siang", 12, 30, [6]), r("Minum air", 13, 30, semua), r("Stop kopi", 14, 0, semua), r("Minum air", 15, 30, semua), r("Camilan", 16, 0, [1, 2, 4, 5]),
        r("Gym · Lari sore", 16, 30, [1, 5]), r("Makan malam", 18, 15, semua), r("Minum air", 19, 30, semua), r("Siap-siap tidur", 20, 30, semua), r("Tidur", 21, 0, semua)]
    let f = DateFormatter(); f.dateFormat = "HH.mm"; let g = DateFormatter(); g.dateFormat = "EEE d MMM"
    var hilang = 0, umum = 0, terpakai = Set<String>()
    let awal = cal.date(from: DateComponents(year: 2027, month: 1, day: 3, hour: 1))!
    for n in Array(0..<7) + [23] {
        let d = cal.date(byAdding: .day, value: n, to: awal)!
        print("UCAP ==", g.string(from: d))
        var b: [(Date, String, [String])] = sched.agenda(for: d).map { ($0.date, $0.title + ($0.kind == .prayer ? " [azan]" : ""), sched.suara($0)) }
        b += sched.tambahan(for: d).map { ($0.date, "+ " + $0.judul, $0.klip) }
        for x in b.sorted(by: { $0.0 < $1.0 }) {
            print("UCAP", f.string(from: x.0), x.1, "->", x.2.joined(separator: "+"))
            for k in x.2 { terpakai.insert(k); if SuaraPengingat.berkas(k).flatMap({ NSSound(contentsOf: $0, byReference: false) }) == nil { hilang += 1; print("UCAP HILANG", k) }; if k.hasPrefix("umum") { umum += 1 } }
        }
    }
    print("UCAP klip hilang:", hilang, "jatuh ke umum:", umum, "jenis terpakai:", terpakai.count)
    let p = PutarSuara(["bangun", "timbang"])!, t0 = Date(); p.mulai()
    while p.jalan, Date().timeIntervalSince(t0) < 60 { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
    print("UCAP putar: diulang", p.sudah, "lama", Date().timeIntervalSince(t0), "hitungan", p.lama)
    let q = PutarSuara(["minum-1"])!; q.mulai(); RunLoop.main.run(until: Date().addingTimeInterval(2)); q.berhenti(); let s0 = q.sudah; RunLoop.main.run(until: Date().addingTimeInterval(6))
    print("UCAP dihentikan di tengah: tetap diam", q.sudah == s0 && !q.jalan)
}

@available(macOS 13.0, *)
@MainActor
func petaCuaca() {
    WidgetAssets.directory = FileManager.default.currentDirectoryPath + "/Resources"
    try? FileManager.default.createDirectory(atPath: "build/snapshots", withIntermediateDirectories: true)
    _ = NSApplication.shared; NSApp.setActivationPolicy(.regular); NSApp.activate(ignoringOtherApps: true)
    let store = Store.shared, sched = Scheduler(store: store), acts = AppActions()
    acts.agendaFor = { sched.agenda(for: $0) }; acts.nextPrayer = { sched.nextPrayer() }
    var ps = PrayerSettings(); if let k = CityPreset.all.first(where: { $0.name == "Solo" }) { ps.city = "Solo"; ps.latitude = k.lat; ps.longitude = k.lon }; store.config.prayer = ps
    func tunggu(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    Cuaca.segarkan(ps); for _ in 0..<25 where Cuaca.tersimpan(ps) == nil { tunggu(1) }
    print("PETA cuaca:", Cuaca.tersimpan(ps).flatMap { Cuaca.peta($0, ps, Date()) } as Any)
    let hv = NSHostingView(rootView: JarvisHome(store: store, actions: acts, buka: { _ in }, menu: { }).frame(width: 1440, height: 860))
    let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1440, height: 860), styleMask: [.titled], backing: .buffered, defer: false); win.contentView = hv; win.makeKeyAndOrderFront(nil); win.orderFrontRegardless()
    func cari(_ v: NSView) -> WKWebView? { (v as? WKWebView) ?? v.subviews.lazy.compactMap(cari).first }
    tunggu(5); guard let w = cari(hv) else { print("PETA: web tidak ada"); return }
    func js(_ s: String) -> String { var h: String?; w.evaluateJavaScript(s) { v, e in h = v.map { "\($0)" } ?? "nil \(e.map { "\($0)" } ?? "")" }; let a = Date().addingTimeInterval(12); while h == nil && Date() < a { tunggu(0.03) }; return h ?? "habis" }
    func foto(_ n: String) { if let c = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(win.windowNumber), [.boundsIgnoreFraming, .bestResolution]), let d = NSBitmapImageRep(cgImage: c).representation(using: .jpeg, properties: [.compressionFactor: 0.85]) { try? d.write(to: URL(fileURLWithPath: "build/snapshots/h-\(n).jpg")); print("ok", n) } }
    _ = js("window.EE=[];addEventListener('error',e=>EE.push(e.message));{const l=console.log;console.log=(...a)=>{EE.push(a.join(' '));l(...a)}};1")
    tunggu(12); print("PETA terlihat:", win.occlusionState.contains(.visible), "| layar utama:", js("[Peta.status,D.item[5],'kini '+D.kini,'langit '+Peta.kini(D.kini)].join(' | ')")); foto("peta0")
    func suara(_ q: String) { guard let h = AppCommand.jalankan(q) else { print("PETA suara TIDAK DIKENALI:", q); return }
        print("PETA suara:", q, "→", h.say, "|", h.kartu?.jenis ?? "-"); VoiceAssistant.shared.kartu = h.kartu; VoiceAssistant.shared.entries.append(.init(fromUser: false, text: h.say)); VoiceAssistant.shared.objectWillChange.send(); tunggu(0.6); print("   terbuka:", js("Peta.buka"), "tanda aplikasi:", AppCommand.petaTampil) }
    suara("tampilkan cuaca melalui peta"); tunggu(5); foto("peta1"); print("PETA:", js("Peta.status")); tunggu(5); foto("peta2"); tunggu(12); print("PETA kota:", js("Peta.status"), "| unduhan:", PetaCuaca.catatan); foto("peta3")
    _ = js("{let n=0;const f=()=>{n++;requestAnimationFrame(f)};f();window.NN=()=>n};1"); tunggu(4); print("PETA fps:", js("NN()/4"))
    suara("zoom out"); tunggu(7); foto("peta4"); print("PETA:", js("Peta.status")); suara("daerah mana yang hujan"); tunggu(8); foto("peta5"); print("PETA:", js("Peta.status"), js("document.querySelector('#Pt .ka').innerText.replace(/\\n/g,' / ')"))
    suara("perbesar"); tunggu(2); suara("tutup peta"); tunggu(1.5); print("PETA ditutup:", js("Peta.buka"))
    suara("di mana yang hujan"); tunggu(9); foto("peta6"); suara("jadwal hari ini"); tunggu(2); print("PETA setelah jawaban lain:", js("Peta.buka+' '+(kartu&&kartu.judul)")); _ = js("document.body.click();1")
    for q in ["tampilkan cuaca lewat peta", "tampilkan cuaca di peta", "coba tampilkan cuacanya pakai maps", "cuaca sekarang gimana", "peta cuaca", "tampilkan peta", "kota mana yang lagi hujan", "di mana yang hujan", "cuaca besok", "hujan nggak hari ini", "buka maps", "zoom out", "tutup", "hapus tugas peta", "besok jam 9 cari peta"] { let h = AppCommand.jalankan(q); print("KALIMAT", q, "→", h?.say ?? "nil", "|", h?.kartu?.jenis ?? "-") }
    let pagi = Calendar.current.date(bySettingHour: 6, minute: 30, second: 0, of: Date())!, l1 = AppCommand.laporan(store.config, pagi), l2 = AppCommand.laporan(store.config, pagi.addingTimeInterval(8 * 3600))
    print("DOA pagi:", l1.susul.map(\.judul), "| siang:", l2.susul.map(\.judul)); VoiceAssistant.shared.kartu = l1.kartu; VoiceAssistant.shared.susul = l1.susul; VoiceAssistant.shared.entries.append(.init(fromUser: false, text: l1.say)); VoiceAssistant.shared.objectWillChange.send()
    tunggu(11); print("DOA tampil:", js("kartu&&kartu.judul+' | '+kartu.sub")); foto("doa")
    print("PETA kesalahan:", js("JSON.stringify(EE)"), "bola", js("[!!B3,window.G3||''].join(' ')"), js("(()=>{const c=document.createElement('canvas'),g=c.getContext('webgl2');if(!g)return 'nihil';const e=g.getExtension('WEBGL_debug_renderer_info');return [g.isContextLost(),g.getParameter(e?e.UNMASKED_RENDERER_WEBGL:g.RENDERER),g.getParameter(g.MAX_TEXTURE_SIZE)].join(' ')})()"))
}

@available(macOS 13.0, *)
@MainActor
func jarvis() {
    WidgetAssets.directory = FileManager.default.currentDirectoryPath + "/Resources"
    try? FileManager.default.createDirectory(atPath: "build/snapshots", withIntermediateDirectories: true)
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.accessory)
    let store = Store.shared, sched = Scheduler(store: store), acts = AppActions()
    acts.agendaFor = { sched.agenda(for: $0) }
    acts.nextPrayer = { sched.nextPrayer() }
    var klik = ""
    let hv = NSHostingView(rootView: JarvisHome(store: store, actions: acts, buka: { klik = $0.rawValue }, menu: { klik = "menu" }).frame(width: 1280, height: 760))
    let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 760), styleMask: [.titled], backing: .buffered, defer: false)
    win.contentView = hv; win.orderFrontRegardless()
    func tunggu(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    func cari(_ v: NSView) -> WKWebView? { (v as? WKWebView) ?? v.subviews.lazy.compactMap(cari).first }
    tunggu(4)
    guard let w = cari(hv) else { print("JARVIS: web tidak ada"); return }
    func js(_ s: String) -> String {
        var h: String?
        w.evaluateJavaScript(s) { v, e in h = v.map { "\($0)" } ?? "nil \(e.map { "\($0)" } ?? "")" }
        let a = Date().addingTimeInterval(10); while h == nil && Date() < a { tunggu(0.03) }
        return h ?? "waktu habis"
    }
    func foto(_ n: String) {
        var beres = false
        let k = WKSnapshotConfiguration(); k.snapshotWidth = 900
        w.takeSnapshot(with: k) { img, _ in
            if let t = img?.tiffRepresentation, let r = NSBitmapImageRep(data: t), let p = r.representation(using: .jpeg, properties: [.compressionFactor: 0.75]) {
                try? p.write(to: URL(fileURLWithPath: "build/snapshots/\(n).png")); print("ok", n)
            }
            beres = true
        }
        let a = Date().addingTimeInterval(15); while !beres && Date() < a { tunggu(0.05) }
    }
    print("JARVIS muat:", js("[document.fonts.check('20px Sora'), document.getElementById('jam').textContent, document.getElementById('nx').textContent, el.map(e=>e.textContent).join('|')].join(' / ')"))
    _ = js("window.N=0;{const g=gambar;gambar=T=>{N++;g(T)}};1")
    _ = js("N=0;1"); tunggu(3); print("JARVIS fps diam:", js("N/3"))
    foto("j1-diam")
    let va = VoiceAssistant.shared
    print("JARVIS suara offline id-ID:", va.suaraOffline)
    va.phase = .listening; tunggu(4.5)
    print("JARVIS dipanggil:", js("[D.fasa, buka, K.toFixed(2), teksBawah()].join(' / ')"))
    foto("j2-dipanggil")
    va.liveText = "geser gym besok ke jam lima sore"
    _ = js("N=0;1")
    for i in 0..<60 { va.pengukur.nilai = 0.4 + 0.5 * abs(sin(Float(i) * 0.7)); tunggu(0.05) }
    print("JARVIS fps bicara:", js("[(N/3).toFixed(1), 'Q', Q.toFixed(2), 'V', V.toFixed(2), teksBawah()].join(' ')"))
    foto("j3-bicara")
    print("JARVIS bola HD:", js("[!!B3, window.G3||'', document.getElementById('g')?.width, Q].join(' ')"))
    if let h = AppCommand.jalankan("jadwal besok apa aja") { va.liveText = ""; va.kartu = h.kartu; va.entries.append(.init(fromUser: false, text: h.say)); va.objectWillChange.send(); tunggu(3); foto("j4-slide"); print("JARVIS slide:", js("document.getElementById('C').textContent")) }
    for (i, q) in ["jadwal seminggu ini", "sunnah hari ini", "kamu bisa apa"].enumerated() { if let h = AppCommand.jalankan(q) { va.kartu = h.kartu; va.entries.append(.init(fromUser: false, text: h.say)); va.objectWillChange.send(); tunggu(2.5); if i != 1 { foto("j5-\(i)") } } }
    // hanya satu bola: di layar utama bola melayang harus sembunyi; begitu jendelanya ditutup, bola melayang yang muncul
    func melayang() -> Int { NSApp.windows.filter { $0 is NSPanel && $0.isVisible }.count }
    va.phase = .idle; tunggu(1); va.phase = .listening; tunggu(1)
    print("JARVIS bola melayang saat layar utama tampil:", melayang(), "layarTampil", va.layarTampil())
    win.orderOut(nil); tunggu(1.5); print("JARVIS bola melayang saat jendela ditutup:", melayang())
    win.orderFrontRegardless(); tunggu(1.5); print("JARVIS bola melayang setelah dibuka lagi:", melayang())
    va.kartu = nil
    _ = js("el[0].click();1"); tunggu(0.5)
    print("JARVIS klik jadwal ->", klik, "fasa", va.phase)
    va.liveText = ""; va.entries.append(.init(fromUser: false, text: "Oke, Gym Lari sore sekarang tiap Minggu jam 17.00.")); tunggu(1)
    print("JARVIS jawaban:", js("teksBawah()"))
    tunggu(13); print("JARVIS tutup sendiri:", js("[buka, K.toFixed(2)].join(' ')"))
    // timer dan stopwatch
    let pw = PengaturWaktu.shared
    if let h = AppCommand.jalankan("timer rebus telur 7 menit") { va.kartu = h.kartu; va.entries.append(.init(fromUser: false, text: h.say)); va.objectWillChange.send(); tunggu(2.5); foto("j6-timer"); print("JARVIS timer:", h.say, js("hidup(kartu).teks")) }
    _ = AppCommand.jalankan("mulai stopwatch"); tunggu(9); foto("j7-panel"); print("JARVIS panel:", js("document.getElementById('W').textContent"), "bar", pw.teksBar()?.teks ?? "-")
    _ = js("document.querySelector('#W button').click();1"); tunggu(0.6); print("JARVIS jeda lewat klik:", pw.timer.first?.jeda ?? -1)
    pw.hapus(pw.timer.map(\.id)); pw.stopwatchHapus(); pw.tambah(1.2, nama: "Plank"); tunggu(3); foto("j8-habis"); print("JARVIS habis:", pw.berbunyi, js("kartu&&kartu.jenis"))
    _ = js("document.body.click();1"); tunggu(1.5); print("JARVIS diam:", pw.berbunyi, js("kartu&&kartu.jenis"))
    if let h = AppCommand.jalankan("analisis jadwal hari ini") { va.kartu = h.kartu; va.entries.append(.init(fromUser: false, text: h.say)); va.objectWillChange.send(); tunggu(3); foto("j9-analisis") }
    // tidak mau bicara: ketik atau pilih
    _ = js("jarvis.tutup();document.getElementById('T').click();1"); tunggu(1); foto("j10-ketik"); print("JARVIS ketik:", js("!$('K').hidden&&document.activeElement.id"))
    let jml = va.entries.count
    _ = js("K1.value='jadwal besok';$('K').requestSubmit();1"); tunggu(2.5); print("JARVIS hasil ketik:", va.entries.count - jml, va.entries.last?.text.prefix(50) ?? "", "fasa", va.phase)
    _ = js("jarvis.tutup();bukaKetik();document.querySelector('#K2 button').click();1"); tunggu(2.5); print("JARVIS hasil pilih:", va.entries.last?.text.prefix(50) ?? "", "fasa", va.phase, js("$('K').hidden"))
    // perubahan bebas dari Claude: tersimpan, menolak yang rusak, dan bisa dibatalkan
    let sebelum = store.config.reminders.count
    print("DATA tambah:", AppCommand.tambal(#"{"aksi":"tambah","bagian":"reminders","isi":{"title":"Uji data","hour":22,"minute":5,"days":[2]}}"#) ?? "ditolak", store.config.reminders.count - sebelum)
    print("DATA ubah:", AppCommand.tambal(#"{"aksi":"ubah","bagian":"reminders","cari":{"title":"uji data"},"isi":{"hour":23}}"#) ?? "ditolak", store.config.reminders.last?.timeText ?? "")
    print("DATA rusak:", AppCommand.tambal(#"{"aksi":"ubah","bagian":"budget","isi":{"lists":"x"}}"#) ?? "ditolak", AppCommand.tambal(#"{"aksi":"hapus","bagian":"reminders"}"#) ?? "ditolak", AppCommand.tambal(#"{"aksi":"ubah","bagian":"akun","isi":{}}"#) ?? "ditolak")
    print("DATA pengaturan:", AppCommand.tambal(#"{"aksi":"ubah","bagian":"general","isi":{"focusMinutes":40}}"#) ?? "ditolak", store.config.general.focusMinutes)
    _ = AppCommand.jalankan("batalkan"); print("DATA batalkan:", store.config.general.focusMinutes)
    print("DATA hapus:", AppCommand.tambal(#"{"aksi":"hapus","bagian":"reminders","cari":{"title":"Uji data"}}"#) ?? "ditolak", store.config.reminders.count - sebelum)
    win.orderOut(nil)
}

/// Klik semua halaman dan panggil Jaga dari halaman lain, seperti pemakaian sungguhan.
@available(macOS 13.0, *)
@MainActor
func klikSemua() {
    func tunggu(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    print("UJI tangkap galat audio:", JagaCoba { NSException(name: .init("Uji"), reason: "format berubah", userInfo: nil).raise() } ?? "TIDAK tertangkap")
    let store = Store.shared, router = Router(), acts = AppActions(), sched = Scheduler(store: store), va = VoiceAssistant.shared
    acts.agendaToday = { sched.agenda(for: Date()) }; acts.agendaFor = { sched.agenda(for: $0) }; acts.nextPrayer = { sched.nextPrayer() }
    let v = MainView(router: router, store: store, sync: SyncService(store: store), watcher: NotificationWatcher(), tasbih: TasbihModel(), focus: FocusTimer(), actions: acts)
    let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1060, height: 700), styleMask: [.titled], backing: .buffered, defer: false)
    win.contentViewController = NSHostingController(rootView: v); win.orderFrontRegardless(); tunggu(2)
    AppCommand.bukaHalaman = { h in router.semua = h == "menu"; router.page = Page(rawValue: h); win.orderFrontRegardless() }
    print("UJI izin mikrofon:", AVCaptureDevice.authorizationStatus(for: .audio).rawValue, "layar awal Jarvis:", va.layarTampil())
    func melayang() -> Int { NSApp.windows.filter { $0 is NSPanel && $0.isVisible }.count }
    for p in Page.allCases where p != .web {
        router.page = p; tunggu(0.8)
        va.phase = .listening; tunggu(0.5); let m = melayang(); va.phase = .idle; tunggu(0.8)
        print("UJI halaman", p.rawValue, "ok, bola melayang", m)
    }
    for asal in [Page.voice, .schedule, .settings] {
        router.page = asal; tunggu(0.6)
        va.toggle(); tunggu(2)   // klik asisten
        print("UJI klik asisten dari", asal.rawValue, "-> layar Jarvis:", va.layarTampil(), "fasa", va.phase, "galat", va.lastError ?? "-")
        va.cancelWork(); tunggu(0.8)
    }
    router.semua = true; router.page = nil; tunggu(0.8); va.toggle(); tunggu(1.5); print("UJI dari semua menu -> layar Jarvis:", va.layarTampil()); va.cancelWork()
    win.orderOut(nil); tunggu(0.8); va.toggle(); tunggu(2); print("UJI dari jendela tertutup -> layar Jarvis:", va.layarTampil(), "bola melayang", melayang()); va.cancelWork(); tunggu(0.8)
    win.orderOut(nil)
}

// asisten menjawab dari isi buku: teks bawaan PDF, pencarian Arab, dan pertanyaan mana yang masuk ke kitab
@available(macOS 13.0, *)
@MainActor
func ujiKitab() {
    func tunggu(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    do {
        let f = FileManager.default.temporaryDirectory.appendingPathComponent("kitab-uji"); try? FileManager.default.removeItem(at: f)
        let rak = RakBuku(folder: f); print("KITAB tambah:", rak.tambah(URL(fileURLWithPath: "tools/contoh-kitab.pdf")) ?? "ok", rak.tambah(URL(fileURLWithPath: "tools/contoh-buku.pdf")) ?? "ok"); tunggu(3)
        let id = rak.buku[0].id
        for b in rak.buku { print("KITAB teks", b.judul, Kitab.info(rak, b.id).map { "\($0)" } ?? "-") }
        print("KITAB cari arab\n" + Kitab.terminal(["cari", id, "وضوء", "ماء", "مستعمل"], rak)); print("KITAB cari nihil:", Kitab.terminal(["cari", id, "زكاة"], rak))
        print("KITAB baca\n" + Kitab.terminal(["baca", id, "2", "99"], rak)); print("KITAB gambar:", Kitab.terminal(["gambar", id, "2"], rak)); print("KITAB salah:", Kitab.terminal(["baca", "../x", "1"], rak))
        for q in ["wa adillatuhu", "wadilatuhu", "fikih"] { print("KITAB judul", q, "→", rak.cari(q)?.judul ?? "-") }
        print("KITAB bekal\n" + Kitab.bekal(rak))
        let ya = ["Apa hukum wudhu pakai kopi?", "menurut wadilatuhu air liur anjing najis nggak", "Sahkah sholat tanpa menghadap kiblat", "apa yang membatalkan wudhu", "gimana cara tayamum", "jelaskan mandi wajib dari kitab"]
        let tidak = ["jam berapa sholat ashar", "ingatkan aku mandi wajib jam 5", "jadwal hari ini apa", "buka kitab wa adillatuhu", "sholat berikutnya kapan", "tambah tugas beli air galon", "bagaimana pengeluaranku bulan ini", "putar lagu azan"]
        print("KITAB tanya salah:", ya.filter { !Kitab.tanya($0) }, tidak.filter { Kitab.tanya($0) })
        rak.hapus(id); tunggu(1); print("KITAB terhapus:", !FileManager.default.fileExists(atPath: Kitab.folder(rak, id).path))
        // alur lengkap dengan Claude tiruan: pertanyaan masuk ke Claude dengan bekal kitab, jawabannya jadi slide
        print("KITAB rak asli:", RakBuku.shared.tambah(URL(fileURLWithPath: "tools/contoh-kitab.pdf")) ?? "ok"); tunggu(2)
        let va = VoiceAssistant.shared; va.send("Apa hukum wudhu pakai air mustakmal?", ketikan: true); print("KITAB fasa", va.phase)
        for _ in 0..<40 where va.phase == .working { tunggu(0.5) }
        print("KITAB jawaban:", va.entries.last?.text ?? "-", "| kartu:", va.kartu.map { "\($0.judul) / \($0.sub) / \($0.baris)" } ?? "-", "| galat:", va.lastError ?? "-")
    }
}

// asisten membaca layar "Semua menu": kalender, agenda, tugas, hadis
@available(macOS 13.0, *)
@MainActor
func ujiDasbor() {
    func tunggu(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    WidgetAssets.directory = FileManager.default.currentDirectoryPath + "/Resources"
    let cal = Calendar.current; var x = cal.dateComponents([.year, .month, .day], from: Date()); x.year = 2026; x.month = 12; x.day = 31; x.hour = 19; x.minute = 28
    let now = cal.date(from: x)!
    var c = AppConfig(); c.prayer.city = "Surakarta"; c.prayer.latitude = -7.5755; c.prayer.longitude = 110.8243
    func alarm(_ t: String, _ h: Int, _ m: Int, _ d: String?) -> Reminder { var r = Reminder(); r.title = t; r.hour = h; r.minute = m; r.enabled = true; r.date = d; r.days = [1, 2, 3, 4, 5, 6, 7]; return r }
    c.reminders = [alarm("Makan malam", 20, 0, nil), alarm("Tidur", 22, 30, nil), alarm("Bangun tidur", 4, 30, nil), alarm("Mulai antar camilan ke toko", 9, 0, "2027-01-02"), alarm("Rapat dengan Mas Seno", 13, 0, "2027-02-10")]
    AppCommand.tambahTugas(&c, "Hubungi 7 coffee shop", due: "2027-01-02", penting: true); AppCommand.tambahTugas(&c, "Beli kresek", due: "", penting: false)
    func tulis(_ h: AppCommand.Hasil?) -> String { h.map { h in ([h.kartu].compactMap { $0 } + h.susul).map { "[\($0.jenis)] \($0.judul) — \($0.sub) :: " + $0.baris.map { $0.filter { !$0.isEmpty }.joined(separator: " · ") }.joined(separator: " | ") }.joined(separator: "\n        ") } ?? "→ Claude" }
    for q in ["baca semua yang ada di layar", "cek layar belakang ada apa aja", "cek kalender", "kalender bulan depan", "kalender Februari", "kalender tanggal 2 Januari", "agenda hari ini apa aja", "agenda besok", "ada berapa agenda lagi hari ini", "hadis hari ini apa", "bacakan hadis yang di layar", "hadis tentang makan", "hadis sebelum tidur", "hadis jual beli", "tampilkan doa kemudahan", "doa biar usaha lancar", "doa yang tadi", "doa keluar rumah", "doa naik pesawat", "hadis kerja", "tanggal hijriah hari ini", "tugas aku apa aja", "jadwal bulan depan apa aja",
              "masukkan rapat ke kalender besok jam 9", "buka beranda", "jadwal hari ini", "sunnah hari ini", "lihat semua", "ada tanggal merah nggak bulan depan"] {
        var k = c; print("DASBOR", q, "\n        " + tulis(AppCommand.olah(&k, q, now: now)))
    }
    print("DASBOR bekal\n" + AppCommand.ringkasan(c, now: now).prefix(3500))
    let semua = SunnahPlan.info.flatMap { i in (SunnahHadis.semua[i.id]?.k ?? []).map { AppCommand.kartuHadis($0, i.name) } }; print("DASBOR hadis", semua.count)
    _ = tunggu
}

@main
struct SnapMain {
    @MainActor static func main() {
        if #available(macOS 13.0, *), ProcessInfo.processInfo.environment["SNAP"] == "pesawat" { setvbuf(stdout, nil, _IONBF, 0); ujiPesawat(); return }
        if #available(macOS 13.0, *), ProcessInfo.processInfo.environment["SNAP"] == "tangan" { setvbuf(stdout, nil, _IONBF, 0); ujiTangan(); return }
        if ProcessInfo.processInfo.environment["SNAP"] == "tanya" { setvbuf(stdout, nil, _IONBF, 0); ujiTanya(); return }
        if ProcessInfo.processInfo.environment["SNAP"] == "ucap" { setvbuf(stdout, nil, _IONBF, 0); ujiUcap(); return }
        if #available(macOS 13.0, *), ProcessInfo.processInfo.environment["SNAP"] == "peta" { setvbuf(stdout, nil, _IONBF, 0); petaCuaca(); return }
        if #available(macOS 13.0, *) { if ProcessInfo.processInfo.environment["SNAP"] == "kitab" { setvbuf(stdout, nil, _IONBF, 0); ujiKitab(); return }
            if ProcessInfo.processInfo.environment["SNAP"] == "dasbor" { setvbuf(stdout, nil, _IONBF, 0); ujiDasbor(); return }
            if ProcessInfo.processInfo.environment["SNAP"] == "halaman" { setvbuf(stdout, nil, _IONBF, 0); semuaHalaman(); return }
            setvbuf(stdout, nil, _IONBF, 0); klikSemua(); jarvis(); menuSnap(); ibadah(); run() }
    }
}
