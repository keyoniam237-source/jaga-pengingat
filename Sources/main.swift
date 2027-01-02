import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let store = Store.shared
    lazy var sync = SyncService(store: store)
    lazy var scheduler = Scheduler(store: store)
    let touchBar = TouchBarController()
    let watcher = NotificationWatcher()
    let tasbih = TasbihModel()
    let focus = FocusTimer()
    let screen = ScreenBanner()
    let router = Router()
    let actions = AppActions()
    lazy var location = LocationService(store: store)
    lazy var widgets = DesktopWidgets(store: store, scheduler: scheduler)

    var statusItem: NSStatusItem!
    var mainWindow: NSWindow?
    var refreshTimer: Timer?
    private var lastDockSetting: Bool?

    private let hhmm: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        applyDockPolicy()
        HurufJaga.daftar()
        JagaTheme.applyAppearance()
        setupMainMenu()
        setupStatusItem()
        wireActions()
        wireTouchBar()
        wireTools()
        wireVoice()
        Kitab.siapkanSemua()
        wireWaktu()

        scheduler.onFire = { [weak self] item in self?.fire(item) }
        scheduler.onSuara = { [weak self] x in
            self?.touchBar.show(Banner(kind: .alarm, title: x.judul, detail: x.rinci, duration: 15, suara: x.klip, symbol: x.simbol))
        }
        scheduler.start()
        wireIbadah()

        watcher.onNotification = { [weak self] n in self?.handle(n) }
        watcher.setEnabled(store.config.notifications.enabled)

        Diagnosa.mulai()
        sync.start()
        mulaiUji()
        location.start()
        widgets.onOpen = { [weak self] in self?.showMainWindow() }
        widgets.onSettings = { [weak self] in self?.openSettings() }
        widgets.refresh()
        checkHomeworkCelebration()

        NotificationCenter.default.addObserver(forName: .jagaBukaBelanja, object: nil, queue: .main) { [weak self] _ in
            WebCenter.shared.sync = self?.sync
            WebCenter.shared.bukaBelanja()
            self?.router.page = .web
        }
        NotificationCenter.default.addObserver(forName: .jagaConfigChanged, object: nil, queue: .main) { [weak self] _ in
            self?.configChanged()
        }

        let t = Timer(timeInterval: 15, repeats: true) { [weak self] _ in self?.refreshTray() }
        RunLoop.main.add(t, forMode: .common)
        refreshTimer = t
        refreshTray()

        if store.config.general.openWindowOnLaunch { showMainWindow() }

        touchBar.show(Banner(kind: .info, title: "\(JagaInfo.appName) aktif",
                             detail: "Ketuk ikon jam di Touch Bar untuk Agenda, To-do, Sekolah, Tasbih & Fokus",
                             duration: 4, symbol: "checkmark.seal"))
    }

    private func wireIbadah() {
        IbadahCenter.shared.onRemind = { [weak self] title, detail, symbol, tujuan in
            guard let self = self else { return }
            self.touchBar.show(Banner(kind: .prayer, title: title, detail: detail, duration: 20,
                                      sound: "Purr", symbol: symbol, tujuan: tujuan))
        }
        IbadahCenter.shared.start(store: store)
    }

    func openIbadah(_ tujuan: String) {
        if tujuan.hasPrefix("quran") {   // mushaf ada di Ruang Baca
            if let a = RuangBacaPage.aktif { a.buka("quran") } else { RuangBacaPage.antre = "quran"; router.page = .quran }
            showMainWindow(); return
        }
        IbadahCenter.shared.request(tujuan)
        let p: Page = tujuan.hasPrefix("quran") ? .quran : .sunnah
        if router.page == p { IbadahCenter.shared.show(p.rawValue) } else { router.page = p }
        showMainWindow()
    }

    private var bunyiTimer: NSSound?
    private var batasBunyi: Timer?
    /// Timer dan stopwatch: bunyi, banner, dan hitungan di menu bar.
    private func wireWaktu() {
        let w = PengaturWaktu.shared
        AppCommand.sedangBunyi = { [weak self] in w.berbunyi || self?.touchBar.sedangBunyi == true }
        AppCommand.diamkan = { [weak self] in
            if self?.touchBar.sedangBunyi == true { self?.touchBar.dismissTapped() }
            w.diam()
        }
        // tepukan hanya dihitung di sela bunyi, supaya alarm tidak mematikan dirinya sendiri
        AppCommand.selaBunyi = { [weak self] in self?.bunyiTimer.map { let t = $0.currentTime.truncatingRemainder(dividingBy: 3.6); return t > 1.7 || $0.volume == 0 } ?? true }
        w.onUbah = { [weak self] in self?.refreshTray() }
        w.onDetik = { [weak self] in
            self?.refreshTray()
            // selama kamu bicara, bunyinya dipelankan supaya perintahmu terdengar
            self?.bunyiTimer?.volume = VoiceAssistant.shared.phase == .listening ? 0 : Self.volumeAlarm
        }
        w.onHabis = { [weak self] t in
            guard let self = self else { return }
            Diagnosa.catat("timer habis")
            self.hentikanBunyiTimer()
            let dir = WidgetAssets.directory.map { URL(fileURLWithPath: $0) } ?? Bundle.main.resourceURL
            let s = dir.flatMap { NSSound(contentsOf: $0.appendingPathComponent("bunyi/alarm.wav"), byReference: false) } ?? NSSound(named: "Glass")
            s?.loops = true; s?.volume = Self.volumeAlarm; s?.play()
            self.bunyiTimer = s
            let lama = self.store.config.general.alarmSeconds
            let b = Timer(timeInterval: lama, repeats: false) { [weak self] _ in self?.hentikanBunyiTimer() }   // tulisannya tetap ada sampai ditutup
            RunLoop.main.add(b, forMode: .common); self.batasBunyi = b
            if VoiceAssistant.shared.layarTampil() { return }   // layar utama sudah menampilkannya besar
            self.touchBar.show(Banner(kind: .alarm, title: "\(t.sebutan) selesai", detail: "\(PengaturWaktu.sebut(t.durasi)) sudah habis", duration: lama, symbol: "timer"))
            if LayarJarvis.aktif, NSApp.isActive { AppCommand.bukaHalaman?("utama") }
        }
        w.onDiam = { [weak self] in
            self?.hentikanBunyiTimer()
            if self?.touchBar.tampilTimer == true { self?.touchBar.dismissTapped() }
        }
        w.pulihkan()
    }
    private static var volumeAlarm: Float { Float(max(0.5, Bunyi.volume)) }
    private func hentikanBunyiTimer() { bunyiTimer?.stop(); bunyiTimer = nil; batasBunyi?.invalidate(); batasBunyi = nil }

    private func wireVoice() {
        VoiceHotKey.register()
        VoiceAssistant.shared.onStatus = { [weak self] title, detail, symbol in
            self?.touchBar.show(Banner(kind: .info, title: title, detail: detail, duration: 6, symbol: symbol))
        }
        AppCommand.agendaLayar = { [weak self] d in self?.scheduler.agenda(for: d) ?? [] }
        AppCommand.sholatBerikut = { [weak self] in self?.scheduler.nextPrayer() }
        AppCommand.sinkron = { [weak self] in self?.sync.syncNow() }
        AppCommand.fokus = { [weak self] on in
            guard let self = self else { return }
            if on { self.focus.start(.focus, minutes: self.store.config.general.focusMinutes) } else { self.focus.stop() }
        }
        AppCommand.isiAplikasi = { [weak self] k, d in
            guard let self = self else { return nil }
            switch k {
            case "sunnah":
                let x = IbadahCenter.shared.reminders(for: d, config: self.store.config).sorted { $0.date < $1.date }
                let n = AppCommand.namaTgl(d, Date())
                return AppCommand.Kartu(judul: "Sunnah " + (["Hari ini", "Besok"].contains(n.judul) ? n.judul.lowercased() : n.judul), sub: n.sub, jenis: "waktu",
                                        baris: x.prefix(16).map { [$0.title, self.hhmm.string(from: $0.date).replacingOccurrences(of: ":", with: "."), ""] })
            case "tasbih":
                return AppCommand.Kartu(judul: "\(self.tasbih.today)", sub: "Dzikir hari ini, \(self.tasbih.roundsToday) putaran")
            case "fokus":
                return self.focus.running ? AppCommand.Kartu(judul: self.focus.timeText, sub: "\(self.focus.modeLabel) sedang berjalan")
                    : AppCommand.Kartu(judul: "\(self.focus.sessionsToday) sesi", sub: "Fokus hari ini")
            case "perangkat":
                let d = self.sync.devices
                return AppCommand.Kartu(judul: "Perangkat", sub: d.isEmpty ? "Belum ada perangkat lain yang tercatat" : "\(d.count) memakai akun ini", jenis: "harga",
                                        baris: d.prefix(12).map { [$0.label, $0.isThis ? "Mac ini" : $0.lastSeen.map { AppCommand.sebutHari($0, now: Date()) } ?? "", $0.isThis ? "on" : ""] })
            case "akun":
                let s = self.sync, v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "-"
                let st = !s.isLoggedIn ? "belum masuk akun" : !s.isOnline ? "sedang offline" : s.pendingCount > 0 ? "\(s.pendingCount) menunggu dikirim" : "tersinkron"
                return AppCommand.Kartu(judul: s.account?.name ?? "Belum masuk", sub: st, jenis: "harga", baris: [["Internet", s.isOnline ? "tersambung" : "terputus", ""],
                    ["Terakhir sinkron", s.lastSync.map { self.hhmm.string(from: $0).replacingOccurrences(of: ":", with: ".") } ?? "belum pernah", ""], ["Menunggu dikirim", "\(s.pendingCount)", ""], ["Versi Jagaku", v, ""]])
            default: return nil
            }
        }
        AppCommand.bukaHalaman = { [weak self] h in
            guard let self = self else { return }
            switch h {
            case "belanja": NotificationCenter.default.post(name: .jagaBukaBelanja, object: nil)
            case "utama": self.router.semua = false; self.router.page = nil
            case "menu": self.router.semua = true; self.router.page = nil
            default: if let p = Page(rawValue: h) { self.router.page = p }
            }
            self.showMainWindow()
        }
        HologramLuar.shared.actions = actions
        VoiceAssistant.shared.checkClaude()
        PenjagaLaporan.shared.mulai()
        VoiceAssistant.shared.startClapIfAllowed()
    }

    /// Kendali untuk tes otomatis; mati total kecuali variabel lingkungan JAGAKU_UJI diset.
    private var penutupUji: NSWindow?
    private func mulaiUji() {
        guard let dir = ProcessInfo.processInfo.environment["JAGAKU_UJI"] else { return }
        let t = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self = self, let p = try? String(contentsOfFile: dir + "/perintah", encoding: .utf8) else { return }
            try? FileManager.default.removeItem(atPath: dir + "/perintah")
            let k = p.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ").map(String.init), va = VoiceAssistant.shared
            switch k.first {
            case "halaman": self.router.page = Page(rawValue: k.last ?? ""); self.showMainWindow()
            case "klik": va.toggle()
            case "batal": va.cancelWork()
            case "laporan": PenjagaLaporan.shared.tampil()
            case "tutupi":   // jendela putih menutupi Jagaku, seperti aplikasi lain
                let w = NSWindow(contentRect: NSScreen.main?.visibleFrame ?? .zero, styleMask: [.borderless], backing: .buffered, defer: false)
                w.isReleasedWhenClosed = false; w.backgroundColor = .white; w.orderFrontRegardless(); self.penutupUji = w
            case "bukatutup": self.penutupUji?.orderOut(nil); self.penutupUji = nil
            case "luar": Diagnosa.catat("LUAR " + HologramLuar.shared.keadaan)
            case "banner":
                self.screen.show(Banner(kind: .alarm, title: "Baca Quran 1 halaman", detail: "Setelah Isya, lanjut dari surah 1 Al-Fatihah", duration: 20), onClose: { self.screen.hide() }, onOpen: {}, onSudah: {})
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { Diagnosa.catat("KRISTAL " + self.screen.keadaanKristal); self.screen.hide() }
            case "ketik": va.batalDengar(); va.send(k.dropFirst().joined(separator: " "), ketikan: true)
            default: break
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { Diagnosa.catat("UJI \(k.joined(separator: " ")) → fasa \(va.phase), halaman \(self.router.page?.rawValue ?? "utama"), galat \(va.lastError ?? "-"), timer \(PengaturWaktu.shared.timer.map { $0.habis ? "HABIS" : PengaturWaktu.angka($0.sisa(Date())) }), stopwatch \(PengaturWaktu.shared.stopwatch.map { PengaturWaktu.angka($0.lama(Date()), naik: false) } ?? "-"), bunyi \(AppCommand.sedangBunyi()), jawab \(va.entries.last?.text.prefix(90) ?? "-")") }
        }
        RunLoop.main.add(t, forMode: .common)
    }

    @objc func talkToAssistant() { VoiceAssistant.shared.toggle() }
    @objc func openVoice() { router.page = .voice; showMainWindow() }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    // MARK: Penghubung

    private func wireActions() {
        actions.testItem = { [weak self] in self?.fire($0) }
        actions.testNotif = { [weak self] in self?.testNotification() }
        actions.showTouchBar = { [weak self] m in self?.touchBar.showMode(m) }
        actions.agendaToday = { [weak self] in self?.scheduler.agenda(for: Date()) ?? [] }
        actions.nextPrayer = { [weak self] in self?.scheduler.nextPrayer() }
        actions.agendaFor = { [weak self] d in self?.scheduler.agenda(for: d) ?? [] }
        actions.location = location
    }

    private func wireTouchBar() {
        touchBar.bannerWidth = CGFloat(store.config.general.bannerWidth)
        touchBar.agendaProvider = { [weak self] in self?.scheduler.agenda(for: Date()) ?? [] }
        touchBar.todoProvider = { [weak self] in
            guard let self = self else { return [] }
            let today = Store.todayKey
            return self.store.config.todos.sorted { a, b in
                let da = a.isDone(today: today), db = b.isDone(today: today)
                return da != db ? !da : a.createdAt < b.createdAt
            }
        }
        touchBar.onTodoToggle = { [weak self] id in
            guard let self = self, let i = self.store.config.todos.firstIndex(where: { $0.id == id }) else { return }
            self.store.config.todos[i].toggle(today: Store.todayKey)
        }
        touchBar.nextPrayerProvider = { [weak self] in self?.scheduler.nextPrayer() }
        touchBar.onAgendaTap = { [weak self] item in self?.showAgendaDetail(item) }
        touchBar.isPro = { [weak self] in self?.sync.isPro ?? false }
        touchBar.onNeedPro = { [weak self] feature in self?.needPro(feature) }
        touchBar.focusMinutes = { [weak self] in self?.store.config.general.focusMinutes ?? 25 }
        touchBar.breakMinutes = { [weak self] in self?.store.config.general.breakMinutes ?? 5 }
        touchBar.tasbih = tasbih
        touchBar.focus = focus
        touchBar.onBannerShow = { [weak self] b in
            guard let self = self, self.store.config.general.screenBanner || Azan.tanpaTouchBar || b.mascot != nil || b.tujuan != nil else { return }
            var openAction: (() -> Void)? = nil
            if b.bundleID != nil {
                openAction = { [weak self] in self?.touchBar.openAppTapped() }
            } else if let t = b.tujuan {
                openAction = { [weak self] in self?.touchBar.dismissTapped(); self?.openIbadah(t) }
            }
            self.screen.show(b,
                             onClose: { [weak self] in self?.touchBar.dismissTapped() },
                             onOpen: openAction,
                             onSudah: b.misi.map { k in { [weak self] in if let c = self?.store.config { Misi.beres(k, c, Date()) } } })
        }
        touchBar.onBannerHide = { [weak self] in
            self?.screen.hide()
            if self?.bunyiTimer != nil { PengaturWaktu.shared.diam() }   // banner timer ditutup = bunyinya berhenti
        }
        touchBar.setup()
    }

    private func wireTools() {
        tasbih.freeMode = store.config.general.tasbihFree
        tasbih.onChange = { [weak self] in self?.touchBar.refreshLive() }
        tasbih.onRoundComplete = { [weak self] in
            self?.touchBar.show(Banner(kind: .prayer, title: "Alhamdulillah",
                                       detail: "Satu putaran dzikir 33-33-34 selesai", duration: 4, symbol: "circle.grid.cross"))
        }
        focus.onTick = { [weak self] in
            self?.touchBar.refreshLive()
            self?.refreshTray()
        }
        focus.onStateChange = { [weak self] in
            self?.touchBar.focusStateChanged()
            self?.refreshTray()
        }
        focus.onFinish = { [weak self] mode in
            guard let self = self else { return }
            let b = mode == .focus
                ? Banner(kind: .alarm, title: "Sesi fokus selesai!",
                         detail: "Saatnya istirahat \(self.store.config.general.breakMinutes) menit. Kerja bagus",
                         duration: 20, sound: "Glass", symbol: "cup.and.saucer")
                : Banner(kind: .info, title: "Istirahat selesai",
                         detail: "Siap fokus lagi? Ketuk ikon jam → Fokus", duration: 12, sound: "Ping", symbol: "bolt")
            self.touchBar.show(b)
        }
    }

    private var lastOpenHomework: Int?

    /// Rayakan saat semua PR/ujian yang tertunda sudah dicentang
    private func checkHomeworkCelebration() {
        let today = Store.todayKey
        let open = store.config.homework.filter { !$0.done && $0.due >= today }.count
        defer { lastOpenHomework = open }
        guard let last = lastOpenHomework, last > 0, open == 0 else { return }
        touchBar.show(Banner(kind: .school, title: "Hebat! Semua PR & ujian beres",
                             detail: "Mr Jaga bangga. Sekarang waktunya istirahat.", duration: 8,
                             sound: "Hero", symbol: "checkmark.seal", mascot: "selesai"))
    }

    private func configChanged() {
        checkHomeworkCelebration()
        touchBar.bannerWidth = CGFloat(store.config.general.bannerWidth)
        watcher.setEnabled(store.config.notifications.enabled)
        if tasbih.freeMode != store.config.general.tasbihFree { tasbih.freeMode = store.config.general.tasbihFree }
        applyDockPolicy()
        refreshTray()
        widgets.refresh()
    }

    private func applyDockPolicy() {
        let show = store.config.general.showInDock
        guard show != lastDockSetting else { return }
        lastDockSetting = show
        NSApp.setActivationPolicy(show ? .regular : .accessory)
    }

    // MARK: Alarm, sholat & puasa

    func fire(_ item: AgendaItem) {
        var detail = item.detail
        if !item.note.isEmpty { detail += detail.isEmpty ? "Catatan: \(item.note)" : " · Catatan: \(item.note)" }
        // alarm yang cocok dengan sunnah harian ikut menampilkan sunnahnya
        let sunnah = item.kind == .reminder ? SunnahPlan.match(item.title) : nil
        if let s = sunnah { detail += (detail.isEmpty ? "" : " · ") + "Sunnah: " + SunnahPlan.inti(s) }
        let kind: Banner.Kind
        switch item.kind {
        case .reminder: kind = .alarm
        case .school: kind = .school
        default: kind = .prayer
        }
        touchBar.show(Banner(kind: kind,
                             title: item.title,
                             detail: detail,
                             duration: store.config.general.alarmSeconds,
                             sound: item.sound,
                             loopSound: item.kind == .reminder,
                             suara: scheduler.suara(item),
                             symbol: item.symbol,
                             mascot: item.mascot,
                             tujuan: sunnah.map { "sunnah:" + $0 },
                             misi: item.kind == .reminder ? Misi.kunciAlarm(item.id, store.config, Date()) : nil))
    }

    func showAgendaDetail(_ item: AgendaItem) {
        var detail = "\(hhmm.string(from: item.date)) · \(item.detail)"
        if !item.note.isEmpty { detail += " · Catatan: \(item.note)" }
        touchBar.show(Banner(kind: .info, title: item.title, detail: detail, duration: 8, symbol: item.symbol))
    }

    private func needPro(_ feature: String) {
        touchBar.show(Banner(kind: .info, title: "\(feature) fitur Pro",
                             detail: sync.isLoggedIn ? "Upgrade ke Pro untuk memakainya" : "Masuk di aplikasi untuk coba gratis 14 hari",
                             duration: 5, symbol: "lock"))
        router.page = .account
        showMainWindow()
    }

    // MARK: Pesan / notifikasi

    func handle(_ n: MirroredNotification) {
        let cfg = store.config.notifications
        guard cfg.enabled, sync.isPro else { return }

        let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: n.bundleID)
        let appName = appURL.map { FileManager.default.displayName(atPath: $0.path) }?
            .replacingOccurrences(of: ".app", with: "") ?? n.bundleID

        let excluded = cfg.excluded.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
            .filter { !$0.isEmpty }
        let bid = n.bundleID.lowercased(), an = appName.lowercased()
        if excluded.contains(where: { bid.contains($0) || an.contains($0) }) { return }

        var parts = [n.subtitle, n.body].filter { !$0.isEmpty }
        parts.append(appName)
        touchBar.show(Banner(kind: .notification,
                             icon: appURL.map { NSWorkspace.shared.icon(forFile: $0.path) },
                             title: n.title.isEmpty ? appName : n.title,
                             detail: parts.joined(separator: " · "),
                             duration: cfg.displaySeconds,
                             sound: cfg.playSound ? "Pop" : nil,
                             bundleID: appURL != nil ? n.bundleID : nil))
    }

    func testNotification() {
        guard sync.isPro else { needPro("Pesan di Touch Bar"); return }
        handle(MirroredNotification(bundleID: "com.apple.MobileSMS", title: "Budi",
                                    subtitle: "", body: "Bro, jadi meeting jam 4 sore?"))
    }

    // MARK: Menu bar & Control Strip

    func refreshTray() {
        let title: String
        let symbol: String
        if focus.running {
            symbol = "timer"; title = focus.timeText
        } else if let w = PengaturWaktu.shared.teksBar() {
            symbol = w.simbol; title = w.teks
        } else if let np = scheduler.nextPrayer(), np.date.timeIntervalSinceNow < 90 * 60 {
            symbol = "moon.stars"; title = "\(np.name) \(Scheduler.countdown(to: np.date))"
        } else if let next = scheduler.nextItem() {
            symbol = next.symbol; title = hhmm.string(from: next.date)
        } else {
            symbol = "alarm"; title = ""
        }
        touchBar.setTray(symbol: symbol, title: title)
        if let b = statusItem.button {
            if b.title != title { b.title = title.isEmpty ? "" : " " + title }
            let img = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            img?.isTemplate = true
            b.image = img
            b.imagePosition = .imageLeading
        }
    }

    func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let p = Bundle.main.path(forResource: "MenuIcon", ofType: "png"), let img = NSImage(contentsOfFile: p) {
            img.isTemplate = true
            img.size = NSSize(width: 16, height: 18)
            img.accessibilityDescription = "Jagaku"
            statusItem.button?.image = img
        } else {
            statusItem.button?.image = NSImage(systemSymbolName: "checkmark.shield", accessibilityDescription: "Jagaku")
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if let next = scheduler.nextItem() {
            let it = NSMenuItem(title: "Berikutnya: \(hhmm.string(from: next.date))  \(next.emoji) \(next.title)",
                                action: nil, keyEquivalent: "")
            it.isEnabled = false
            menu.addItem(it)
            menu.addItem(.separator())
        }
        add(menu, "Buka \(JagaInfo.appName)", #selector(openMain), key: "o")
        add(menu, "Bicara ke Asisten (\(VoiceHotKey.label))", #selector(talkToAssistant))
        add(menu, "Asisten Suara…", #selector(openVoice))
        add(menu, "Menu Touch Bar", #selector(showHub))
        add(menu, "Agenda di Touch Bar", #selector(showAgendaMenu))
        add(menu, "Tes banner pengingat", #selector(testBanner))
        menu.addItem(.separator())
        let syncTitle: String
        if !sync.isLoggedIn { syncTitle = "Akun: belum masuk…" }
        else if !sync.isOnline { syncTitle = "Sinkron: offline (\(sync.pendingCount) menunggu)" }
        else { syncTitle = "Sinkron: aktif ✓" }
        add(menu, syncTitle, #selector(openAccount))
        switch watcher.status {
        case .ok: add(menu, "Pesan: tersambung ✓", nil)
        case .off: add(menu, "Pesan: nonaktif", nil)
        case .noAccess: add(menu, "Pesan: butuh Akses Disk Penuh…", #selector(openFDA))
        }
        menu.addItem(.separator())
        add(menu, "Keluar", #selector(quit), key: "q")
    }

    private func add(_ menu: NSMenu, _ title: String, _ action: Selector?, key: String = "") {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        item.isEnabled = action != nil
        menu.addItem(item)
    }

    @objc func openMain() { router.page = nil; showMainWindow() }
    @objc func openAccount() { router.page = .account; showMainWindow() }
    @objc func openSettings() { router.page = .settings; showMainWindow() }
    @objc func showHub() { touchBar.showMode(.hub) }
    @objc func showAgendaMenu() { touchBar.showMode(.agenda) }
    @objc func openFDA() { openURL("x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") }
    @objc func quit() { NSApp.terminate(nil) }

    @objc func testBanner() {
        let r = Reminder(hour: 0, minute: 0, emoji: "", title: "Meeting tim",
                         message: "Jam 16:00 di ruang depan", note: "Bawa laporan mingguan")
        fire(r.agendaItem(on: Date()))
    }

    // MARK: Jendela utama

    func showMainWindow() {
        WebCenter.shared.sync = sync
        if mainWindow == nil {
            let root = MainView(router: router, store: store, sync: sync, watcher: watcher,
                                tasbih: tasbih, focus: focus, actions: actions)
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1060, height: 700),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable],
                             backing: .buffered, defer: false)
            w.contentViewController = NSHostingController(rootView: root)
            w.title = JagaInfo.appName
            w.isReleasedWhenClosed = false
            w.setContentSize(NSSize(width: 1060, height: 700))
            w.center()
            w.setFrameAutosaveName("JagaPengingatMain")
            mainWindow = w
            w.backgroundColor = NSColor(red: 0.01, green: 0.025, blue: 0.045, alpha: 1)   // terlihat di belakang layar yang sedang digenggam
            GeserLayar.jendela = w; GeserLayar.router = router; PusatTangan.shared.hangatkan()
        }
        NSApp.activate(ignoringOtherApps: true)
        if mainWindow?.isMiniaturized == true { mainWindow?.deminiaturize(nil) }
        mainWindow?.makeKeyAndOrderFront(nil)
        mainWindow?.orderFrontRegardless()   // tetap ke depan walau aplikasi lain sedang aktif
    }

    /// Menu aplikasi (ikut dipakai juga untuk ⌘C / ⌘V di kolom teks)
    func setupMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Tentang \(JagaInfo.appName)",
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let pref = NSMenuItem(title: "Pengaturan…", action: #selector(openSettings), keyEquivalent: ",")
        pref.target = self
        appMenu.addItem(pref)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Sembunyikan \(JagaInfo.appName)", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Keluar dari \(JagaInfo.appName)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let editItem = NSMenuItem()
        main.addItem(editItem)
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit

        let winItem = NSMenuItem()
        main.addItem(winItem)
        let win = NSMenu(title: "Window")
        win.addItem(withTitle: "Minimalkan", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        win.addItem(withTitle: "Tutup", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        winItem.submenu = win

        NSApp.mainMenu = main
        NSApp.windowsMenu = win
    }
}

// Dipanggil asisten untuk membaca buku di rak: jawab lalu selesai, tanpa membuka jendela apa pun.
if let i = CommandLine.arguments.firstIndex(of: "--kitab") {
    print(Kitab.terminal(Array(CommandLine.arguments.dropFirst(i + 1)))); exit(0)
}

// Hanya satu Jagaku yang boleh berjalan: dua salinan berarti dua bola, dua pendengar, dan alarm ganda.
if let id = Bundle.main.bundleIdentifier {
    let resmi = { (u: URL?) -> Bool in u?.path.hasPrefix("/Applications/") ?? false }
    for x in NSRunningApplication.runningApplications(withBundleIdentifier: id) where x.processIdentifier != ProcessInfo.processInfo.processIdentifier && !x.isTerminated {
        // yang terpasang di /Applications selalu menang; salinan lain cukup memunculkannya lalu berhenti
        if resmi(x.bundleURL), !resmi(Bundle.main.bundleURL) { x.activate(options: [.activateIgnoringOtherApps]); exit(0) }
        if !x.terminate() { x.forceTerminate() }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
