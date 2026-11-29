import SwiftUI
import AppKit

struct MainView: View {
    @ObservedObject var router: Router
    let store: Store
    let sync: SyncService
    let watcher: NotificationWatcher
    let tasbih: TasbihModel
    let focus: FocusTimer
    let actions: AppActions

    var body: some View {
        NavigationView {
            List {
                Section(header: Text("Harian")) {
                    item(.home); item(.schedule); item(.todo)
                }
                Section(header: Text("Ibadah")) {
                    item(.prayer); item(.tasbih)
                }
                Section(header: Text("Produktif")) {
                    item(.focus); item(.notif)
                }
                Section(header: Text("Akun")) {
                    item(.account); item(.settings)
                }
            }
            .listStyle(.sidebar)
            .frame(minWidth: 220)

            HomePage(store: store, sync: sync, tasbih: tasbih, focus: focus, actions: actions, router: router)
        }
        .frame(minWidth: 960, minHeight: 640)
    }

    private func item(_ p: Page) -> some View {
        NavigationLink(destination: destination(p), tag: p, selection: $router.page) {
            Label(p.title, systemImage: p.icon)
        }
    }

    @ViewBuilder private func destination(_ p: Page) -> some View {
        switch p {
        case .home: HomePage(store: store, sync: sync, tasbih: tasbih, focus: focus, actions: actions, router: router)
        case .schedule: SchedulePage(store: store, actions: actions)
        case .todo: TodoPage(store: store, actions: actions)
        case .prayer: PrayerPage(store: store, actions: actions)
        case .tasbih: TasbihPage(store: store, tasbih: tasbih, actions: actions)
        case .focus: FocusPage(store: store, focus: focus, sync: sync, router: router, actions: actions)
        case .notif: NotifPage(store: store, watcher: watcher, sync: sync, router: router, actions: actions)
        case .account: AccountPage(sync: sync)
        case .settings: SettingsPage(store: store)
        }
    }
}

// MARK: - Beranda

struct HomePage: View {
    @ObservedObject var store: Store
    @ObservedObject var sync: SyncService
    @ObservedObject var tasbih: TasbihModel
    @ObservedObject var focus: FocusTimer
    let actions: AppActions
    let router: Router

    private static let dateFmt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.dateFormat = "EEEE, d MMMM yyyy"
        return f
    }()
    private static let hm: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f
    }()
    private static let hms: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"; return f
    }()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                TimelineView(.periodic(from: Date(), by: 1)) { ctx in
                    hero(ctx.date)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 14)], spacing: 14) {
                    let todos = store.config.todos
                    let done = todos.filter { $0.isDone(today: Store.todayKey) }.count
                    StatTile(icon: "checklist", title: "To-do hari ini", value: "\(done)/\(todos.count)",
                             sub: todos.isEmpty ? "Belum ada to-do" : "\(todos.count - done) belum selesai")
                    StatTile(icon: "circle.grid.cross.fill", title: "Dzikir hari ini", value: "\(tasbih.today)",
                             sub: "\(tasbih.roundsToday) putaran 33-33-34")
                    StatTile(icon: "timer", title: "Sesi fokus", value: focus.running ? focus.timeText : "\(focus.sessionsToday)",
                             sub: focus.running ? "\(focus.modeLabel) berjalan" : "sesi selesai hari ini")
                    StatTile(icon: "icloud.fill", title: "Sinkron", value: syncTitle, sub: syncSub)
                }
                agendaCard
            }
            .padding(24)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var greetingName: String {
        let n = (sync.account?.name ?? "").trimmingCharacters(in: .whitespaces)
        return n.isEmpty ? store.config.prayer.userName.trimmingCharacters(in: .whitespaces) : n
    }

    private func greeting(_ d: Date) -> String {
        let h = Calendar.current.component(.hour, from: d)
        let g = h < 11 ? "Selamat pagi" : h < 15 ? "Selamat siang" : h < 18 ? "Selamat sore" : "Selamat malam"
        return greetingName.isEmpty ? g : "\(g), \(greetingName)"
    }

    private func hero(_ now: Date) -> some View {
        HStack(alignment: .center, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text(greeting(now)).font(.system(size: 24, weight: .bold)).foregroundColor(.white)
                Text(Self.dateFmt.string(from: now) + " · " + Hijri.text(for: now, offset: store.config.prayer.hijriOffset))
                    .foregroundColor(.white.opacity(0.8))
                Text(Self.hms.string(from: now))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white)
            }
            Spacer()
            if let np = actions.nextPrayer() {
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Sholat berikutnya").font(.caption).foregroundColor(.white.opacity(0.75))
                    Text("🕌 \(np.name)").font(.system(size: 22, weight: .bold)).foregroundColor(.jagaGold)
                    Text(Self.hm.string(from: np.date) + " \(store.config.prayer.zoneLabel)")
                        .font(.title3.weight(.semibold)).foregroundColor(.white)
                    Text("\(Scheduler.countdown(to: np.date, from: now)) lagi").foregroundColor(.white.opacity(0.85))
                }
            }
        }
        .padding(22)
        .background(LinearGradient(colors: [.jagaNavy, .jagaNavy2], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var syncTitle: String {
        guard sync.isLoggedIn else { return "Belum masuk" }
        switch sync.phase {
        case .syncing: return "Menyinkron…"
        case .offline: return "Offline"
        case .error: return "Tertunda"
        case .idle: return "Aman ✓"
        }
    }

    private var syncSub: String {
        guard sync.isLoggedIn else { return "Masuk untuk sinkron & Pro" }
        if sync.pendingCount > 0 { return "\(sync.pendingCount) perubahan menunggu internet" }
        if let d = sync.lastSync { return "Terakhir " + Self.hm.string(from: d) }
        return ""
    }

    private var agendaCard: some View {
        let items = actions.agendaToday()
        let now = Date()
        let nextID = items.first(where: { $0.date > now })?.id
        return Card("Agenda hari ini", icon: "calendar") {
            if items.isEmpty {
                Text("Belum ada jadwal hari ini. Tambahkan di menu Jadwal & Alarm.").foregroundColor(.secondary)
            }
            ForEach(items) { it in
                HStack(spacing: 12) {
                    Text(Self.hm.string(from: it.date))
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .monospacedDigit()
                        .frame(width: 52, alignment: .leading)
                    Text(it.emoji)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(it.title).fontWeight(.medium)
                        if !it.detail.isEmpty {
                            Text(it.detail).font(.caption).foregroundColor(.secondary).lineLimit(1)
                        }
                    }
                    Spacer()
                    if it.id == nextID { Badge(text: "Berikutnya", color: .green) }
                }
                .padding(.vertical, 4)
                .opacity(it.date <= now ? 0.45 : 1)
            }
            HStack {
                Button("Tampilkan di Touch Bar") { actions.showTouchBar(.agenda) }
                Button("Menu Touch Bar") { actions.showTouchBar(.hub) }
                Spacer()
                Button("+ Tambah jadwal") { router.page = .schedule }
            }
            .padding(.top, 4)
        }
    }
}
