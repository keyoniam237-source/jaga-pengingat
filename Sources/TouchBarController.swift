import AppKit

struct Banner {
    enum Kind { case alarm, prayer, notification, info, school }
    var kind: Kind
    var emoji: String = ""
    var icon: NSImage? = nil
    var title: String
    var detail: String
    var duration: TimeInterval
    var sound: String? = nil
    var loopSound: Bool = false
    /// rekaman suara pengingat; menggantikan bunyi yang diulang-ulang
    var suara: [String] = []
    var bundleID: String? = nil
    var symbol: String? = nil
    /// maskot Mr Jaga: "pr" | "ujian" | "selesai"
    var mascot: String? = nil
    /// halaman yang dibuka tombol "Buka", mis. "sunnah:bangun"
    var tujuan: String? = nil
    /// misi yang dicentang tombol "Sudah"
    var misi: String? = nil

    var mascotImage: NSImage? { mascot.flatMap { NSImage(named: "maskot-\($0)") } }

    var symbolName: String {
        if let s = symbol { return s }
        switch kind {
        case .alarm: return "alarm"
        case .prayer: return "moon.stars"
        case .notification: return "bubble.left"
        case .info: return "sparkles"
        case .school: return "book"
        }
    }
}

enum Sym {
    static func image(_ name: String, size: CGFloat = 14, weight: NSFont.Weight = .medium) -> NSImage? {
        guard let img = NSImage(systemSymbolName: name, accessibilityDescription: nil) else { return nil }
        return img.withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: size, weight: weight))
    }
}

// MARK: - DFRFoundation (privat, dimuat saat runtime)

private typealias DFRPresenceFn = @convention(c) (CFString, Bool) -> Void
private typealias DFRCloseBoxFn = @convention(c) (Bool) -> Void

private enum DFR {
    static let handle = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW)

    static func setControlStripPresence(_ id: NSTouchBarItem.Identifier, _ on: Bool) {
        guard let h = handle, let sym = dlsym(h, "DFRElementSetControlStripPresenceForIdentifier") else { return }
        unsafeBitCast(sym, to: DFRPresenceFn.self)(id.rawValue as CFString, on)
    }

    static func showCloseBox(_ on: Bool) {
        guard let h = handle, let sym = dlsym(h, "DFRSystemModalShowsCloseBoxWhenFrontMost") else { return }
        unsafeBitCast(sym, to: DFRCloseBoxFn.self)(on)
    }
}

// MARK: - Controller

final class TouchBarController: NSObject, NSTouchBarDelegate {
    enum Mode { case none, banner, hub, agenda, school, todo, tasbih, focus }

    static let trayID = NSTouchBarItem.Identifier("id.jaga.touchbar.tray")
    static let contentID = NSTouchBarItem.Identifier("id.jaga.touchbar.content")

    // Diisi oleh AppDelegate
    var bannerWidth: CGFloat = 860
    var agendaProvider: (() -> [AgendaItem])?
    var todoProvider: (() -> [TodoItem])?
    var onTodoToggle: ((UUID) -> Void)?
    var nextPrayerProvider: (() -> (name: String, date: Date)?)?
    var onAgendaTap: ((AgendaItem) -> Void)?
    var onBannerShow: ((Banner) -> Void)?
    var onBannerHide: (() -> Void)?
    var isPro: () -> Bool = { false }
    var onNeedPro: ((String) -> Void)?
    var focusMinutes: () -> Int = { 25 }
    var breakMinutes: () -> Int = { 5 }
    weak var tasbih: TasbihModel?
    weak var focus: FocusTimer?

    private(set) var mode: Mode = .none
    private var trayButton: NSButton?
    private var activeBar: NSTouchBar?
    private var currentBanner: Banner?
    private var queue: [Banner] = []
    private var resumeMode: Mode?
    private var autoClose: DispatchWorkItem?
    private var bannerTimer: DispatchWorkItem?
    private var sound: NSSound?
    private var suara: PutarSuara?
    private var agendaCache: [AgendaItem] = []
    private var todoCache: [TodoItem] = []

    // elemen yang diperbarui tanpa membangun ulang
    private weak var tasbihButton: NSButton?
    private weak var tasbihTodayLabel: NSTextField?
    private weak var focusLabel: NSTextField?
    private weak var focusPauseButton: NSButton?

    private let timeFmt: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f
    }()

    func setup() {
        let button = NSButton(title: "", target: self, action: #selector(trayTapped))
        button.image = Sym.image("alarm")
        button.imagePosition = .imageLeading
        button.contentTintColor = Neon.cyan
        let item = NSCustomTouchBarItem(identifier: Self.trayID)
        item.view = button
        trayButton = button
        NSTouchBarItem.addSystemTrayItem(item)
        DFR.setControlStripPresence(Self.trayID, true)
        DFR.showCloseBox(false)
    }

    func setTray(symbol: String, title: String) {
        if trayButton?.title != title { trayButton?.title = title }
        trayButton?.image = Sym.image(symbol)
        trayButton?.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
    }

    // MARK: Banner

    func show(_ banner: Banner) {
        if currentBanner != nil {
            if banner.kind == .notification && queue.count >= 10 { return }
            queue.append(banner)
            return
        }
        present(banner)
    }

    private func present(_ banner: Banner) {
        if mode == .tasbih || mode == .focus { resumeMode = mode }
        currentBanner = banner
        openBar(.banner)

        var duration = banner.duration
        if SuaraPengingat.nyala, !banner.suara.isEmpty, let s = PutarSuara(banner.suara) {
            duration = max(duration, s.lama + 3); suara = s; s.mulai()
        } else if let s = makeSound(banner) {
            s.loops = banner.loopSound
            let bunyi = s.play()
            sound = s
            if banner.kind == .prayer && (banner.sound ?? "").hasPrefix("/") { Azan.catat(banner.title, bunyi ? "berbunyi" : "gagal diputar") }
            if banner.kind == .prayer && !banner.loopSound { duration = max(duration, s.duration + 2) }
        }
        onBannerShow?(banner)

        let work = DispatchWorkItem { [weak self] in self?.finishCurrent() }
        bannerTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }

    private func makeSound(_ b: Banner) -> NSSound? {
        guard let name = b.sound, !name.isEmpty else { return nil }
        if name.hasPrefix("/") {
            if let f = Azan.berkas(name), let s = NSSound(contentsOfFile: f, byReference: false) { return s }
            // Berkas azan tidak ada / tidak terbaca di Mac ini: jangan diam, pakai bunyi bawaan.
            Azan.catat(b.title, "file azan tidak bisa dibuka di Mac ini, pilih ulang filenya")
            return NSSound(named: "Glass")
        }
        return NSSound(named: NSSound.Name(name)) ?? NSSound(named: "Glass")
    }

    @objc func dismissTapped() { finishCurrent() }
    /// Alarm atau azan sedang berbunyi
    var sedangBunyi: Bool { (currentBanner?.kind == .alarm || currentBanner?.kind == .prayer || currentBanner?.kind == .school) && (sound?.isPlaying == true || suara?.jalan == true) }
    /// Banner timer yang sedang tampil
    var tampilTimer: Bool { currentBanner?.symbol == "timer" && currentBanner?.kind == .alarm }

    @objc func openAppTapped() {
        if let id = currentBanner?.bundleID,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
        finishCurrent()
    }

    private func finishCurrent() {
        guard currentBanner != nil else { return }
        bannerTimer?.cancel()
        bannerTimer = nil
        suara?.berhenti(); suara = nil
        sound?.stop()
        sound = nil
        currentBanner = nil
        onBannerHide?()
        closeBar()

        if !queue.isEmpty {
            let next = queue.removeFirst()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                guard let self = self else { return }
                if self.currentBanner == nil { self.present(next) } else { self.queue.insert(next, at: 0) }
            }
        } else if let r = resumeMode {
            resumeMode = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                guard let self = self, self.currentBanner == nil, self.mode == .none else { return }
                self.showMode(r)
            }
        }
    }

    // MARK: Membuka & menutup Touch Bar

    private func openBar(_ m: Mode) {
        autoClose?.cancel()
        if let bar = activeBar { NSTouchBar.dismissSystemModalTouchBar(bar) }
        mode = m
        let bar = NSTouchBar()
        bar.delegate = self
        bar.defaultItemIdentifiers = [Self.contentID]
        activeBar = bar
        NSTouchBar.presentSystemModalTouchBar(bar, placement: 1, systemTrayItemIdentifier: Self.trayID)
    }

    private func closeBar() {
        autoClose?.cancel()
        if let bar = activeBar { NSTouchBar.dismissSystemModalTouchBar(bar) }
        activeBar = nil
        mode = .none
    }

    private func scheduleAutoClose(_ seconds: TimeInterval) {
        autoClose?.cancel()
        let expected = mode
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.mode == expected, self.currentBanner == nil else { return }
            self.closeBar()
        }
        autoClose = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    func showMode(_ m: Mode) {
        guard currentBanner == nil else { resumeMode = m; return }
        switch m {
        case .none, .banner:
            closeBar()
            return
        case .tasbih, .focus:
            guard isPro() else { onNeedPro?(m == .tasbih ? "Tasbih di Touch Bar" : "Timer fokus"); return }
        default:
            break
        }
        openBar(m)
        switch m {
        case .hub, .agenda, .school, .todo: scheduleAutoClose(25)
        case .tasbih: scheduleAutoClose(180)
        case .focus: if focus?.running != true { scheduleAutoClose(40) }
        default: break
        }
    }

    @objc func trayTapped() {
        if currentBanner != nil { finishCurrent(); return }
        if mode == .none { showMode(.hub) } else { closeBar() }
    }

    @objc private func closeTapped() { closeBar() }
    @objc private func hubAgenda() { showMode(.agenda) }
    @objc private func hubTodo() { showMode(.todo) }
    @objc private func hubSchool() { showMode(.school) }
    @objc private func hubTasbih() { showMode(.tasbih) }
    @objc private func hubFocus() { showMode(.focus) }

    // MARK: Pembaruan langsung (tasbih / fokus)

    func refreshLive() {
        if mode == .tasbih, let t = tasbih {
            tasbihButton?.title = "\(t.label)   \(t.countText)"
            tasbihTodayLabel?.stringValue = "Hari ini: \(t.today)"
            scheduleAutoClose(180)
        }
        if mode == .focus, let f = focus, f.running {
            focusLabel?.stringValue = "\(f.modeLabel) · \(f.timeText)  \(Self.bar(f.progress))"
            focusPauseButton?.title = f.paused ? "Lanjut" : "Jeda"
            focusPauseButton?.image = Sym.image(f.paused ? "play" : "pause")
        }
    }

    func focusStateChanged() {
        if mode == .focus { showMode(.focus) }
    }

    private static func bar(_ p: Double) -> String {
        let n = 12
        let filled = Int((p * Double(n)).rounded())
        return String(repeating: "▓", count: filled) + String(repeating: "░", count: max(0, n - filled))
    }

    // MARK: Aksi tasbih & fokus

    @objc private func tasbihTap() { tasbih?.tap() }
    @objc private func tasbihReset() { tasbih?.reset() }
    @objc private func focusStart() { focus?.start(.focus, minutes: focusMinutes()) }
    @objc private func breakStart() { focus?.start(.rest, minutes: breakMinutes()) }
    @objc private func focusPause() { focus?.togglePause() }
    @objc private func focusStop() { focus?.stop() }

    @objc private func agendaTapped(_ sender: NSButton) {
        guard sender.tag >= 0 && sender.tag < agendaCache.count else { return }
        onAgendaTap?(agendaCache[sender.tag])
    }

    @objc private func todoTapped(_ sender: NSButton) {
        guard sender.tag >= 0 && sender.tag < todoCache.count else { return }
        let id = todoCache[sender.tag].id
        onTodoToggle?(id)
        todoCache = todoProvider?() ?? []
        if let t = todoCache.first(where: { $0.id == id }) {
            sender.title = t.title
            let d = t.isDone(today: Store.todayKey)
            sender.image = Sym.image(d ? "checkmark.square" : "square")
            sender.contentTintColor = d ? Neon.green : .white
            sender.bezelColor = d ? NSColor(white: 0.2, alpha: 1) : nil
        }
        scheduleAutoClose(25)
    }



    // MARK: NSTouchBarDelegate

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard identifier == Self.contentID else { return nil }
        let item = NSCustomTouchBarItem(identifier: identifier)
        switch mode {
        case .banner:
            guard let b = currentBanner else { return nil }
            item.view = BannerView(banner: b, width: bannerWidth, target: self)
        case .hub: item.view = makeHub()
        case .agenda: item.view = makeAgenda(school: false)
        case .school: item.view = makeAgenda(school: true)
        case .todo: item.view = makeTodo()
        case .tasbih: item.view = makeTasbih()
        case .focus: item.view = makeFocus()
        case .none: return nil
        }
        return item
    }

    // MARK: Pembuat tampilan

    private func label(_ s: String, bold: Bool = false, color: NSColor = .white) -> NSTextField {
        let l = NSTextField(labelWithString: s)
        l.font = bold ? .boldSystemFont(ofSize: 13) : .systemFont(ofSize: 13)
        l.textColor = color
        if color != .white && color != .secondaryLabelColor { l.shadow = Neon.glow(color, 5) }
        l.lineBreakMode = .byTruncatingTail
        return l
    }

    private func button(_ title: String, _ action: Selector, color: NSColor? = nil,
                        symbol: String? = nil, tint: NSColor? = nil) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        if let c = color { b.bezelColor = c }
        if let s = symbol {
            b.image = Sym.image(s)
            b.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
            b.contentTintColor = tint ?? .white
        }
        return b
    }

    private func icon(_ name: String, _ color: NSColor, size: CGFloat = 15) -> NSImageView {
        let v = NSImageView()
        v.image = Sym.image(name, size: size)
        v.contentTintColor = color
        v.shadow = Neon.glow(color, 5)
        return v
    }

    /// Baris tetap selebar bannerWidth: konten di kiri, tombol tutup di kanan
    private func row(_ views: [NSView], trailing: [NSView]? = nil) -> NSView {
        let container = NSView(frame: NSRect(x: 0, y: 0, width: bannerWidth, height: 30))
        let left = NSStackView(views: views)
        left.orientation = .horizontal
        left.spacing = 8
        left.alignment = .centerY
        let right = NSStackView(views: trailing ?? [button("", #selector(closeTapped), symbol: "xmark")])
        right.spacing = 6
        for v in [left, right] { v.translatesAutoresizingMaskIntoConstraints = false; container.addSubview(v) }
        NSLayoutConstraint.activate([
            container.widthAnchor.constraint(equalToConstant: bannerWidth),
            container.heightAnchor.constraint(equalToConstant: 30),
            left.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4),
            left.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            left.trailingAnchor.constraint(lessThanOrEqualTo: right.leadingAnchor, constant: -8),
            right.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -4),
            right.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])
        return container
    }

    private func makeHub() -> NSView {
        let todos = todoProvider?() ?? []
        let open = todos.filter { !$0.isDone(today: Store.todayKey) }.count
        var views: [NSView] = [
            button("Agenda", #selector(hubAgenda), symbol: "list.bullet", tint: Neon.cyan),
            button(open > 0 ? "To-do (\(open))" : "To-do", #selector(hubTodo), symbol: "checklist", tint: Neon.green),
            button("Sekolah", #selector(hubSchool), symbol: "backpack", tint: Neon.cyan),
            button("Tasbih", #selector(hubTasbih), symbol: "circle.grid.cross", tint: Neon.purpleLight),
            button(focus?.running == true ? focus!.timeText : "Fokus", #selector(hubFocus), symbol: "timer", tint: Neon.pink),
        ]
        if let np = nextPrayerProvider?() {
            views.append(icon("moon.stars", Neon.gold))
            views.append(label("\(np.name) \(timeFmt.string(from: np.date)) · \(Scheduler.countdown(to: np.date)) lagi",
                               color: Neon.gold))
        }
        return row(views)
    }

    private func makeAgenda(school: Bool) -> NSView {
        let all = agendaProvider?() ?? []
        let items = school ? all.filter { $0.kind == .school } : all
        agendaCache = items
        let now = Date()

        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.spacing = 6
        stack.alignment = .centerY
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 4, bottom: 0, right: 4)
        stack.addArrangedSubview(icon(school ? "backpack" : "list.bullet", Neon.cyan))
        stack.addArrangedSubview(label(school ? "Sekolah" : "Hari ini", bold: true, color: Neon.cyan))
        if items.isEmpty {
            stack.addArrangedSubview(label(school ? "Tidak ada pelajaran hari ini" : "Belum ada jadwal", color: .secondaryLabelColor))
        }

        let nextIndex = items.firstIndex { $0.date > now }
        var nextButton: NSButton?
        for (i, it) in items.enumerated() {
            let b = button("\(timeFmt.string(from: it.date))  \(it.title)", #selector(agendaTapped(_:)),
                           symbol: it.symbol, tint: it.kind == .prayer ? Neon.gold : it.kind == .school ? Neon.cyan : Neon.pink)
            b.tag = i
            if it.date <= now {
                b.bezelColor = NSColor(white: 0.18, alpha: 1)
            } else if i == nextIndex {
                b.bezelColor = Neon.purple
                nextButton = b
            }
            stack.addArrangedSubview(b)
        }
        return scrollRow(stack, focus: nextButton)
    }

    private func makeTodo() -> NSView {
        let todos = todoProvider?() ?? []
        todoCache = todos
        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.spacing = 6
        stack.alignment = .centerY
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 4, bottom: 0, right: 4)
        stack.addArrangedSubview(icon("checklist", Neon.green))
        stack.addArrangedSubview(label("To-do", bold: true, color: Neon.green))
        if todos.isEmpty { stack.addArrangedSubview(label("Belum ada to-do — tambahkan di aplikasi", color: .secondaryLabelColor)) }
        for (i, t) in todos.enumerated() {
            let d = t.isDone(today: Store.todayKey)
            let b = button(t.title, #selector(todoTapped(_:)), symbol: d ? "checkmark.square" : "square",
                           tint: d ? Neon.green : .white)
            b.tag = i
            if d { b.bezelColor = NSColor(white: 0.2, alpha: 1) }
            stack.addArrangedSubview(b)
        }
        return scrollRow(stack, focus: nil)
    }

    private func scrollRow(_ stack: NSStackView, focus target: NSButton?) -> NSView {
        let width = bannerWidth - 44
        stack.layoutSubtreeIfNeeded()
        let size = stack.fittingSize
        stack.frame = NSRect(x: 0, y: 0, width: max(size.width, width), height: 30)

        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: width, height: 30))
        scroll.drawsBackground = false
        scroll.hasHorizontalScroller = false
        scroll.hasVerticalScroller = false
        scroll.documentView = stack
        scroll.widthAnchor.constraint(equalToConstant: width).isActive = true
        scroll.heightAnchor.constraint(equalToConstant: 30).isActive = true
        if let t = target {
            stack.layoutSubtreeIfNeeded()
            scroll.contentView.scroll(to: NSPoint(x: max(0, t.frame.minX - 140), y: 0))
        }
        return row([scroll])
    }

    private func makeTasbih() -> NSView {
        guard let t = tasbih else { return row([label("Tasbih tidak tersedia")]) }
        let big = button("\(t.label)   \(t.countText)", #selector(tasbihTap), color: Neon.purple)
        big.font = .boldSystemFont(ofSize: 15)
        big.widthAnchor.constraint(equalToConstant: 380).isActive = true
        tasbihButton = big
        let today = label("Hari ini: \(t.today)", color: NSColor.white.withAlphaComponent(0.8))
        tasbihTodayLabel = today
        return row([icon("circle.grid.cross", Neon.purpleLight, size: 16), big, today],
                   trailing: [button("Ulang", #selector(tasbihReset), symbol: "arrow.counterclockwise"),
                              button("Selesai", #selector(closeTapped), symbol: "checkmark")])
    }

    private func makeFocus() -> NSView {
        guard let f = focus else { return row([label("Fokus tidak tersedia")]) }
        if f.running {
            let l = label("\(f.modeLabel) · \(f.timeText)  \(Self.bar(f.progress))", bold: true)
            l.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
            focusLabel = l
            let pause = button(f.paused ? "Lanjut" : "Jeda", #selector(focusPause), symbol: f.paused ? "play" : "pause")
            focusPauseButton = pause
            return row([icon("timer", Neon.pink), l],
                       trailing: [pause, button("Stop", #selector(focusStop), symbol: "stop"),
                                  button("", #selector(closeTapped), symbol: "xmark")])
        }
        return row([
            icon("timer", Neon.pink),
            label("Timer fokus", bold: true, color: Neon.pink),
            button("Fokus \(focusMinutes()) menit", #selector(focusStart), color: Neon.purple, symbol: "play"),
            button("Istirahat \(breakMinutes()) menit", #selector(breakStart), symbol: "cup.and.saucer", tint: Neon.cyan),
            label("Sesi hari ini: \(f.sessionsToday)", color: NSColor.white.withAlphaComponent(0.8)),
        ])
    }
}

// MARK: - Banner View (gradasi)

final class BannerView: NSView {
    private let gradient = CAGradientLayer()

    init(banner: Banner, width: CGFloat, target: TouchBarController) {
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 30))
        let palette = Self.palette(for: banner.kind)
        gradient.colors = palette.bg.map { $0.cgColor }
        gradient.startPoint = CGPoint(x: 0, y: 0.5)
        gradient.endPoint = CGPoint(x: 1, y: 0.5)
        gradient.cornerRadius = 6
        wantsLayer = true

        let iconView: NSView
        if let m = banner.mascotImage {
            let iv = NSImageView(image: m)
            iv.imageScaling = .scaleProportionallyUpOrDown
            iv.translatesAutoresizingMaskIntoConstraints = false
            iv.widthAnchor.constraint(equalToConstant: 28).isActive = true
            iv.heightAnchor.constraint(equalToConstant: 28).isActive = true
            iconView = iv
        } else if let icon = banner.icon {
            let iv = NSImageView(image: icon)
            iv.imageScaling = .scaleProportionallyUpOrDown
            iv.translatesAutoresizingMaskIntoConstraints = false
            iv.widthAnchor.constraint(equalToConstant: 22).isActive = true
            iv.heightAnchor.constraint(equalToConstant: 22).isActive = true
            iconView = iv
        } else {
            let iv = NSImageView()
            iv.image = Sym.image(banner.symbolName, size: 17, weight: .semibold)
            iv.contentTintColor = palette.title
            iv.shadow = Neon.glow(palette.title, 8)
            iconView = iv
        }

        let title = NSTextField(labelWithString: banner.title)
        title.font = .boldSystemFont(ofSize: 15)
        title.textColor = palette.title
        title.shadow = Neon.glow(palette.title, 7)
        title.lineBreakMode = .byTruncatingTail
        title.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(700), for: .horizontal)

        let detail = NSTextField(labelWithString: banner.detail)
        detail.font = .systemFont(ofSize: 12, weight: .semibold)
        detail.textColor = NSColor.white.withAlphaComponent(0.93)
        detail.lineBreakMode = .byTruncatingTail
        detail.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(200), for: .horizontal)

        let content = NSStackView(views: [iconView, title, detail])
        content.orientation = .horizontal
        content.spacing = 10
        content.alignment = .centerY
        content.translatesAutoresizingMaskIntoConstraints = false

        var buttons: [NSView] = []
        if banner.bundleID != nil {
            buttons.append(NSButton(title: "Buka", target: target, action: #selector(TouchBarController.openAppTapped)))
        }
        let ok = NSButton(title: banner.kind == .notification ? "Tutup" : "Oke",
                          target: target, action: #selector(TouchBarController.dismissTapped))
        ok.bezelColor = NSColor.white.withAlphaComponent(0.18)
        buttons.append(ok)
        let btnStack = NSStackView(views: buttons)
        btnStack.spacing = 6
        btnStack.translatesAutoresizingMaskIntoConstraints = false
        btnStack.setContentCompressionResistancePriority(.required, for: .horizontal)

        addSubview(content)
        addSubview(btnStack)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: width),
            heightAnchor.constraint(equalToConstant: 30),
            btnStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            btnStack.centerYAnchor.constraint(equalTo: centerYAnchor),
            content.centerYAnchor.constraint(equalTo: centerYAnchor),
            content.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 10),
            content.trailingAnchor.constraint(lessThanOrEqualTo: btnStack.leadingAnchor, constant: -10),
        ])
        let center = content.centerXAnchor.constraint(equalTo: centerXAnchor)
        center.priority = .defaultLow
        center.isActive = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) tidak dipakai") }

    override func makeBackingLayer() -> CALayer { gradient }

    static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
        NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: 1)
    }

    /// Latar tenang + judul warna lembut (gaya natural & profesional)
    static func palette(for kind: Banner.Kind) -> (bg: [NSColor], title: NSColor) {
        switch kind {
        case .prayer:
            return ([rgb(28, 46, 84), rgb(36, 60, 104)], Neon.gold)
        case .alarm:
            return ([rgb(58, 48, 44), rgb(74, 58, 50)], Neon.pink)
        case .notification:
            return ([rgb(38, 44, 56), rgb(48, 56, 72)], .white)
        case .info:
            return ([rgb(30, 40, 60), rgb(40, 52, 78)], Neon.cyan)
        case .school:
            return ([rgb(24, 58, 60), rgb(30, 72, 76)], Neon.green)
        }
    }
}

/// Warna aksen (nama lama dipertahankan); kini lembut & tanpa efek cahaya
enum Neon {
    static let pink = NSColor(srgbRed: 0.95, green: 0.62, blue: 0.55, alpha: 1)     // bata muda
    static let cyan = NSColor(srgbRed: 0.62, green: 0.78, blue: 0.95, alpha: 1)     // biru muda
    static let purple = NSColor(srgbRed: 0.24, green: 0.36, blue: 0.62, alpha: 1)   // navy (latar tombol)
    static let purpleLight = NSColor(srgbRed: 0.78, green: 0.82, blue: 0.92, alpha: 1)
    static let gold = NSColor(srgbRed: 0.95, green: 0.80, blue: 0.45, alpha: 1)
    static let green = NSColor(srgbRed: 0.60, green: 0.86, blue: 0.70, alpha: 1)

    static func glow(_ c: NSColor, _ radius: CGFloat = 6) -> NSShadow? { nil }
}
