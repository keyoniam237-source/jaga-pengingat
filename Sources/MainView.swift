import SwiftUI
import AppKit

struct MainView: View {
    @ObservedObject var router: Router
    @AppStorage(UserType.key) private var userType = ""
    @AppStorage(JagaTheme.key) private var theme = ""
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
                    item(.home); item(.schedule); item(.gym); item(.todo); item(.school)
                }
                Section(header: Text("Ibadah")) {
                    item(.prayer); item(.sunnah); item(.quran); item(.rekam); item(.tasbih)
                }
                Section(header: Text("Produktif")) {
                    item(.voice); item(.focus); item(.notif)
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
        .id(theme)   // bangun ulang semua halaman saat tema diganti
        .onAppear { JagaTheme.applyAppearance() }
        .onChange(of: theme) { _ in JagaTheme.applyAppearance() }
    }

    private func item(_ p: Page) -> some View {
        NavigationLink(destination: destination(p), tag: p, selection: $router.page) {
            HStack(spacing: 10) {
                GlassIcon(symbol: p.icon, size: 24, active: router.page == p)
                Text(p.title)
            }
        }
    }

    @ViewBuilder private func destination(_ p: Page) -> some View {
        switch p {
        case .home: HomePage(store: store, sync: sync, tasbih: tasbih, focus: focus, actions: actions, router: router)
        case .schedule: SchedulePage(store: store, actions: actions)
        case .gym: GymPage(store: store)
        case .todo: TodoPage(store: store, actions: actions)
        case .school: SchoolPage(store: store, sync: sync, actions: actions, router: router)
        case .prayer: PrayerPage(store: store, actions: actions)
        case .tasbih: TasbihPage(store: store, tasbih: tasbih, actions: actions)
        case .focus: FocusPage(store: store, focus: focus, sync: sync, router: router, actions: actions)
        case .notif: NotifPage(store: store, watcher: watcher, sync: sync, router: router, actions: actions)
        case .account: AccountPage(sync: sync)
        case .settings: SettingsPage(store: store)
        case .voice: VoicePage()
        case .sunnah: IbadahPage(tab: "sunnah").id("sunnah")
        case .quran: IbadahPage(tab: "quran").id("quran")
        case .rekam: IbadahPage(tab: "rekam").id("rekam")
        }
    }
}

// MARK: - Beranda

struct HomePage: View {
    @ObservedObject var store: Store
    @ObservedObject var sync: SyncService
    @ObservedObject var tasbih: TasbihModel
    @ObservedObject var focus: FocusTimer
    @AppStorage(UserType.key) private var userType = ""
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
                             sub: todos.isEmpty ? "Belum ada to-do" : "\(todos.count - done) belum selesai", color: .neonGreen)
                    StatTile(icon: userType == "pekerja" ? "briefcase" : "backpack", title: userType == "pekerja" ? "Kerja" : "Sekolah", value: schoolValue, sub: schoolSub, color: .neonCyan)
                    StatTile(icon: "circle.grid.cross", title: "Dzikir hari ini", value: "\(tasbih.today)",
                             sub: "\(tasbih.roundsToday) putaran 33-33-34", color: .neonPurple)
                    StatTile(icon: "timer", title: "Sesi fokus", value: focus.running ? focus.timeText : "\(focus.sessionsToday)",
                             sub: focus.running ? "\(focus.modeLabel) berjalan" : "sesi selesai hari ini", color: .neonPink)
                    StatTile(icon: "icloud", title: "Sinkron", value: syncTitle, sub: syncSub, color: .jagaGold)
                }
                agendaCard
            }
            .padding(24)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.neonBg)
    }

    private var schoolValue: String {
        let n = actions.agendaToday().filter { $0.kind == .school && !$0.id.hasPrefix("sb-") }.count
        let w = UserType.current == "pekerja"
        return store.config.schools.contains(where: { UserType.allows($0.role) }) ? "\(n) \(w ? "kegiatan" : "pelajaran")" : "—"
    }
    private var schoolSub: String {
        let w = UserType.current == "pekerja"
        if !store.config.schools.contains(where: { UserType.allows($0.role) }) { return w ? "Tambahkan jadwal kerja" : "Tambahkan jadwal sekolah" }
        let open = store.config.homework.filter { !$0.done && UserType.allows($0, in: store.config.schools) }.count
        return open > 0 ? "\(open) \(w ? "tugas kerjaan" : "PR/ujian") belum selesai" : (w ? "Tidak ada tugas tertunda" : "Tidak ada PR tertunda")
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
                Text(greeting(now)).font(.system(size: 26, weight: .bold)).foregroundColor(.white)
                Text(Self.dateFmt.string(from: now) + " · " + Hijri.text(for: now, offset: store.config.prayer.hijriOffset))
                    .foregroundColor(.white.opacity(0.8))
                Text(Self.hms.string(from: now))
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white)
                    .neonGlow(.neonCyan, radius: 14)
            }
            Spacer()
            if let np = actions.nextPrayer() {
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Sholat berikutnya").font(.caption).foregroundColor(.white.opacity(0.75))
                    HStack(spacing: 6) {
                        Image(systemName: "moon.stars").font(.system(size: 22, weight: .regular))
                            .foregroundColor(Color(red: 0.95, green: 0.80, blue: 0.45)).neonGlow(.jagaGold, radius: 12)
                        Text(np.name).font(.system(size: 26, weight: .bold)).foregroundColor(Color(red: 0.95, green: 0.80, blue: 0.45))
                            .neonGlow(.jagaGold, radius: 10)
                    }
                    Text(Self.hm.string(from: np.date) + " \(store.config.prayer.zoneLabel)")
                        .font(.title3.weight(.semibold)).foregroundColor(.white)
                    Text("\(Scheduler.countdown(to: np.date, from: now)) lagi").foregroundColor(.white.opacity(0.85))
                }
            }
        }
        .padding(24)
        .background(LinearGradient(colors: JagaTheme.jarvis
                                        ? [Color(red: 0.02, green: 0.10, blue: 0.18), Color(red: 0.03, green: 0.20, blue: 0.30)]
                                        : [Color(red: 0.12, green: 0.23, blue: 0.42), Color(red: 0.17, green: 0.31, blue: 0.54)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .overlay(JagaTheme.jarvis ? RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.neonCyan.opacity(0.6), lineWidth: 1.5) : nil)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.black.opacity(0.12), radius: 10, y: 4)
    }

    private var syncTitle: String {
        guard sync.isLoggedIn else { return "Belum masuk" }
        switch sync.phase {
        case .syncing: return "Menyinkron…"
        case .offline: return "Offline"
        case .error: return "Tertunda"
        case .idle: return "Aman"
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
                    Image(systemName: it.symbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(it.kind == .prayer || it.kind == .puasa ? .jagaGold : it.kind == .school ? .neonCyan : .neonPink)
                        .neonGlow(it.kind == .prayer || it.kind == .puasa ? .jagaGold : it.kind == .school ? .neonCyan : .neonPink, radius: 6)
                        .frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(it.title).fontWeight(.medium)
                        if !it.detail.isEmpty {
                            Text(it.detail).font(.caption).foregroundColor(.secondary).lineLimit(1)
                        }
                    }
                    Spacer()
                    if it.id == nextID { Badge(text: "Berikutnya", color: .neonGreen).neonGlow(.neonGreen, radius: 6) }
                }
                .padding(.vertical, 4)
                .opacity(it.date <= now ? 0.45 : 1)
            }
            HStack {
                Button("Tampilkan di Touch Bar") { actions.showTouchBar(.agenda) }
                Button("Menu Touch Bar") { actions.showTouchBar(.hub) }
                Button { actions.showTouchBar(.school) } label: { Label("Sekolah di Touch Bar", systemImage: "backpack") }
                Spacer()
                Button("+ Tambah jadwal") { router.page = .schedule }
            }
            .padding(.top, 4)
        }
    }
}
