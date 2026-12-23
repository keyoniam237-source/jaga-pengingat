import AppKit
import SwiftUI

// MARK: - Widget desktop Jagaku
// Jendela kecil yang menempel di desktop (di bawah semua jendela, di atas wallpaper),
// tampil di semua Space, bisa digeser, klik untuk membuka Jagaku, klik kanan untuk menu.

final class DeskWidgetPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Lapisan transparan di atas isi widget: menangani geser, klik, dan klik kanan.
final class DeskDragView: NSView {
    var onClick: (() -> Void)?
    var onMoved: (() -> Void)?
    var menuProvider: (() -> NSMenu)?
    private var start = NSPoint.zero
    private var origin = NSPoint.zero
    private var dragged = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        start = NSEvent.mouseLocation
        origin = window?.frame.origin ?? .zero
        dragged = false
    }
    override func mouseDragged(with event: NSEvent) {
        let p = NSEvent.mouseLocation
        let dx = p.x - start.x, dy = p.y - start.y
        if !dragged && abs(dx) + abs(dy) < 3 { return }
        dragged = true
        window?.setFrameOrigin(NSPoint(x: origin.x + dx, y: origin.y + dy))
    }
    override func mouseUp(with event: NSEvent) {
        if dragged { onMoved?() } else { onClick?() }
    }
    override func menu(for event: NSEvent) -> NSMenu? { menuProvider?() }
}

private final class BlockMenuItem: NSMenuItem {
    private let block: () -> Void
    init(_ title: String, checked: Bool = false, _ block: @escaping () -> Void) {
        self.block = block
        super.init(title: title, action: #selector(run), keyEquivalent: "")
        target = self
        state = checked ? .on : .off
    }
    required init(coder: NSCoder) { fatalError() }
    @objc private func run() { block() }
}

// MARK: - Pilihan warna & ukuran

enum WidgetTheme: String, CaseIterable {
    case auto, jaga, hijau, ungu, bata, kaca
    var label: String {
        switch self {
        case .auto: return "Otomatis (ikut waktu sholat)"
        case .jaga: return "Biru JAGA"
        case .hijau: return "Hijau"
        case .ungu: return "Ungu"
        case .bata: return "Merah bata"
        case .kaca: return "Kaca (transparan)"
        }
    }
}

struct WidgetSizes {
    let label: String
    let value: Double
    static let all = [WidgetSizes(label: "Kecil", value: 0.85), WidgetSizes(label: "Sedang", value: 1.0),
                      WidgetSizes(label: "Besar", value: 1.25), WidgetSizes(label: "Sangat besar", value: 1.5)]
}

private func rgb(_ v: Int) -> Color {
    let r = Double((v >> 16) & 0xff) / 255.0
    let g = Double((v >> 8) & 0xff) / 255.0
    let b = Double(v & 0xff) / 255.0
    return Color(red: r, green: g, blue: b)
}

struct WidgetPalette {
    let top: Color
    let bottom: Color
    let glow: Color
    let accent: Color
    let glass: Bool
    let symbol: String
    let period: String
}

/// Bagian hari menurut waktu sholat: 0 = sebelum Subuh ... 5 = setelah Isya
private func dayPeriod(_ p: PrayerSettings, _ now: Date) -> Int {
    let t = PrayerCalculator(settings: p).times(for: now).filter { $0.0 != .terbit }
    return t.filter { $0.1 <= now }.count
}

private func pal(_ top: Int, _ bottom: Int, _ glow: Int, _ accent: Int, _ sym: String, _ name: String) -> WidgetPalette {
    WidgetPalette(top: rgb(top), bottom: rgb(bottom), glow: rgb(glow), accent: rgb(accent), glass: false, symbol: sym, period: name)
}

func widgetPalette(theme: String, prayer: PrayerSettings, now: Date) -> WidgetPalette {
    let period = dayPeriod(prayer, now)
    let sym: String
    let name: String
    switch period {
    case 1: sym = "sunrise.fill"; name = "Pagi"
    case 2: sym = "sun.max.fill"; name = "Siang"
    case 3: sym = "sun.haze.fill"; name = "Sore"
    case 4: sym = "sunset.fill"; name = "Senja"
    default: sym = "moon.stars.fill"; name = "Malam"
    }
    switch WidgetTheme(rawValue: theme) ?? .auto {
    case .jaga: return pal(0x1f3a6b, 0x2c5ea3, 0x6fa8ff, 0xf5c96a, sym, name)
    case .hijau: return pal(0x0f3d2a, 0x2e7d50, 0x7fe0a8, 0xf5c96a, sym, name)
    case .ungu: return pal(0x2a1f55, 0x7a4f8a, 0xc59bff, 0xf5c96a, sym, name)
    case .bata: return pal(0x5a2016, 0xb5513c, 0xffb08a, 0xffe08a, sym, name)
    case .kaca:
        return WidgetPalette(top: .clear, bottom: .clear, glow: .white, accent: rgb(0xf5c96a), glass: true, symbol: sym, period: name)
    case .auto:
        switch period {
        case 1: return pal(0x2b4a9c, 0x5fa8e0, 0xffc98a, 0xffe08a, sym, name)
        case 2: return pal(0x1667c4, 0x38a5e6, 0xfff1a8, 0xffe08a, sym, name)
        case 3: return pal(0x1d5f7a, 0xc98a3a, 0xffd27a, 0xffe08a, sym, name)
        case 4: return pal(0x7a2f6b, 0xe0703f, 0xffb07a, 0xffe08a, sym, name)
        default: return pal(0x0d1636, 0x2a2f6b, 0x7c8cff, 0xf5c96a, sym, name)
        }
    }
}

/// Latar berwarna dengan cahaya lembut yang bergerak perlahan
struct WidgetBackground: View {
    let pal: WidgetPalette
    let animate: Bool
    @State private var phase = false

    var body: some View {
        GeometryReader { g in
            ZStack {
                if pal.glass {
                    Color.black.opacity(0.22)
                } else {
                    LinearGradient(colors: [pal.top, pal.bottom],
                                   startPoint: phase ? .topLeading : .top,
                                   endPoint: phase ? .bottomTrailing : .bottom)
                    Circle()
                        .fill(RadialGradient(colors: [pal.glow.opacity(0.5), pal.glow.opacity(0)],
                                             center: .center, startRadius: 0, endRadius: g.size.height * 0.6))
                        .frame(width: g.size.height * 1.2, height: g.size.height * 1.2)
                        .offset(x: phase ? g.size.width * 0.32 : -g.size.width * 0.18,
                                y: phase ? -g.size.height * 0.30 : g.size.height * 0.05)
                }
                RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
            }
        }
        .onAppear { startAnimation() }
        .onChange(of: animate) { _ in startAnimation() }
    }

    private func startAnimation() {
        if animate {
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) { phase = true }
        } else {
            withAnimation(.easeOut(duration: 0.6)) { phase = false }
        }
    }
}

/// Ikon yang mengambang pelan
struct FloatingSymbol: View {
    let name: String
    let color: Color
    let size: CGFloat
    let animate: Bool
    @State private var up = false
    var body: some View {
        Image(systemName: name)
            .font(.system(size: size, weight: .semibold))
            .foregroundColor(color)
            .offset(y: up ? -2.5 : 1.5)
            .onAppear { if animate { withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { up = true } } }
    }
}

/// Titik berdenyut (pelajaran sedang berlangsung)
struct PulseDot: View {
    let color: Color
    let animate: Bool
    @State private var on = false
    var body: some View {
        ZStack {
            Circle().fill(color.opacity(0.4)).frame(width: 13, height: 13).scaleEffect(on ? 1.25 : 0.6).opacity(on ? 0 : 1)
            Circle().fill(color).frame(width: 6, height: 6)
        }
        .frame(width: 13, height: 13)
        .onAppear { if animate { withAnimation(.easeOut(duration: 1.4).repeatForever(autoreverses: false)) { on = true } } }
    }
}

/// Maskot yang bergoyang pelan
struct BobbingImage: View {
    let image: NSImage
    let size: CGFloat
    let animate: Bool
    @State private var tilt = false
    var body: some View {
        Image(nsImage: image).resizable().frame(width: size, height: size)
            .rotationEffect(.degrees(tilt ? 4 : -4), anchor: .bottom)
            .offset(y: tilt ? -1.5 : 0.5)
            .onAppear { if animate { withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { tilt = true } } }
    }
}

extension View {
    /// Angka berganti dengan animasi (macOS 13+)
    @ViewBuilder func numericChange<V: Equatable>(_ value: V) -> some View {
        if #available(macOS 13.0, *) {
            self.contentTransition(.numericText()).animation(.spring(response: 0.5, dampingFraction: 0.8), value: value)
        } else {
            self.animation(.easeInOut(duration: 0.3), value: value)
        }
    }
}

// MARK: - Pengelola jendela widget

final class DesktopWidgets {
    private let store: Store
    private let scheduler: Scheduler
    var onOpen: (() -> Void)?
    var onSettings: (() -> Void)?
    private var panels: [String: NSPanel] = [:]
    private var scales: [String: Double] = [:]

    static let prayerSize = NSSize(width: 170, height: 170)
    static let todaySize = NSSize(width: 480, height: 240)   // cukup untuk hadis sunnah di kolom kanan

    init(store: Store, scheduler: Scheduler) {
        self.store = store
        self.scheduler = scheduler
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.keepOnScreen() }
    }

    func refresh() {
        let g = store.config.general
        place("prayer", on: g.widgetPrayer, base: Self.prayerSize, scale: g.widgetPrayerScale) {
            AnyView(PrayerWidgetView(store: store, scheduler: scheduler))
        }
        place("today", on: g.widgetToday, base: Self.todaySize, scale: g.widgetTodayScale) {
            AnyView(TodayWidgetView(store: store, scheduler: scheduler))
        }
    }

    private func place(_ id: String, on: Bool, base: NSSize, scale rawScale: Double, view: () -> AnyView) {
        let scale = min(2, max(0.7, rawScale))
        guard on else {
            panels[id]?.orderOut(nil)
            panels[id] = nil
            return
        }
        var keepTopLeft: NSPoint? = nil
        if let old = panels[id] {
            if scales[id] == scale { return }
            keepTopLeft = NSPoint(x: old.frame.minX, y: old.frame.maxY)
            old.orderOut(nil)
            panels[id] = nil
        }
        let size = NSSize(width: (base.width * scale).rounded(), height: (base.height * scale).rounded())
        let rect = NSRect(origin: .zero, size: size)
        let p = DeskWidgetPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        p.isReleasedWhenClosed = false
        p.hidesOnDeactivate = false
        p.appearance = NSAppearance(named: .darkAqua)

        let fx = NSVisualEffectView(frame: rect)
        fx.material = .hudWindow
        fx.blendingMode = .behindWindow
        fx.state = .active
        fx.maskImage = Self.mask(size: size, radius: 22 * scale)

        let content = view()
            .frame(width: base.width, height: base.height)
            .scaleEffect(CGFloat(scale), anchor: .topLeading)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        let host = NSHostingView(rootView: content)
        host.frame = rect
        fx.addSubview(host)

        let drag = DeskDragView(frame: rect)
        drag.autoresizingMask = [.width, .height]
        drag.onClick = { [weak self] in self?.onOpen?() }
        drag.onMoved = { [weak self, weak p] in
            guard let p = p else { return }
            UserDefaults.standard.set(NSStringFromPoint(p.frame.origin), forKey: "widget.\(id).origin")
            self?.keepOnScreen()
        }
        drag.menuProvider = { [weak self] in self?.menu(for: id) ?? NSMenu() }
        fx.addSubview(drag)

        p.contentView = fx
        if let tl = keepTopLeft {
            p.setFrameOrigin(NSPoint(x: tl.x, y: tl.y - size.height))
            UserDefaults.standard.set(NSStringFromPoint(p.frame.origin), forKey: "widget.\(id).origin")
        } else {
            p.setFrameOrigin(savedOrigin(id, size: size) ?? defaultOrigin(id, size: size))
        }
        p.orderFront(nil)
        p.invalidateShadow()
        panels[id] = p
        scales[id] = scale
        keepOnScreen()
    }

    private func menu(for id: String) -> NSMenu {
        let m = NSMenu()
        m.addItem(BlockMenuItem("Buka \(JagaInfo.appName)") { [weak self] in self?.onOpen?() })

        let sizeItem = NSMenuItem(title: "Ukuran", action: nil, keyEquivalent: "")
        let sizeMenu = NSMenu()
        let cur = id == "prayer" ? store.config.general.widgetPrayerScale : store.config.general.widgetTodayScale
        for s in WidgetSizes.all {
            sizeMenu.addItem(BlockMenuItem(s.label, checked: abs(s.value - cur) < 0.01) { [weak self] in
                guard let self = self else { return }
                if id == "prayer" { self.store.config.general.widgetPrayerScale = s.value }
                else { self.store.config.general.widgetTodayScale = s.value }
                self.refresh()
            })
        }
        sizeItem.submenu = sizeMenu
        m.addItem(sizeItem)

        let colorItem = NSMenuItem(title: "Warna", action: nil, keyEquivalent: "")
        let colorMenu = NSMenu()
        for t in WidgetTheme.allCases {
            colorMenu.addItem(BlockMenuItem(t.label, checked: store.config.general.widgetTheme == t.rawValue) { [weak self] in
                self?.store.config.general.widgetTheme = t.rawValue
            })
        }
        colorItem.submenu = colorMenu
        m.addItem(colorItem)

        m.addItem(BlockMenuItem("Animasi halus", checked: store.config.general.widgetAnimate) { [weak self] in
            self?.store.config.general.widgetAnimate.toggle()
        })
        m.addItem(BlockMenuItem("Pengaturan widget…") { [weak self] in self?.onSettings?() })
        m.addItem(.separator())
        m.addItem(BlockMenuItem("Sembunyikan widget ini") { [weak self] in
            guard let self = self else { return }
            if id == "prayer" { self.store.config.general.widgetPrayer = false }
            else { self.store.config.general.widgetToday = false }
            self.refresh()
        })
        return m
    }

    private func savedOrigin(_ id: String, size: NSSize) -> NSPoint? {
        guard let s = UserDefaults.standard.string(forKey: "widget.\(id).origin") else { return nil }
        let pt = NSPointFromString(s)
        let r = NSRect(origin: pt, size: size)
        return NSScreen.screens.contains(where: { $0.visibleFrame.intersects(r.insetBy(dx: 40, dy: 40)) }) ? pt : nil
    }

    private func defaultOrigin(_ id: String, size: NSSize) -> NSPoint {
        let v = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let x = id == "prayer" ? v.minX + 24 : v.minX + 24 + Self.prayerSize.width + 14
        return NSPoint(x: x, y: v.minY + 24)
    }

    private func keepOnScreen() {
        for (id, p) in panels where !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(p.frame.insetBy(dx: 40, dy: 40)) }) {
            p.setFrameOrigin(defaultOrigin(id, size: p.frame.size))
        }
    }

    static func mask(size: NSSize, radius: CGFloat) -> NSImage {
        let img = NSImage(size: size, flipped: false) { r in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius).fill()
            return true
        }
        img.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        img.resizingMode = .stretch
        return img
    }
}

// MARK: - Bantuan tampilan

private let wRed = Color(red: 1.0, green: 0.62, blue: 0.55)
private let wDim = Color.white.opacity(0.72)

/// Folder gambar cadangan (dipakai saat membuat pratinjau di luar bundle aplikasi)
enum WidgetAssets { static var directory: String? }
private func widgetImage(_ name: String) -> NSImage? {
    if let i = NSImage(named: name) { return i }
    if let d = WidgetAssets.directory { return NSImage(contentsOfFile: d + "/" + name + "@2x.png") ?? NSImage(contentsOfFile: d + "/" + name + ".png") }
    return nil
}
private func zoneFormatter(_ p: PrayerSettings) -> DateFormatter {
    let f = DateFormatter()
    f.dateFormat = "HH:mm"
    f.timeZone = TimeZone(secondsFromGMT: Int(p.timezone * 3600)) ?? .current
    return f
}
private func minutesOf(_ s: String) -> Int? {
    let p = s.split(separator: ":")
    guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]) else { return nil }
    return h * 60 + m
}

/// Warna mapel — sama dengan versi HP (urutan tetap per nama mapel).
enum SubjectColor {
    static let palette: [Color] = [rgb(0x2c5ea3), rgb(0x1f7a7a), rgb(0x2e7d50), rgb(0x946a0c),
                                   rgb(0xb5513c), rgb(0x7a4f8a), rgb(0x4a5a70), rgb(0x5f6d22)]
    static func map(_ p: SchoolProfile) -> [String: Color] {
        let names = Array(Set(p.lessons.map { $0.subject.trimmingCharacters(in: .whitespaces).lowercased() }.filter { !$0.isEmpty })).sorted()
        var used = Set<Int>(), out: [String: Color] = [:]
        for n in names {
            var h: UInt32 = 0
            for u in n.utf16 { h = h &* 31 &+ UInt32(u) }
            var i = Int(h % UInt32(palette.count)), k = 0
            while used.contains(i) && k < palette.count { i = (i + 1) % palette.count; k += 1 }
            used.insert(i); out[n] = palette[i]
        }
        return out
    }
    static func of(_ subject: String, in p: SchoolProfile?) -> Color {
        guard let p = p else { return palette[6] }
        return map(p)[subject.trimmingCharacters(in: .whitespaces).lowercased()] ?? palette[6]
    }
}

private func shortName(_ n: PrayerName) -> String {
    switch n {
    case .subuh: return "Subuh"
    case .dzuhur: return "Dzuhur"
    case .ashar: return "Ashar"
    case .maghrib: return "Magrib"
    case .isya: return "Isya"
    case .terbit: return "Terbit"
    }
}

/// Bingkai widget: latar berwarna + sudut membulat
struct WidgetCard<Content: View>: View {
    let pal: WidgetPalette
    let animate: Bool
    let content: Content
    init(pal: WidgetPalette, animate: Bool, @ViewBuilder content: () -> Content) {
        self.pal = pal; self.animate = animate; self.content = content()
    }
    var body: some View {
        ZStack(alignment: .topLeading) {
            WidgetBackground(pal: pal, animate: animate)
            content
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Widget waktu sholat

struct PrayerWidgetView: View {
    @ObservedObject var store: Store
    let scheduler: Scheduler

    var body: some View {
        TimelineView(.periodic(from: Date(), by: 10)) { ctx in
            card(ctx.date)
        }
    }

    private func card(_ now: Date) -> some View {
        let g = store.config.general
        let palette = widgetPalette(theme: g.widgetTheme, prayer: store.config.prayer, now: now)
        return WidgetCard(pal: palette, animate: g.widgetAnimate) {
            PrayerWidgetContent(store: store, scheduler: scheduler, now: now, pal: palette, animate: g.widgetAnimate)
        }
    }
}

private struct PrayerWidgetContent: View {
    @ObservedObject var store: Store
    let scheduler: Scheduler
    let now: Date
    let pal: WidgetPalette
    let animate: Bool

    private func progress(_ list: [(PrayerName, Date)], _ np: (name: String, date: Date)?) -> Double {
        guard let np = np, let prev = list.last(where: { $0.1 <= now })?.1 else { return 0 }
        let total = np.date.timeIntervalSince(prev)
        return total > 0 ? max(0, min(1, now.timeIntervalSince(prev) / total)) : 0
    }

    var body: some View {
        let p = store.config.prayer
        let f = zoneFormatter(p)
        let list = PrayerCalculator(settings: p).times(for: now).filter { $0.0 != .terbit }
        let np = scheduler.nextPrayer(after: now)
        let prog = progress(list, np)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                FloatingSymbol(name: pal.symbol, color: pal.accent, size: 12, animate: animate)
                Text(p.city).lineLimit(1)
                Spacer(minLength: 2)
                if p.autoLocation { Image(systemName: "location.fill").font(.system(size: 8.5)).foregroundColor(wDim) }
            }
            .font(.system(size: 12, weight: .semibold)).foregroundColor(.white)
            if p.enabled, let np = np {
                Text(np.name).font(.system(size: 15, weight: .bold)).foregroundColor(pal.accent).padding(.top, 7)
                Text(Scheduler.countdown(to: np.date, from: now))
                    .font(.system(size: 31, weight: .bold, design: .rounded)).monospacedDigit()
                    .foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.6)
                    .numericChange(Scheduler.countdown(to: np.date, from: now))
                Text("pukul \(f.string(from: np.date)) \(p.zoneLabel)").font(.system(size: 11)).foregroundColor(wDim)
                ProgressCapsule(value: prog, color: pal.accent).padding(.top, 6)
            } else {
                Text("Waktu sholat nonaktif").font(.system(size: 13)).foregroundColor(wDim).padding(.top, 8)
            }
            Spacer(minLength: 4)
            HStack(spacing: 1) {
                ForEach(Array(list.enumerated()), id: \.offset) { _, item in
                    PrayerCell(name: shortName(item.0), time: f.string(from: item.1),
                               isNext: np.map { abs($0.date.timeIntervalSince(item.1)) < 1 } ?? false,
                               passed: item.1 < now, accent: pal.accent)
                }
            }
        }
        .padding(.horizontal, 11).padding(.top, 13).padding(.bottom, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct ProgressCapsule: View {
    let value: Double
    let color: Color
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.22))
                Capsule().fill(color).frame(width: max(4, g.size.width * CGFloat(value)))
                    .animation(.easeInOut(duration: 0.8), value: value)
            }
        }
        .frame(height: 4)
    }
}

private struct PrayerCell: View {
    let name: String
    let time: String
    let isNext: Bool
    let passed: Bool
    let accent: Color
    var body: some View {
        VStack(spacing: 1) {
            Text(name).font(.system(size: 8.5, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
            Text(time).font(.system(size: 10, weight: isNext ? .bold : .medium)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity)
        .foregroundColor(isNext ? Color.black.opacity(0.82) : Color.white.opacity(passed ? 0.5 : 0.92))
        .background(RoundedRectangle(cornerRadius: 7).fill(isNext ? accent : Color.clear))
    }
}

// MARK: - Widget hari ini: pelajaran, jadwal berikutnya, PR & tugas

struct TodayWidgetView: View {
    @ObservedObject var store: Store
    let scheduler: Scheduler

    var body: some View {
        TimelineView(.periodic(from: Date(), by: 20)) { ctx in
            card(ctx.date)
        }
    }

    private func card(_ now: Date) -> some View {
        let g = store.config.general
        let palette = widgetPalette(theme: g.widgetTheme, prayer: store.config.prayer, now: now)
        return WidgetCard(pal: palette, animate: g.widgetAnimate) {
            TodayWidgetContent(store: store, scheduler: scheduler, now: now, pal: palette, animate: g.widgetAnimate)
        }
    }
}

private struct LessonNow {
    let lesson: Lesson
    let live: Bool
    let tomorrow: Bool
    let color: Color
    let progress: Double
}

private struct TodayWidgetContent: View {
    @ObservedObject var store: Store
    let scheduler: Scheduler
    let now: Date
    let pal: WidgetPalette
    let animate: Bool

    private static let hm: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f }()
    private static let dayName: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "id_ID"); f.dateFormat = "EEEE d MMM"; return f
    }()
    private static let ymd: DateFormatter = { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f }()

    private func lessonNow() -> LessonNow? {
        let cal = Calendar.current
        let wd = cal.component(.weekday, from: now)
        let c = cal.dateComponents([.hour, .minute], from: now)
        let n = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let profs = store.config.schools.filter { $0.enabled && $0.role != "guru" && UserType.allows($0.role) }
        for p in profs {
            let les = p.lessons.filter { $0.day == wd && !$0.subject.isEmpty }
                .sorted { (minutesOf($0.start) ?? 0) < (minutesOf($1.start) ?? 0) }
            if let l = les.first(where: { (minutesOf($0.start) ?? 9999) <= n && n < (minutesOf($0.end) ?? 0) }) {
                let s = Double(minutesOf(l.start) ?? 0), e = Double(minutesOf(l.end) ?? 1)
                return LessonNow(lesson: l, live: true, tomorrow: false, color: SubjectColor.of(l.subject, in: p),
                                 progress: max(0, min(1, (Double(n) - s) / max(1, e - s))))
            }
            if let l = les.first(where: { (minutesOf($0.start) ?? 0) > n }) {
                return LessonNow(lesson: l, live: false, tomorrow: false, color: SubjectColor.of(l.subject, in: p), progress: 0)
            }
        }
        let twd = wd % 7 + 1
        for p in profs {
            let first = p.lessons.filter { $0.day == twd && !$0.subject.isEmpty }
                .min { (minutesOf($0.start) ?? 0) < (minutesOf($1.start) ?? 0) }
            if let l = first {
                return LessonNow(lesson: l, live: false, tomorrow: true, color: SubjectColor.of(l.subject, in: p), progress: 0)
            }
        }
        return nil
    }

    private func dueText(_ due: String) -> (String, Color) {
        guard let d = Self.ymd.date(from: due) else { return ("", wDim) }
        let n = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: now), to: d).day ?? 0
        if n < 0 { return ("Lewat", wRed) }
        if n == 0 { return ("Hari ini", wRed) }
        if n == 1 { return ("Besok", wRed) }
        return ("\(n) hari", n <= 3 ? pal.accent : wDim)
    }

    var body: some View {
        let ln = lessonNow()
        let all = scheduler.agenda(for: now)
            .filter { $0.kind != .prayer && $0.date > now && !($0.kind == .school && $0.id.hasPrefix("s-")) }
        let upcoming = Array(all.prefix(ln == nil ? 4 : 2))
        let open = store.config.homework.filter { !$0.done && UserType.allows($0, in: store.config.schools) }
            .sorted { ($0.due.isEmpty ? "9" : $0.due + $0.dueTime) < ($1.due.isEmpty ? "9" : $1.due + $1.dueTime) }
        return HStack(alignment: .top, spacing: 12) {
            leftColumn(ln: ln, upcoming: upcoming).frame(width: 156, alignment: .leading)
            Rectangle().fill(Color.white.opacity(0.16)).frame(width: 1)
            rightColumn(open: open).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func leftColumn(ln: LessonNow?, upcoming: [AgendaItem]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                FloatingSymbol(name: pal.symbol, color: pal.accent, size: 11, animate: animate)
                Text(Self.dayName.string(from: now).uppercased())
                    .font(.system(size: 11, weight: .heavy)).foregroundColor(pal.accent).lineLimit(1)
            }
            if let ln = ln { lessonCard(ln) }
            ForEach(upcoming, id: \.id) { it in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Self.hm.string(from: it.date)).font(.system(size: 11, weight: .bold)).monospacedDigit().foregroundColor(.white)
                    Text(it.title).font(.system(size: 11)).foregroundColor(Color.white.opacity(0.9)).lineLimit(1)
                }
            }
            if ln == nil && upcoming.isEmpty {
                Text("Tidak ada jadwal lagi hari ini").font(.system(size: 11)).foregroundColor(wDim)
            }
            Spacer(minLength: 0)
        }
    }

    private func lessonCard(_ ln: LessonNow) -> some View {
        let work = store.config.schools.first { p in p.lessons.contains { $0.id == ln.lesson.id } }?.role == "kerja"
        let label = ln.live ? (work ? "Sedang berlangsung" : "Sedang belajar")
            : (ln.tomorrow ? (work ? "Besok, kegiatan pertama" : "Besok, pelajaran pertama") : (work ? "Kegiatan berikutnya" : "Pelajaran berikutnya"))
        let sub = [ln.live ? "s/d \(ln.lesson.end)" : ln.lesson.start, ln.lesson.teacher].filter { !$0.isEmpty }.joined(separator: " · ")
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 3) {
                if ln.live { PulseDot(color: .white, animate: animate) }
                Text(label).font(.system(size: 9.5, weight: .semibold)).foregroundColor(Color.white.opacity(0.9))
            }
            Text(ln.lesson.subject).font(.system(size: 13, weight: .bold)).foregroundColor(.white).lineLimit(1)
            Text(sub).font(.system(size: 10)).foregroundColor(Color.white.opacity(0.88)).lineLimit(1)
            if ln.live { ProgressCapsule(value: ln.progress, color: .white).padding(.top, 2) }
        }
        .padding(.horizontal, 9).padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(ln.live ? ln.color : Color.black.opacity(0.22)))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Color.white.opacity(ln.live ? 0.25 : 0.12), lineWidth: 1))
    }

    private func mascotName(_ open: [Homework]) -> String {
        if open.isEmpty { return "maskot-selesai" }
        return open.contains { $0.kind == "ujian" } ? "maskot-ujian" : "maskot-pr"
    }

    @ViewBuilder private func rightColumn(open: [Homework]) -> some View {
        if let h = SunnahHadis.sekarang(now, settings: store.config.prayer) {
            // Hadis sunnah sesuai jam sekarang (ikut Jadwalku & waktu sholat)
            VStack(alignment: .leading, spacing: 4) {
                if !open.isEmpty {
                    HStack(spacing: 5) {
                        if let img = widgetImage(mascotName(open)) { BobbingImage(image: img, size: 18, animate: animate) }
                        Text("\(open.count) tugas").font(.system(size: 10.5, weight: .bold)).foregroundColor(.white)
                        Text(dueText(open[0].due).0).font(.system(size: 9.5, weight: .bold)).foregroundColor(dueText(open[0].due).1)
                    }
                }
                HStack(spacing: 4) {
                    Image(systemName: "moon.stars").font(.system(size: 11, weight: .bold)).foregroundColor(pal.accent)
                    Text("\(Self.hm.string(from: h.slot.date)) · \(h.slot.name)".uppercased())
                        .font(.system(size: 11, weight: .heavy)).foregroundColor(pal.accent).lineLimit(1)
                }
                Text(h.kartu.title).font(.system(size: 15, weight: .bold)).foregroundColor(.white).lineLimit(2)
                HadisScroll(text: h.kartu.text, animate: animate)
                Text(h.kartu.src).font(.system(size: 10.5, weight: .semibold)).foregroundColor(wDim).lineLimit(1)
            }
        } else if open.isEmpty {
            VStack(spacing: 3) {
                Spacer(minLength: 0)
                if let img = widgetImage(mascotName(open)) { BobbingImage(image: img, size: 64, animate: animate) }
                Text("Tugas beres!").font(.system(size: 14, weight: .bold)).foregroundColor(.white)
                Text("Mr Jaga bangga. Waktunya istirahat.").font(.system(size: 10.5)).foregroundColor(wDim)
                    .multilineTextAlignment(.center)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
        } else {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    if let img = widgetImage(mascotName(open)) { BobbingImage(image: img, size: 26, animate: animate) }
                    Text("\(open.count) tugas").font(.system(size: 12.5, weight: .bold)).foregroundColor(.white)
                }
                ForEach(open.prefix(3)) { h in taskRow(h) }
                Spacer(minLength: 0)
            }
        }
    }

    private func taskRow(_ h: Homework) -> some View {
        let profile = store.config.schools.first { $0.id.uuidString.lowercased() == h.profileId.lowercased() }
        let d = dueText(h.due)
        return HStack(alignment: .top, spacing: 6) {
            RoundedRectangle(cornerRadius: 1.5).fill(SubjectColor.of(h.subject, in: profile)).frame(width: 3, height: 26)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(h.subject.isEmpty ? h.kindLabel : h.subject).font(.system(size: 11.5, weight: .semibold)).foregroundColor(.white).lineLimit(1)
                    Spacer(minLength: 2)
                    Text(d.0).font(.system(size: 9.5, weight: .bold)).foregroundColor(d.1)
                }
                Text("\(h.kindLabel) · \(h.title)").font(.system(size: 10)).foregroundColor(wDim).lineLimit(1)
            }
        }
    }
}


/// Teks hadis panjang bergulir pelan ke atas di dalam widget, supaya terbaca utuh.
struct HadisScroll: View {
    let text: String
    let animate: Bool
    @State private var tinggi: CGFloat = 0

    var body: some View {
        GeometryReader { g in
            let lebih = max(0, tinggi - g.size.height)
            TimelineView(.animation(minimumInterval: 1 / 20, paused: !animate || lebih < 1)) { ctx in
                let jeda = 4.0, laju = 8.0                       // berhenti 3 dtk di atas & bawah, 9 pt/detik
                let jalan = Double(lebih) / laju, siklus = jalan + jeda * 2
                let t = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: max(siklus, 1))
                let y = lebih < 1 || !animate ? 0 : CGFloat(min(max(t - jeda, 0), jalan) * laju)
                Text(text).font(.system(size: 12.5)).lineSpacing(1.5).foregroundColor(Color.white.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: g.size.width, alignment: .leading)
                    .background(GeometryReader { t in Color.clear.preference(key: TinggiHadis.self, value: t.size.height) })
                    .offset(y: -y)
            }
        }
        .onPreferenceChange(TinggiHadis.self) { tinggi = $0 }
        .clipped()
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.06),
                                     .init(color: .black, location: 0.9), .init(color: .clear, location: 1)],
                             startPoint: .top, endPoint: .bottom))
    }
}

private struct TinggiHadis: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
