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
    init(_ title: String, _ block: @escaping () -> Void) {
        self.block = block
        super.init(title: title, action: #selector(run), keyEquivalent: "")
        target = self
    }
    required init(coder: NSCoder) { fatalError() }
    @objc private func run() { block() }
}

final class DesktopWidgets {
    private let store: Store
    private let scheduler: Scheduler
    var onOpen: (() -> Void)?
    var onSettings: (() -> Void)?
    private var panels: [String: NSPanel] = [:]

    static let prayerSize = NSSize(width: 170, height: 170)
    static let todaySize = NSSize(width: 356, height: 170)

    init(store: Store, scheduler: Scheduler) {
        self.store = store
        self.scheduler = scheduler
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.keepOnScreen() }
    }

    func refresh() {
        let g = store.config.general
        place("prayer", on: g.widgetPrayer, size: Self.prayerSize) {
            AnyView(PrayerWidgetView(store: store, scheduler: scheduler))
        }
        place("today", on: g.widgetToday, size: Self.todaySize) {
            AnyView(TodayWidgetView(store: store, scheduler: scheduler))
        }
    }

    private func place(_ id: String, on: Bool, size: NSSize, view: () -> AnyView) {
        guard on else {
            panels[id]?.orderOut(nil)
            panels[id] = nil
            return
        }
        if panels[id] != nil { return }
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
        fx.maskImage = Self.mask(size: size, radius: 22)

        let host = NSHostingView(rootView: view().frame(width: size.width, height: size.height))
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
        p.setFrameOrigin(savedOrigin(id, size: size) ?? defaultOrigin(id, size: size))
        p.orderFront(nil)
        p.invalidateShadow()
        panels[id] = p
    }

    private func menu(for id: String) -> NSMenu {
        let m = NSMenu()
        m.addItem(BlockMenuItem("Buka \(JagaInfo.appName)") { [weak self] in self?.onOpen?() })
        m.addItem(BlockMenuItem("Atur widget…") { [weak self] in self?.onSettings?() })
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

private let wGold = Color(red: 0.96, green: 0.79, blue: 0.40)
private let wRed = Color(red: 0.98, green: 0.52, blue: 0.45)
private let wDim = Color.white.opacity(0.62)

private func zoneFormatter(_ p: PrayerSettings) -> DateFormatter {
    let f = DateFormatter()
    f.dateFormat = "HH:mm"
    f.timeZone = TimeZone(secondsFromGMT: Int(p.timezone * 3600)) ?? .current
    return f
}
/// Folder gambar cadangan (dipakai saat membuat pratinjau di luar bundle aplikasi)
enum WidgetAssets { static var directory: String? }
private func widgetImage(_ name: String) -> NSImage? {
    if let i = NSImage(named: name) { return i }
    if let d = WidgetAssets.directory { return NSImage(contentsOfFile: d + "/" + name + "@2x.png") ?? NSImage(contentsOfFile: d + "/" + name + ".png") }
    return nil
}
private func minutesOf(_ s: String) -> Int? {
    let p = s.split(separator: ":")
    guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]) else { return nil }
    return h * 60 + m
}

/// Warna mapel — sama dengan versi HP (urutan tetap per nama mapel).
enum SubjectColor {
    private static func hex(_ v: Int) -> Color {
        let r = Double((v >> 16) & 0xff) / 255.0
        let g = Double((v >> 8) & 0xff) / 255.0
        let b = Double(v & 0xff) / 255.0
        return Color(red: r, green: g, blue: b)
    }
    static let palette: [Color] = [hex(0x2c5ea3), hex(0x1f7a7a), hex(0x2e7d50), hex(0x946a0c),
                                   hex(0xb5513c), hex(0x7a4f8a), hex(0x4a5a70), hex(0x5f6d22)]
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

// MARK: - Widget waktu sholat (kecil)

struct PrayerWidgetView: View {
    @ObservedObject var store: Store
    let scheduler: Scheduler

    var body: some View {
        TimelineView(.periodic(from: Date(), by: 15)) { ctx in content(ctx.date) }
    }

    private func content(_ now: Date) -> some View {
        let p = store.config.prayer
        let f = zoneFormatter(p)
        let list = PrayerCalculator(settings: p).times(for: now).filter { $0.0 != .terbit }
        let np = scheduler.nextPrayer(after: now)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Image(systemName: p.autoLocation ? "location.fill" : "moon.stars.fill").font(.system(size: 9))
                Text(p.city).lineLimit(1)
            }
            .font(.system(size: 12, weight: .semibold)).foregroundColor(.white.opacity(0.9))
            if p.enabled, let np = np {
                Text(np.name).font(.system(size: 15, weight: .semibold)).foregroundColor(wGold).padding(.top, 8)
                Text(Scheduler.countdown(to: np.date, from: now))
                    .font(.system(size: 32, weight: .bold, design: .rounded)).monospacedDigit()
                    .foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.6)
                Text("pukul \(f.string(from: np.date)) \(p.zoneLabel)").font(.system(size: 11)).foregroundColor(wDim)
            } else {
                Text("Waktu sholat nonaktif").font(.system(size: 13)).foregroundColor(wDim).padding(.top, 8)
            }
            Spacer(minLength: 6)
            HStack(spacing: 1) {
                ForEach(Array(list.enumerated()), id: \.offset) { _, item in
                    let isNext = np.map { abs($0.date.timeIntervalSince(item.1)) < 1 } ?? false
                    VStack(spacing: 2) {
                        Text(shortName(item.0)).font(.system(size: 9, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
                        Text(f.string(from: item.1)).font(.system(size: 10, weight: isNext ? .bold : .regular)).monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundColor(isNext ? wGold : .white.opacity(item.1 < now ? 0.4 : 0.85))
                }
            }
        }
        .padding(.horizontal, 11).padding(.vertical, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Widget hari ini (sedang): pelajaran, jadwal berikutnya, PR & tugas

struct TodayWidgetView: View {
    @ObservedObject var store: Store
    let scheduler: Scheduler

    private static let hm: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f }()
    private static let dayName: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "id_ID"); f.dateFormat = "EEEE d MMM"; return f
    }()
    private static let ymd: DateFormatter = { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f }()

    var body: some View {
        TimelineView(.periodic(from: Date(), by: 20)) { ctx in content(ctx.date) }
    }

    private struct LessonNow { let lesson: Lesson; let live: Bool; let color: Color; let progress: Double }

    private func lessonNow(_ now: Date) -> LessonNow? {
        let wd = Calendar.current.component(.weekday, from: now)
        let c = Calendar.current.dateComponents([.hour, .minute], from: now)
        let n = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        for p in store.config.schools where p.enabled {
            let les = p.lessons.filter { $0.day == wd && !$0.subject.isEmpty }
                .sorted { (minutesOf($0.start) ?? 0) < (minutesOf($1.start) ?? 0) }
            if let l = les.first(where: { (minutesOf($0.start) ?? 9999) <= n && n < (minutesOf($0.end) ?? 0) }) {
                let s = Double(minutesOf(l.start) ?? 0), e = Double(minutesOf(l.end) ?? 1)
                return LessonNow(lesson: l, live: true, color: SubjectColor.of(l.subject, in: p), progress: max(0, min(1, (Double(n) - s) / max(1, e - s))))
            }
            if let l = les.first(where: { (minutesOf($0.start) ?? 0) > n }) {
                return LessonNow(lesson: l, live: false, color: SubjectColor.of(l.subject, in: p), progress: 0)
            }
        }
        return nil
    }

    private func dueText(_ due: String, now: Date) -> (String, Color) {
        guard let d = Self.ymd.date(from: due) else { return ("", wDim) }
        let n = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: now), to: d).day ?? 0
        if n < 0 { return ("Lewat", wRed) }
        if n == 0 { return ("Hari ini", wRed) }
        if n == 1 { return ("Besok", wRed) }
        return ("\(n) hari", n <= 3 ? wGold : wDim)
    }

    private func content(_ now: Date) -> some View {
        let ln = lessonNow(now)
        let upcoming = scheduler.agenda(for: now)
            .filter { $0.kind != .prayer && $0.date > now && !($0.kind == .school && $0.id.hasPrefix("s-")) }
            .prefix(ln == nil ? 3 : 2)
        let profiles = Dictionary(store.config.schools.map { ($0.id.uuidString.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })
        let open = store.config.homework.filter { !$0.done }
            .sorted { ($0.due.isEmpty ? "9" : $0.due + $0.dueTime) < ($1.due.isEmpty ? "9" : $1.due + $1.dueTime) }
        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(Self.dayName.string(from: now).uppercased())
                    .font(.system(size: 11, weight: .bold)).foregroundColor(wGold).lineLimit(1)
                if let ln = ln {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ln.live ? "Sedang belajar" : "Pelajaran berikutnya")
                            .font(.system(size: 9.5, weight: .semibold)).foregroundColor(.white.opacity(0.85))
                        Text(ln.lesson.subject).font(.system(size: 13, weight: .bold)).foregroundColor(.white).lineLimit(1)
                        Text([ln.live ? "s/d \(ln.lesson.end)" : ln.lesson.start, ln.lesson.teacher].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 10)).foregroundColor(.white.opacity(0.85)).lineLimit(1)
                        if ln.live {
                            GeometryReader { g in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.white.opacity(0.25))
                                    Capsule().fill(Color.white).frame(width: g.size.width * ln.progress)
                                }
                            }.frame(height: 4).padding(.top, 2)
                        }
                    }
                    .padding(.horizontal, 9).padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(ln.live ? ln.color : ln.color.opacity(0.35)))
                }
                ForEach(Array(upcoming), id: \.id) { it in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(Self.hm.string(from: it.date)).font(.system(size: 11, weight: .semibold)).monospacedDigit().foregroundColor(.white)
                        Text(it.title).font(.system(size: 11)).foregroundColor(.white.opacity(0.85)).lineLimit(1)
                    }
                }
                if ln == nil && upcoming.isEmpty {
                    Text("Tidak ada jadwal lagi hari ini").font(.system(size: 11)).foregroundColor(wDim)
                }
                Spacer(minLength: 0)
            }
            .frame(width: 158, alignment: .leading)

            Rectangle().fill(Color.white.opacity(0.12)).frame(width: 1)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    if let img = widgetImage(open.isEmpty ? "maskot-selesai" : (open.contains { $0.kind == "ujian" } ? "maskot-ujian" : "maskot-pr")) {
                        Image(nsImage: img).resizable().frame(width: 22, height: 22)
                    }
                    Text(open.isEmpty ? "Tugas beres!" : "\(open.count) tugas").font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                }
                if open.isEmpty {
                    Text("Pak Jaga bangga. Waktunya istirahat.").font(.system(size: 11)).foregroundColor(wDim).fixedSize(horizontal: false, vertical: true)
                }
                ForEach(open.prefix(3)) { h in
                    let d = dueText(h.due, now: now)
                    HStack(alignment: .top, spacing: 6) {
                        RoundedRectangle(cornerRadius: 1.5).fill(SubjectColor.of(h.subject, in: profiles[h.profileId.lowercased()]))
                            .frame(width: 3, height: 26)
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
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
