import SwiftUI
import AppKit

struct MainView: View {
    @ObservedObject var router: Router
    @ObservedObject private var pusat = WebCenter.shared
    @AppStorage(UserType.key) private var userType = ""
    @AppStorage(JagaTheme.key) private var theme = ""
    @AppStorage(LayarJarvis.kunci) private var jarvis = true
    let store: Store
    let sync: SyncService
    let watcher: NotificationWatcher
    let tasbih: TasbihModel
    let focus: FocusTimer
    let actions: AppActions

    var body: some View {
        ZStack {
            if let p = router.page {
                VStack(spacing: 0) {
                    // Dasbor website tampil penuh seperti dasbor asli, tanpa bilah atas
                    if p == .web && pusat.dasbor {
                        Button("Muat ulang") { WebCenter.shared.muat() }
                            .keyboardShortcut("r", modifiers: .command)
                            .frame(width: 0, height: 0).opacity(0).accessibilityHidden(true)
                    } else if p != .buku && p != .quran {   // ruang baca punya tombolnya sendiri
                    HStack(spacing: 10) {
                        TombolBalik(teks: jarvis && !router.semua ? "Layar utama" : p == .web ? "Menu Mac" : "Semua menu") { pindah { router.page = nil } }
                        if !JagaTheme.jarvis { GlassIcon(symbol: p.icon, size: 24); Text(p.title).font(Font.j(.headline)) }
                        Spacer()
                        if p == .web {
                            Button("Muat ulang") { WebCenter.shared.muat() }
                                .keyboardShortcut("r", modifiers: .command)
                                .help("Ambil versi terbaru dari website (⌘R)")
                        } else if JagaTheme.jarvis, !router.semua {
                            Button("Semua menu") { pindah { router.semua = true; router.page = nil } }.buttonStyle(.plain).foregroundColor(.redup)
                        }
                    }
                    .padding(.horizontal, 22).padding(.vertical, 11)
                    if !JagaTheme.jarvis { Divider() }
                    }
                    destination(p).id(p)
                        .background(Group { if p == .web && pusat.dasbor { PenandaBola() } })   // dasbor website punya bola sendiri
                        .overlay(alignment: .bottomLeading) {
                            // dasbor website tampil penuh tanpa bilah atas, jadi jalan pulangnya di sini
                            if p == .web && pusat.dasbor && jarvis {
                                TombolBalik(teks: "Layar utama", latar: true) { pindah { router.page = nil } }
                                .padding(14)
                            }
                        }
                }
                .transition(masuk)
            } else if jarvis && !router.semua {
                JarvisHome(store: store, actions: actions,
                           buka: { p in withAnimation(.easeOut(duration: 0.2)) { router.page = p } },
                           menu: { withAnimation(.easeOut(duration: 0.2)) { router.semua = true } })
                    .transition(.opacity)
            } else {
                VStack(spacing: 0) {
                    if jarvis {
                        HStack {
                            TombolBalik(teks: "Layar utama") { pindah { router.semua = false } }
                            Spacer()
                        }
                        .padding(.horizontal, 22).padding(.vertical, 11)
                    }
                    launcher
                }
                .transition(masuk)
            }
        }
        .frame(minWidth: 960, minHeight: 640)
        .background(Group { if JagaTheme.jarvis { if router.page != nil || !jarvis || router.semua { LatarJarvis() } else { Color.neonBg } } else { Color.neonBg } }.ignoresSafeArea())
        .gayaJaga()
        .id(theme)   // bangun ulang semua halaman saat tema diganti
        .onAppear { JagaTheme.applyAppearance() }
        .onChange(of: router.page) { _ in Bunyi.pindah.main() }
        .onChange(of: router.semua) { _ in Bunyi.pindah.main() }
        .onChange(of: theme) { _ in JagaTheme.applyAppearance() }
    }

    private func pindah(_ f: () -> Void) { withAnimation(.easeOut(duration: 0.28)) { f() } }
    private var masuk: AnyTransition { JagaTheme.jarvis ? .asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.975)), removal: .opacity) : .opacity }

    private var launcherName: String {
        let n = (sync.account?.name ?? "").trimmingCharacters(in: .whitespaces)
        return n.isEmpty ? store.config.prayer.userName.trimmingCharacters(in: .whitespaces) : n
    }

    private var launcher: some View {
        let open: (Page) -> Void = { p in withAnimation(.easeOut(duration: 0.2)) { router.page = p } }
        return MenuLauncher(name: launcherName,
                            header: AnyView(DailyDashboard(store: store, actions: actions, name: launcherName, open: open)),
                            wideHeader: AnyView(DailyDashboard(store: store, actions: actions, name: launcherName, open: open, wide: true)),
                            pick: open)
    }

    @ViewBuilder private func destination(_ p: Page) -> some View {
        switch p {
        case .web: WebPage(sync: sync, openMenu: { router.page = nil }, openPage: { p in withAnimation(.easeOut(duration: 0.2)) { router.page = p } })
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
        case .quran: RuangBacaPage(mulai: "quran", kembali: { withAnimation(.easeOut(duration: 0.2)) { router.page = nil } })
        case .rekam: IbadahPage(tab: "rekam").id("rekam")
        case .hp: KendaliHPPage()
        case .tangan: KendaliTanganPage()
        case .buku: RuangBacaPage(kembali: { withAnimation(.easeOut(duration: 0.2)) { router.page = nil } })
        }
    }
}

/// Tombol kembali di kiri atas
struct TombolBalik: View {
    let teks: String
    var latar = false
    let aksi: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: aksi) {
            HStack(spacing: 7) { Image(systemName: "chevron.left").font(.system(size: 11, weight: .semibold)); Text(teks) }
                .font(.jaga(size: 13, weight: .semibold))
                .foregroundColor(JagaTheme.jarvis ? (hover ? .emasJ : .cahaya) : .primary)
                .padding(.horizontal, JagaTheme.jarvis && !latar ? 2 : 12).padding(.vertical, 7)
                .background(Kapsul().fill(JagaTheme.jarvis && !latar ? Color.clear : Color.neonCard))
                .overlay(Kapsul().stroke(JagaTheme.jarvis && !latar ? Color.clear : Color.primary.opacity(0.10), lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).onHover { hover = $0 }
        .keyboardShortcut("[", modifiers: .command)
        .help("Kembali (⌘[)")
    }
}

/// Layar pertama: semua menu sebagai kotak besar.
struct MenuLauncher: View {
    var name: String = ""
    var header: AnyView? = nil
    var wideHeader: AnyView? = nil
    let pick: (Page) -> Void

    struct Group { let title: String; let note: String; let tint: Color; let pages: [Page] }
    static var groups: [Group] { [
        Group(title: "Harian", note: "Rutinitas dan pengingat", tint: JagaTheme.jarvis ? .cahaya : Color(red: 0.20, green: 0.45, blue: 0.86), pages: [.web, .home, .schedule, .gym, .todo, .school]),
        Group(title: "Ibadah", note: "Sholat, sunnah, dan Al-Quran", tint: JagaTheme.jarvis ? .cahaya : Color(red: 0.05, green: 0.55, blue: 0.47), pages: [.prayer, .sunnah, .quran, .rekam, .tasbih]),
        Group(title: "Produktif", note: "Fokus dan bantuan", tint: JagaTheme.jarvis ? .cahaya : Color(red: 0.49, green: 0.33, blue: 0.85), pages: [.hp, .tangan, .buku, .voice, .focus, .notif]),
        Group(title: "Akun", note: "Data dan pengaturan", tint: JagaTheme.jarvis ? .cahaya : Color(red: 0.40, green: 0.45, blue: 0.53), pages: [.account, .settings]),
    ] }

    private static let dateFmt: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "id_ID"); f.dateFormat = "EEEE, d MMMM yyyy"; return f }()
    private static let hm: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH.mm"; return f }()

    static func salam(_ d: Date) -> String {
        let h = Calendar.current.component(.hour, from: d)
        return h < 11 ? "Selamat pagi" : h < 15 ? "Selamat siang" : h < 18 ? "Selamat sore" : "Selamat malam"
    }

    var body: some View {
        let g = Self.groups
        GeometryReader { geo in
            let cw = min(geo.size.width - 72, 1640)
            let cols = max(2, min(5, Int((cw + 14) / (176 + 14))))
            let tw = (cw - CGFloat(cols - 1) * 14) / CGFloat(cols)
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    if let header = (cw > 1400 ? wideHeader ?? header : header) {
                        header
                        HStack(spacing: 10) {
                            Text("Menu").font(.jaga(size: 20, weight: .bold))
                            Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 1)
                        }
                        .padding(.top, 4)
                    } else {
                        TimelineView(.periodic(from: Date(), by: 30)) { ctx in hero(ctx.date) }
                    }
                    section(g[0], cols); section(g[1], cols)
                    if cols >= 5 {
                        HStack(alignment: .top, spacing: 14) {
                            section(g[2], 3).frame(width: tw * 3 + 28)
                            section(g[3], 2).frame(width: tw * 2 + 14)
                        }
                    } else {
                        section(g[2], cols); section(g[3], cols)
                    }
                }
                .frame(width: cw, alignment: .leading)
                .padding(.vertical, 32)
                .frame(maxWidth: .infinity)
            }
        }
        .background(SwiftUI.Group {
            if !JagaTheme.jarvis {
                ZStack {
                    Color.neonBg
                    RadialGradient(colors: [g[0].tint.opacity(0.10), .clear], center: .topLeading, startRadius: 0, endRadius: 700)
                    RadialGradient(colors: [g[1].tint.opacity(0.08), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 800)
                }
            }
        }.ignoresSafeArea())
    }

    private func hero(_ d: Date) -> some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                Text(Self.dateFmt.string(from: d).uppercased())
                    .font(.jaga(size: 12, weight: .semibold)).tracking(1.2).foregroundColor(.redup)
                Text(name.isEmpty ? Self.salam(d) : "\(Self.salam(d)), \(name)")
                    .font(.jaga(size: 36, weight: .bold)).tracking(-0.6)
                Text("Mau buka apa hari ini?").font(.jaga(size: 15)).foregroundColor(.redup)
            }
            Spacer()
            HStack(spacing: 8) {
                Image(systemName: "clock").font(.jaga(size: 15, weight: .medium)).foregroundColor(.redup)
                Text(Self.hm.string(from: d)).font(.jaga(size: 30, weight: .semibold, design: .rounded)).monospacedDigit()
            }
            .padding(.horizontal, 18).padding(.vertical, 10)
            .background(PanelBG(16))
        }
    }

    private func section(_ g: Group, _ cols: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                RoundedRectangle(cornerRadius: .sudut(2)).fill(g.tint).frame(width: 4, height: 16).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
                Text(g.title).font(.jaga(size: 17, weight: .bold))
                Text(g.note).font(.jaga(size: 13)).foregroundColor(.redup)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: cols), spacing: 14) {
                ForEach(g.pages) { p in MenuTile(page: p, tint: g.tint) { pick(p) } }
            }
        }
    }
}

// MARK: - Dasbor harian (layar pertama)

struct DailyDashboard: View {
    @ObservedObject var store: Store
    @ObservedObject var voice = VoiceAssistant.shared
    let actions: AppActions
    var name: String = ""
    let open: (Page) -> Void

    @State private var month = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: Date())) ?? Date()
    @State private var sel = Calendar.current.startOfDay(for: Date())
    @State private var hadisGeser = 0

    static var blue: Color { JagaTheme.jarvis ? .cahaya : Color(red: 0.20, green: 0.45, blue: 0.86) }
    static var teal: Color { JagaTheme.jarvis ? .neonGreen : Color(red: 0.05, green: 0.55, blue: 0.47) }
    static var violet: Color { JagaTheme.jarvis ? .neonPurple : Color(red: 0.49, green: 0.33, blue: 0.85) }
    static var amber: Color { JagaTheme.jarvis ? .emasJ : Color(red: 0.93, green: 0.58, blue: 0.16) }
    static var rose: Color { JagaTheme.jarvis ? .merahJ : Color(red: 0.90, green: 0.30, blue: 0.40) }

    private static func fmt(_ f: String) -> DateFormatter { let d = DateFormatter(); d.locale = Locale(identifier: "id_ID"); d.dateFormat = f; return d }
    private static let fDate = fmt("EEEE, d MMMM yyyy"), fMonth = fmt("MMMM yyyy"), fDay = fmt("EEEE, d MMM"),
                       fHM = fmt("HH.mm"), fSec = fmt("ss"), fKey = fmt("yyyy-MM-dd")
    var wide: Bool = false
    private var panelH: CGFloat { wide ? 440 : 372 }
    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.firstWeekday = 2; c.locale = Locale(identifier: "id_ID"); return c }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            TimelineView(.periodic(from: Date(), by: 1)) { ctx in hero(ctx.date) }.muncul()
            if voice.phase != .idle || !voice.liveText.isEmpty || voice.entries.last.map({ Date().timeIntervalSince($0.date) < 60 }) == true {
                voiceBubble.transition(.opacity.combined(with: .move(edge: .top)))
            }
            HStack(alignment: .top, spacing: 16) {
                calendarPanel.frame(width: wide ? 360 : 312).muncul()
                TimelineView(.periodic(from: Date(), by: 60)) { ctx in agendaPanel(ctx.date) }
                    .frame(maxWidth: .infinity).muncul()
                tasksPanel.frame(width: wide ? 400 : 330).muncul()
            }
            .frame(height: panelH)
            TimelineView(.periodic(from: Date(), by: 60)) { ctx in hadisPanel(ctx.date) }.muncul()
        }
        .animation(.easeOut(duration: 0.2), value: voice.phase)
    }

    // MARK: Jarvis: klik untuk bicara ke Jagaku

    private var orbButton: some View {
        Button { voice.toggle() } label: {
            ZStack {
                JagaOrb(phase: voice.phase, level: 0.3, size: 46)
                    .frame(width: 66, height: 66)
            }
            .frame(width: 66, height: 66)
            .background(Circle().fill(Color.neonCard))
            .background(PenandaBola())
            .overlay(Circle().stroke(Color.primary.opacity(0.08), lineWidth: 1))
            .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .help("Klik lalu bicara: \"buat jadwal tanggal 25 jam 10 untuk rapat, masukkan ke tugas karena penting\"")
    }

    private var voiceBubble: some View {
        let reply = voice.entries.last(where: { !$0.fromUser })?.text ?? ""
        let asked = voice.entries.last(where: { $0.fromUser })?.text ?? ""
        let status: String = {
            switch voice.phase {
            case .listening: return "Mendengarkan…"
            case .working: return "Sedang mengerjakan…"
            case .speaking: return "Menjawab"
            case .idle: return "Jagaku"
            }
        }()
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: voice.phase == .listening ? "waveform" : "sparkles")
                .font(.jaga(size: 15, weight: .semibold)).foregroundColor(Self.blue).frame(width: 22)
            VStack(alignment: .leading, spacing: 4) {
                Text(status.uppercased()).font(.jaga(size: 10.5, weight: .bold)).tracking(0.9).foregroundColor(.redup)
                if voice.phase == .listening {
                    Text(voice.liveText.isEmpty ? "Silakan bicara. Contoh: buat jadwal besok jam 9 untuk rapat tim." : voice.liveText)
                        .font(.jaga(size: 14.5)).foregroundColor(voice.liveText.isEmpty ? .secondary : .primary)
                } else {
                    if !asked.isEmpty { Text("“\(asked)”").font(.jaga(size: 13)).foregroundColor(.redup).lineLimit(2) }
                    if !reply.isEmpty { Text(reply).font(.jaga(size: 14.5, weight: .medium)).lineLimit(3) }
                }
                if let e = voice.lastError { Text(e).font(.jaga(size: 12)).foregroundColor(Self.rose) }
            }
            Spacer(minLength: 0)
            if voice.phase == .listening {
                Button("Selesai") { voice.finishListening() }.buttonStyle(.plain)
                    .font(.jaga(size: 12.5, weight: .semibold)).foregroundColor(Self.blue)
            }
        }
        .padding(14)
        .background(panelBG(16))
    }

    // MARK: Hadis sesuai waktu sunnah sekarang

    private func hadisPanel(_ now: Date) -> some View {
        let geser = now.addingTimeInterval(Double(hadisGeser) * 180)
        let h = SunnahHadis.sekarang(geser, settings: store.config.prayer)
        return Group {
            if let h = h {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        Image(systemName: "book.closed.fill").foregroundColor(Self.teal)
                        Text("Hadis untuk saat ini").font(.jaga(size: 16, weight: .bold))
                        Text(h.slot.name).font(.jaga(size: 12, weight: .semibold)).foregroundColor(Self.teal)
                            .padding(.horizontal, 8).padding(.vertical, 2).background(Kapsul().fill(Self.teal.opacity(0.14)))
                        Spacer()
                        Button { hadisGeser += 1 } label: {
                            HStack(spacing: 4) { Image(systemName: "arrow.triangle.2.circlepath"); Text("Hadis lain") }
                                .font(.jaga(size: 12, weight: .semibold)).foregroundColor(Self.teal)
                        }.buttonStyle(.plain)
                        Button { open(.sunnah) } label: {
                            HStack(spacing: 4) { Text("Semua sunnah"); Image(systemName: "arrow.right") }
                                .font(.jaga(size: 12, weight: .semibold)).foregroundColor(.redup)
                        }.buttonStyle(.plain)
                    }
                    Text(h.kartu.title).font(.jaga(size: 18, weight: .semibold))
                    HStack(alignment: .top, spacing: 22) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("TERJEMAHAN").font(.jaga(size: 10.5, weight: .bold)).tracking(0.9).foregroundColor(.redup)
                            Text(h.kartu.text).font(.jaga(size: 14.5)).lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if let ar = h.kartu.ar, !ar.isEmpty {
                            Rectangle().fill(Color.primary.opacity(0.08)).frame(width: 1)
                            Text(ar)
                                .font(.custom("Geeza Pro", size: 21)).lineSpacing(9)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.seal.fill").font(.jaga(size: 11)).foregroundColor(Self.teal)
                        if let u = h.kartu.url, let url = URL(string: u) {
                            Link(h.kartu.src, destination: url).font(.jaga(size: 12, weight: .semibold)).foregroundColor(Self.teal)
                        } else {
                            Text(h.kartu.src).font(.jaga(size: 12, weight: .semibold)).foregroundColor(Self.teal)
                        }
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    ZStack {
                        panelBG(20)
                        RoundedRectangle(cornerRadius: .sudut(20), style: .continuous)
                            .fill(LinearGradient(colors: [Self.teal.opacity(0.10), .clear], startPoint: .topLeading, endPoint: .center))
                    }
                )
            }
        }
    }

    // MARK: Bagian atas: sapaan, jam, sholat berikutnya

    private func salam(_ d: Date) -> String {
        let s = MenuLauncher.salam(d)
        return name.isEmpty ? s : "\(s), \(name)"
    }

    private func hero(_ now: Date) -> some View {
        HStack(alignment: .center, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(Self.fDate.string(from: now).uppercased() + "  ·  " + Hijri.text(for: now, offset: store.config.prayer.hijriOffset).uppercased())
                    .font(.jaga(size: 11.5, weight: .semibold)).tracking(1.1).foregroundColor(.redup).lineLimit(1)
                Text(salam(now)).font(.jaga(size: 34, weight: .bold)).tracking(-0.6).lineLimit(1)
                Text(ringkasan(now)).font(.jaga(size: 14.5)).foregroundColor(.redup).lineLimit(1)
            }
            Spacer(minLength: 12)
            orbButton
            if let np = actions.nextPrayer() {
                Button { open(.prayer) } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().fill(Self.teal.opacity(0.18))
                            Image(systemName: "moon.stars.fill").font(.jaga(size: 17)).foregroundColor(Self.teal)
                        }.frame(width: 42, height: 42)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(np.name) · \(Self.fHM.string(from: np.date))").font(.jaga(size: 15, weight: .semibold))
                            Text("\(Scheduler.countdown(to: np.date, from: now)) lagi").font(.jaga(size: 12.5)).foregroundColor(.redup)
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(panelBG(16))
                }.buttonStyle(.plain)
            }
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(Self.fHM.string(from: now)).font(.jaga(size: 40, weight: .semibold, design: .rounded))
                Text(Self.fSec.string(from: now)).font(.jaga(size: 17, weight: .semibold, design: .rounded)).foregroundColor(.redup)
            }
            .monospacedDigit()
            .padding(.horizontal, 18).padding(.vertical, 6)
            .background(panelBG(16))
        }
    }

    private func ringkasan(_ now: Date) -> String {
        let today = Store.todayKey
        let todos = store.config.todos, left = todos.filter { !$0.isDone(today: today) }.count
        let rest = actions.agendaToday().filter { $0.date > now }.count
        var p: [String] = []
        p.append(rest == 0 ? "Agenda hari ini sudah selesai" : "\(rest) agenda lagi hari ini")
        if !todos.isEmpty { p.append(left == 0 ? "semua tugas beres" : "\(left) tugas belum selesai") }
        return p.joined(separator: " · ")
    }

    // MARK: Kalender

    private var calendarPanel: some View {
        let days = monthDays()
        let marks = monthMarks()
        let todayKey = Self.fKey.string(from: Date())
        let selKey = Self.fKey.string(from: sel)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(Self.fMonth.string(from: month).capitalized).font(.jaga(size: 16, weight: .bold))
                Spacer()
                navBtn("chevron.left") { shift(-1) }
                Button("Hari ini") { month = cal.date(from: cal.dateComponents([.year, .month], from: Date())) ?? Date(); sel = cal.startOfDay(for: Date()) }
                    .buttonStyle(.plain).font(.jaga(size: 12, weight: .semibold)).foregroundColor(Self.blue)
                navBtn("chevron.right") { shift(1) }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 4) {
                ForEach(["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"], id: \.self) { d in
                    Text(d).font(.jaga(size: 10.5, weight: .semibold)).foregroundColor(d == "Jum" ? Self.teal : .secondary)
                }
                ForEach(Array(days.enumerated()), id: \.offset) { _, d in
                    if let d = d {
                        let k = Self.fKey.string(from: d), isToday = k == todayKey, isSel = k == selKey
                        Button { sel = d } label: {
                            VStack(spacing: 2) {
                                Text("\(cal.component(.day, from: d))")
                                    .font(.jaga(size: 13, weight: isToday ? .bold : .medium))
                                    .foregroundColor(isToday ? .tinta : .primary)
                                    .frame(width: 30, height: 30)
                                    .background(Circle().fill(isToday ? Self.blue : Color.clear))
                                    .overlay(Circle().stroke(isSel && !isToday ? Self.blue : .clear, lineWidth: 1.5))
                                HStack(spacing: 2) {
                                    ForEach(marks[k] ?? [], id: \.self) { c in Circle().fill(c).frame(width: 4, height: 4) }
                                }.frame(height: 4)
                            }
                            .frame(maxWidth: .infinity).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    } else {
                        Color.clear.frame(height: 36)
                    }
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 12) {
                legend(Self.amber, "Tenggat"); legend(Self.violet, "To-do"); legend(Self.blue, "Pengingat")
            }
        }
        .padding(16)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(panelBG(20))
    }

    private func navBtn(_ sym: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: sym).font(.jaga(size: 11, weight: .bold)).frame(width: 24, height: 24)
                .background(Circle().fill(Color.primary.opacity(0.06)))
        }.buttonStyle(.plain)
    }
    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) { Circle().fill(c).frame(width: 6, height: 6); Text(t).font(.jaga(size: 11)).foregroundColor(.redup) }
    }
    private func shift(_ n: Int) { if let m = cal.date(byAdding: .month, value: n, to: month) { month = m } }

    private func monthDays() -> [Date?] {
        guard let range = cal.range(of: .day, in: .month, for: month) else { return [] }
        let lead = (cal.component(.weekday, from: month) + 5) % 7   // Senin = 0
        var out: [Date?] = Array(repeating: nil, count: lead)
        for d in range { out.append(cal.date(byAdding: .day, value: d - 1, to: month)) }
        while out.count % 7 != 0 { out.append(nil) }
        return out
    }

    /// Titik warna di kalender: tenggat PR/tugas, to-do, pengingat.
    private func monthMarks() -> [String: [Color]] {
        let cfg = store.config
        var m: [String: [Color]] = [:]
        let due = Set(cfg.homework.filter { !$0.done && UserType.allows($0, in: cfg.schools) }.map { $0.due })
        let todayKey = Self.fKey.string(from: Date())
        let openTodos = cfg.todos.contains { !$0.isDone(today: Store.todayKey) }
        for d in monthDays().compactMap({ $0 }) {
            let k = Self.fKey.string(from: d); var c: [Color] = []
            if due.contains(k) { c.append(Self.amber) }
            if k == todayKey && openTodos { c.append(Self.violet) }
            let wd = Calendar.current.component(.weekday, from: d)
            if cfg.todos.contains(where: { !$0.done && $0.due.hasPrefix(k) }) && !c.contains(Self.violet) { c.append(Self.violet) }
            if cfg.reminders.contains(where: { $0.enabled && ($0.date.map { $0 == k } ?? ($0.days.count < 7 && $0.days.contains(wd))) }) { c.append(Self.blue) }
            if !c.isEmpty { m[k] = c }
        }
        return m
    }

    // MARK: Agenda hari terpilih

    private func agendaPanel(_ now: Date) -> some View {
        let isToday = cal.isDate(sel, inSameDayAs: now)
        let items = actions.agendaFor(isToday ? now : sel)
        let nowIdx = isToday ? (items.firstIndex { $0.date > now } ?? items.count) : -1
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "calendar").foregroundColor(Self.blue)
                Text(isToday ? "Agenda hari ini" : "Agenda " + Self.fDay.string(from: sel)).font(.jaga(size: 16, weight: .bold))
                Spacer()
                Text("\(items.count) kegiatan").font(.jaga(size: 12)).foregroundColor(.redup)
                Button { open(.schedule) } label: { Image(systemName: "plus").font(.jaga(size: 11, weight: .bold)).frame(width: 24, height: 24).background(Circle().fill(Color.primary.opacity(0.06))) }
                    .buttonStyle(.plain).help("Tambah jadwal")
            }
            if items.isEmpty {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: "sparkles").font(.jaga(size: 26)).foregroundColor(.redup)
                    Text("Tidak ada agenda di hari ini.").foregroundColor(.redup)
                }.frame(maxWidth: .infinity)
                Spacer()
            } else {
                ScrollViewReader { sv in
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { i, it in
                                if i == nowIdx { nowLine(now).id("now") }
                                agendaRow(it, past: isToday && it.date <= now)
                            }
                            if nowIdx == items.count { nowLine(now).id("now") }
                        }
                    }
                    .onAppear { if nowIdx >= 0 { sv.scrollTo("now", anchor: .center) } }
                }
            }
        }
        .padding(16)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(panelBG(20))
    }

    private func kindColor(_ it: AgendaItem) -> Color {
        switch it.kind { case .prayer, .puasa: return Self.teal; case .school: return Self.amber; case .reminder: return Self.blue }
    }

    private func agendaRow(_ it: AgendaItem, past: Bool) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(Self.fHM.string(from: it.date)).font(.jaga(size: 13, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundColor(.redup).frame(width: 44, alignment: .leading)
            RoundedRectangle(cornerRadius: .sudut(2)).fill(kindColor(it)).frame(width: 3, height: 30)
            Image(systemName: it.symbol).font(.jaga(size: 13, weight: .semibold)).foregroundColor(kindColor(it)).frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(it.title).font(.jaga(size: 13.5, weight: .medium)).lineLimit(1)
                if !it.detail.isEmpty { Text(it.detail).font(.jaga(size: 11.5)).foregroundColor(.redup).lineLimit(1) }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 5)
        .opacity(past ? 0.42 : 1)
    }

    private func nowLine(_ now: Date) -> some View {
        HStack(spacing: 6) {
            Text(Self.fHM.string(from: now)).font(.jaga(size: 11, weight: .bold, design: .rounded)).monospacedDigit()
                .foregroundColor(.tinta).padding(.horizontal, 6).padding(.vertical, 2).background(Kapsul().fill(Self.rose))
            Rectangle().fill(Self.rose).frame(height: 1.5)
        }.padding(.vertical, 4)
    }

    // MARK: Tugas: to-do dan tenggat

    private var tasksPanel: some View {
        let today = Store.todayKey
        let todos = store.config.todos
        let done = todos.filter { $0.isDone(today: today) }.count
        let shown = todos.sorted {
            let a = ($0.isDone(today: today) ? 1 : 0, $0.important ? 0 : 1), b = ($1.isDone(today: today) ? 1 : 0, $1.important ? 0 : 1)
            return a < b
        }.prefix(wide ? 7 : 5)
        let cfg = store.config
        let todayKey = Self.fKey.string(from: Date())
        let soon = cfg.homework.filter { !$0.done && !$0.due.isEmpty && $0.due >= todayKey && UserType.allows($0, in: cfg.schools) }
            .sorted { $0.due < $1.due }.prefix(3)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().stroke(Self.violet.opacity(0.18), lineWidth: 4)
                    Circle().trim(from: 0, to: todos.isEmpty ? 0 : CGFloat(done) / CGFloat(todos.count))
                        .stroke(Self.violet, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
                }.frame(width: 24, height: 24)
                Text("Tugas").font(.jaga(size: 16, weight: .bold))
                Spacer()
                Text("\(done)/\(todos.count) selesai").font(.jaga(size: 12)).foregroundColor(.redup)
            }
            if todos.isEmpty {
                Text("Belum ada to-do. Tambahkan di menu To-do.").font(.jaga(size: 13)).foregroundColor(.redup).padding(.vertical, 6)
            }
            ForEach(Array(shown)) { t in
                let isDone = t.isDone(today: today)
                Button {
                    if let i = store.config.todos.firstIndex(where: { $0.id == t.id }) { store.config.todos[i].toggle(today: today) }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: isDone ? "checkmark.circle.fill" : "circle").font(.jaga(size: 16))
                            .foregroundColor(isDone ? Self.violet : .secondary)
                        Text(t.title).font(.jaga(size: 13.5)).strikethrough(isDone).foregroundColor(isDone ? .secondary : .primary).lineLimit(1)
                        Spacer(minLength: 0)
                        if !t.due.isEmpty { Text(dueText(t.due)).font(.jaga(size: 10.5, weight: .semibold)).foregroundColor(.redup) }
                        if t.important { Image(systemName: "star.fill").font(.jaga(size: 11)).foregroundColor(Self.amber) }
                        if t.daily { Image(systemName: "repeat").font(.jaga(size: 10)).foregroundColor(.redup) }
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            if !soon.isEmpty {
                Divider().padding(.vertical, 2)
                Text("TENGGAT TERDEKAT").font(.jaga(size: 10.5, weight: .semibold)).tracking(0.8).foregroundColor(.redup)
                ForEach(Array(soon)) { h in
                    HStack(spacing: 10) {
                        Image(systemName: h.kind == "ujian" ? "doc.text.magnifyingglass" : "pencil")
                            .font(.jaga(size: 12)).foregroundColor(Self.amber).frame(width: 18)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(h.title.isEmpty ? h.subject : h.title).font(.jaga(size: 13)).lineLimit(1)
                            if !h.subject.isEmpty && !h.title.isEmpty { Text(h.subject).font(.jaga(size: 11)).foregroundColor(.redup).lineLimit(1) }
                        }
                        Spacer(minLength: 0)
                        Text(sisa(h.due)).font(.jaga(size: 11, weight: .semibold))
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Kapsul().fill(Self.amber.opacity(0.16))).foregroundColor(Self.amber)
                    }
                }
            }
            Spacer(minLength: 0)
            Button { open(.todo) } label: {
                HStack { Text("Buka semua tugas").font(.jaga(size: 12.5, weight: .semibold)); Image(systemName: "arrow.right").font(.jaga(size: 11, weight: .bold)) }
                    .foregroundColor(Self.violet)
            }.buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(panelBG(20))
    }

    private func dueText(_ due: String) -> String {
        let p = due.split(separator: " ")
        guard let d = Self.fKey.date(from: String(p[0])) else { return due }
        let day = cal.isDateInToday(d) ? "Hari ini" : cal.isDateInTomorrow(d) ? "Besok" : Self.fmt("d MMM").string(from: d)
        return p.count > 1 ? "\(day) \(p[1].replacingOccurrences(of: ":", with: "."))" : day
    }

    private func sisa(_ due: String) -> String {
        guard let d = Self.fKey.date(from: due) else { return due }
        let n = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: d).day ?? 0
        return n <= 0 ? "Hari ini" : n == 1 ? "Besok" : "\(n) hari"
    }

    private func panelBG(_ r: CGFloat) -> some View { PanelBG(r) }
}

struct MenuTile: View {
    let page: Page
    var tint: Color = .neonCyan
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        if JagaTheme.jarvis { hologram.muncul() } else { biasa }
    }

    private var hologram: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                IkonHologram(symbol: page.icon, size: 58, warna: hover ? .emasJ : .cahaya, nyala: hover)
                Spacer(minLength: 14)
                Text(page.title).font(.jaga(size: 18)).foregroundColor(hover ? .emasJ : .primary).lineLimit(1)
                Text(page.blurb).font(.jaga(size: 12.5)).foregroundColor(.redup).lineLimit(2).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 146, alignment: .topLeading)
            .background(PanelBG(aksen: hover ? .emasJ : .cahaya, nyala: hover, titik: false))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.easeOut(duration: 0.3)) { hover = h }; if h { Bunyi.tek.main() } }
    }

    private var biasa: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    ZStack {
                        RoundedRectangle(cornerRadius: .sudut(15), style: .continuous)
                            .fill(LinearGradient(colors: [tint.opacity(0.95), tint.opacity(0.70)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        RoundedRectangle(cornerRadius: .sudut(15), style: .continuous)
                            .strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
                        Image(systemName: page.icon).font(.jaga(size: 22, weight: .medium)).foregroundColor(.white)
                    }
                    .frame(width: 50, height: 50)
                    .shadow(color: tint.opacity(0.35), radius: 8, y: 4)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.jaga(size: 12, weight: .bold))
                        .foregroundColor(hover ? .white : .secondary.opacity(0.6))
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(hover ? tint : Color.primary.opacity(0.05)))
                }
                Spacer(minLength: 12)
                Text(page.title).font(.jaga(size: 17, weight: .semibold)).foregroundColor(.primary).lineLimit(1)
                Text(page.blurb).font(.jaga(size: 12.5)).foregroundColor(.redup).lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true).padding(.top, 3)
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 138, alignment: .topLeading)
            .background(
                ZStack {
                    shape.fill(Color.neonCard)
                    shape.fill(LinearGradient(colors: [tint.opacity(hover ? 0.12 : 0.06), .clear], startPoint: .topLeading, endPoint: .center))
                }
            )
            .overlay(shape.stroke(hover ? tint.opacity(0.55) : Color.primary.opacity(0.07), lineWidth: 1))
            .shadow(color: Color.black.opacity(hover ? 0.10 : 0.04), radius: hover ? 16 : 6, y: hover ? 8 : 2)
            .offset(y: hover ? -2 : 0)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.easeOut(duration: 0.18)) { hover = h } }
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
            .frame(maxWidth: JagaTheme.jarvis ? 1180 : 900, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: JagaTheme.jarvis ? .center : .leading)
        }
        .background(Color.neonLatar)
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
                Text(greeting(now)).font(.jaga(size: 26, weight: .bold)).foregroundColor(.white)
                Text(Self.dateFmt.string(from: now) + " · " + Hijri.text(for: now, offset: store.config.prayer.hijriOffset))
                    .foregroundColor(.white.opacity(0.8))
                Text(Self.hms.string(from: now))
                    .font(.jaga(size: 44, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white)
                    .neonGlow(.neonCyan, radius: 14)
            }
            Spacer()
            if let np = actions.nextPrayer() {
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Sholat berikutnya").font(Font.j(.caption)).foregroundColor(.white.opacity(0.75))
                    HStack(spacing: 6) {
                        Image(systemName: "moon.stars").font(.jaga(size: 22, weight: .regular))
                            .foregroundColor(Color(red: 0.95, green: 0.80, blue: 0.45)).neonGlow(.jagaGold, radius: 12)
                        Text(np.name).font(.jaga(size: 26, weight: .bold)).foregroundColor(Color(red: 0.95, green: 0.80, blue: 0.45))
                            .neonGlow(.jagaGold, radius: 10)
                    }
                    Text(Self.hm.string(from: np.date) + " \(store.config.prayer.zoneLabel)")
                        .font(Font.j(.title3).weight(.semibold)).foregroundColor(.white)
                    Text("\(Scheduler.countdown(to: np.date, from: now)) lagi").foregroundColor(.white.opacity(0.85))
                }
            }
        }
        .padding(24)
        .background(LinearGradient(colors: JagaTheme.jarvis
                                        ? [Color.cahaya.opacity(0.13), Color.cahaya.opacity(0.02)]
                                        : [Color(red: 0.12, green: 0.23, blue: 0.42), Color(red: 0.17, green: 0.31, blue: 0.54)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .overlay(alignment: .top) { if JagaTheme.jarvis { Rectangle().fill(Color.cahaya.opacity(0.6)).frame(height: 1) } }
        .clipShape(RoundedRectangle(cornerRadius: .sudut(20), style: .continuous))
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
                Text("Belum ada jadwal hari ini. Tambahkan di menu Jadwal & Alarm.").foregroundColor(.redup)
            }
            ForEach(items) { it in
                HStack(spacing: 12) {
                    Text(Self.hm.string(from: it.date))
                        .font(Font.j(.body).weight(.semibold))
                        .monospacedDigit()
                        .frame(width: 52, alignment: .leading)
                    Image(systemName: it.symbol)
                        .font(.jaga(size: 16, weight: .semibold))
                        .foregroundColor(it.kind == .prayer || it.kind == .puasa ? .jagaGold : it.kind == .school ? .neonCyan : .neonPink)
                        .neonGlow(it.kind == .prayer || it.kind == .puasa ? .jagaGold : it.kind == .school ? .neonCyan : .neonPink, radius: 6)
                        .frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(it.title).fontWeight(.medium)
                        if !it.detail.isEmpty {
                            Text(it.detail).font(Font.j(.caption)).foregroundColor(.redup).lineLimit(1)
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
