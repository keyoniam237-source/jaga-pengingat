import SwiftUI
import AppKit
import ServiceManagement

// MARK: - Jadwal & Alarm

struct SchedulePage: View {
    @ObservedObject var store: Store
    let actions: AppActions

    var body: some View {
        PageScroll("Jadwal & Alarm", subtitle: "Saat jamnya tiba, Touch Bar berubah jadi banner pengingat dan berbunyi sampai kamu tekan Oke.") {
            HStack {
                Button("+ Tambah jadwal") { store.config.reminders.append(Reminder()) }
                    .keyboardShortcut("n", modifiers: .command)
                Button("Urutkan berdasarkan jam") {
                    store.config.reminders.sort { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
                }
                Spacer()
                Text("\(store.config.reminders.filter { $0.enabled }.count) aktif").foregroundColor(.secondary)
            }
            if store.config.reminders.isEmpty {
                Card { Text("Belum ada jadwal. Klik “+ Tambah jadwal”.").foregroundColor(.secondary) }
            }
            ForEach($store.config.reminders) { $r in
                ReminderEditor(
                    reminder: $r,
                    onDelete: {
                        let id = r.id
                        DispatchQueue.main.async { store.config.reminders.removeAll { $0.id == id } }
                    },
                    onTest: { actions.testItem(r.agendaItem(on: Date())) }
                )
            }
        }
    }
}

struct ReminderEditor: View {
    @Binding var reminder: Reminder
    let onDelete: () -> Void
    let onTest: () -> Void

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Toggle("", isOn: $reminder.enabled).labelsHidden().toggleStyle(.switch)
                    DatePicker("", selection: timeBinding, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .frame(width: 90)
                    Image(systemName: "alarm").foregroundColor(.neonPink).neonGlow(.neonPink, radius: 6)
                    TextField("Judul (mis. Meeting tim)", text: $reminder.title)
                        .font(.headline)
                    Button("Tes") { onTest() }
                    Button(role: .destructive) { onDelete() } label: { Image(systemName: "trash") }
                }
                TextField("Pesan yang tampil di Touch Bar", text: $reminder.message)
                TextField("Catatan (opsional, ikut tampil di banner)", text: $reminder.note)
                HStack(spacing: 4) {
                    ForEach(1...7, id: \.self) { d in
                        Toggle(dayNames[d - 1], isOn: dayBinding(d)).toggleStyle(.button)
                    }
                    Button("Tiap hari") { reminder.days = [1, 2, 3, 4, 5, 6, 7] }.buttonStyle(.link)
                    Button("Hari kerja") { reminder.days = [2, 3, 4, 5, 6] }.buttonStyle(.link)
                    Spacer()
                    Picker("Suara", selection: $reminder.sound) {
                        ForEach(systemSounds, id: \.self) { Text($0).tag($0) }
                    }
                    .frame(width: 170)
                }
            }
            .opacity(reminder.enabled ? 1 : 0.5)
        }
    }

    private var timeBinding: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: reminder.hour, minute: reminder.minute, second: 0, of: Date()) ?? Date() },
            set: { v in
                let c = Calendar.current.dateComponents([.hour, .minute], from: v)
                reminder.hour = c.hour ?? 0
                reminder.minute = c.minute ?? 0
            }
        )
    }

    private func dayBinding(_ d: Int) -> Binding<Bool> {
        Binding(
            get: { reminder.days.contains(d) },
            set: { on in
                if on {
                    if !reminder.days.contains(d) { reminder.days.append(d); reminder.days.sort() }
                } else {
                    reminder.days.removeAll { $0 == d }
                }
            }
        )
    }
}

// MARK: - To-do

struct TodoPage: View {
    @ObservedObject var store: Store
    let actions: AppActions
    @State private var newTitle = ""
    @State private var daily = false

    var body: some View {
        let today = Store.todayKey
        let open = store.config.todos.filter { !$0.isDone(today: today) }
        let done = store.config.todos.filter { $0.isDone(today: today) }
        return PageScroll("To-do", subtitle: "Centang langsung dari Touch Bar: ketuk ikon jam → To-do.") {
            Card {
                HStack {
                    TextField("Tulis to-do baru lalu tekan Enter", text: $newTitle)
                        .onSubmit(add)
                    Toggle("Ulang setiap hari", isOn: $daily)
                    Button("Tambah", action: add).disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            Card("Belum selesai (\(open.count))", icon: "circle") {
                if open.isEmpty { Text("Semua beres").foregroundColor(.secondary) }
                ForEach(open) { t in row(t, today: today) }
            }
            if !done.isEmpty {
                Card("Selesai (\(done.count))", icon: "checkmark.circle.fill") {
                    ForEach(done) { t in row(t, today: today) }
                    Button("Hapus yang sudah selesai") {
                        store.config.todos.removeAll { !$0.daily && $0.isDone(today: today) }
                    }
                    .padding(.top, 4)
                }
            }
            HStack {
                Button("Tampilkan di Touch Bar") { actions.showTouchBar(.todo) }
                Spacer()
            }
        }
    }

    private func row(_ t: TodoItem, today: String) -> some View {
        let isDone = t.isDone(today: today)
        return HStack(spacing: 10) {
            Button {
                if let i = store.config.todos.firstIndex(where: { $0.id == t.id }) {
                    store.config.todos[i].toggle(today: today)
                }
            } label: {
                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundColor(isDone ? .green : .secondary)
            }
            .buttonStyle(.plain)
            Text(t.title).strikethrough(isDone).foregroundColor(isDone ? .secondary : .primary)
            if t.daily { Badge(text: "setiap hari") }
            Spacer()
            Button(role: .destructive) {
                let id = t.id
                DispatchQueue.main.async { store.config.todos.removeAll { $0.id == id } }
            } label: { Image(systemName: "trash") }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 2)
    }

    private func add() {
        let s = newTitle.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty else { return }
        store.config.todos.append(TodoItem(title: s, daily: daily))
        newTitle = ""
    }
}

// MARK: - Sholat & Puasa

struct PrayerPage: View {
    @ObservedObject var store: Store
    let actions: AppActions

    var body: some View {
        let p = $store.config.prayer
        return PageScroll("Sholat & Puasa", subtitle: "Waktu sholat dihitung langsung di Mac (metode Kemenag RI), jadi tetap jalan tanpa internet.") {
            Card("Jadwal hari ini · \(store.config.prayer.city)", icon: "clock") {
                HStack(spacing: 10) {
                    ForEach(todayTimes) { row in
                        VStack(spacing: 4) {
                            Text(row.name).font(.caption).foregroundColor(.secondary)
                            Text(row.time).font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))
                    }
                }
                Text(Hijri.text(for: Date(), offset: store.config.prayer.hijriOffset)).foregroundColor(.secondary)
                Button("Tes banner Maghrib") { testMaghrib() }
            }

            Card("Pengaturan sholat", icon: "moon.stars.fill") {
                Toggle("Aktifkan pengingat waktu sholat", isOn: p.enabled)
                Toggle("Ikuti lokasi terkini (otomatis)", isOn: autoBinding)
                if store.config.prayer.autoLocation {
                    HStack {
                        Image(systemName: "location").foregroundColor(.neonCyan)
                        Text(locStatus)
                        Spacer()
                        Button("Perbarui lokasi") { actions.location?.refresh() }
                    }
                    Text("Waktu sholat & zona waktu menyesuaikan saat kamu pindah kota (dicek saat aplikasi dibuka & tiap 1 jam). Lokasi hanya dipakai untuk waktu sholat.")
                        .font(.caption).foregroundColor(.secondary)
                }
                Picker("Kota", selection: cityBinding) {
                    ForEach(CityPreset.all) { c in Text("\(c.name) (\(c.label))").tag(c.name) }
                    Text("Kustom").tag("Kustom")
                }
                .frame(maxWidth: 380)
                .disabled(store.config.prayer.autoLocation)
                HStack {
                    TextField("Nama kota", text: p.city)
                    TextField("Lintang", value: p.latitude, format: .number).frame(width: 110)
                    TextField("Bujur", value: p.longitude, format: .number).frame(width: 110)
                    TextField("UTC+", value: p.timezone, format: .number).frame(width: 60)
                    TextField("Zona", text: p.zoneLabel).frame(width: 70)
                }
                TextField("Nama panggilan untuk sapaan (mis. Azka)", text: p.userName)
                Stepper("Ingatkan \(store.config.prayer.minutesBefore) menit sebelum waktunya",
                        value: p.minutesBefore, in: 0...60)
                HStack {
                    Picker("Suara", selection: p.sound) {
                        ForEach(systemSounds, id: \.self) { Text($0).tag($0) }
                        if store.config.prayer.sound.hasPrefix("/") {
                            Text("Adzan: " + (store.config.prayer.sound as NSString).lastPathComponent)
                                .tag(store.config.prayer.sound)
                        }
                    }
                    .frame(maxWidth: 260)
                    Button("Pilih file adzan…") { pickAdhan() }
                }
            }

            Card("Puasa", icon: "moon.fill") {
                Toggle("Ingatkan puasa sunnah (Senin–Kamis, Ayyamul Bidh, Arafah, Asyura) malam sebelumnya",
                       isOn: p.puasaSunnah)
                Stepper("Jam pengingat malam: \(store.config.prayer.eveningHour):00", value: p.eveningHour, in: 17...23)
                Toggle("Mode Ramadhan otomatis (sahur, imsak, berbuka)", isOn: p.ramadhanMode)
                Stepper("Pengingat sahur: \(store.config.prayer.sahurMinutes) menit sebelum Subuh",
                        value: p.sahurMinutes, in: 20...120, step: 5)
                Stepper("Koreksi tanggal Hijriah: \(store.config.prayer.hijriOffset >= 0 ? "+" : "")\(store.config.prayer.hijriOffset) hari",
                        value: p.hijriOffset, in: -2...2)
                Text("Samakan dengan kalender Kemenag jika tanggal Hijriah berbeda 1 hari.")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
    }

    private struct PT: Identifiable { let name: String; let time: String; var id: String { name } }

    private var autoBinding: Binding<Bool> {
        Binding(get: { store.config.prayer.autoLocation },
                set: { on in
                    store.config.prayer.autoLocation = on
                    if on { actions.location?.refresh() }
                })
    }

    private var locStatus: String {
        let s = actions.location?.status ?? ""
        if !s.isEmpty { return s }
        return "Lokasi: \(store.config.prayer.city)"
    }

    private var todayTimes: [PT] {
        let calc = PrayerCalculator(settings: store.config.prayer)
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        f.timeZone = calc.timeZone
        return calc.times(for: Date()).map { PT(name: $0.0.rawValue, time: f.string(from: $0.1)) }
    }

    private func testMaghrib() {
        let p = store.config.prayer
        let calc = PrayerCalculator(settings: p)
        let f = DateFormatter(); f.dateFormat = "HH:mm"; f.timeZone = calc.timeZone
        let t = calc.times(for: Date()).first { $0.0 == .maghrib }?.1 ?? Date()
        actions.testItem(Scheduler.prayerItem(name: .maghrib, time: t, settings: p, formatter: f, key: "tes"))
    }

    private var cityBinding: Binding<String> {
        Binding(
            get: {
                CityPreset.all.contains { $0.name == store.config.prayer.city } ? store.config.prayer.city : "Kustom"
            },
            set: { name in
                guard let c = CityPreset.all.first(where: { $0.name == name }) else { return }
                var pr = store.config.prayer
                pr.city = c.name; pr.latitude = c.lat; pr.longitude = c.lon
                pr.timezone = c.tz; pr.zoneLabel = c.label
                store.config.prayer = pr
            }
        )
    }

    private func pickAdhan() {
        let panel = NSOpenPanel()
        panel.allowedFileTypes = ["mp3", "m4a", "wav", "aiff", "aif", "caf"]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let dest = store.directory.appendingPathComponent("adzan." + url.pathExtension)
        try? FileManager.default.removeItem(at: dest)
        if (try? FileManager.default.copyItem(at: url, to: dest)) != nil {
            store.config.prayer.sound = dest.path
        }
    }
}

// MARK: - Tasbih

struct TasbihPage: View {
    @ObservedObject var store: Store
    @ObservedObject var tasbih: TasbihModel
    let actions: AppActions

    var body: some View {
        PageScroll("Tasbih digital", subtitle: "Klik lingkaran atau tekan Spasi. Di Touch Bar: ketuk ikon jam → Tasbih.") {
            HStack(alignment: .top, spacing: 24) {
                Button(action: { tasbih.tap() }) {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(colors: [Color(red: 0.2, green: 0.5, blue: 0.3), .jagaNavy],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 240, height: 240)
                            .shadow(radius: 8)
                        VStack(spacing: 6) {
                            Text(tasbih.label).font(.title2.weight(.semibold))
                            Text(tasbih.countText).font(.system(size: 50, weight: .bold, design: .rounded)).monospacedDigit()
                        }
                        .foregroundColor(.white)
                    }
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.space, modifiers: [])

                VStack(alignment: .leading, spacing: 12) {
                    StatTile(icon: "sun.max.fill", title: "Hari ini", value: "\(tasbih.today)", sub: "\(tasbih.roundsToday) putaran selesai")
                    Toggle("Mode bebas (tanpa target 33-33-34)", isOn: $store.config.general.tasbihFree)
                    HStack {
                        Button("↺ Ulang hitungan") { tasbih.reset() }
                        Button("Buka di Touch Bar") { actions.showTouchBar(.tasbih) }
                    }
                }
                .frame(maxWidth: 320)
            }
        }
    }
}

// MARK: - Fokus

struct FocusPage: View {
    @ObservedObject var store: Store
    @ObservedObject var focus: FocusTimer
    @ObservedObject var sync: SyncService
    let router: Router
    let actions: AppActions

    var body: some View {
        PageScroll("Timer fokus", subtitle: "Teknik Pomodoro: fokus penuh, lalu istirahat singkat. Hitung mundurnya tampil di Touch Bar.") {
            ProGate(sync: sync, feature: "Timer fokus", router: router) {
                HStack(alignment: .center, spacing: 28) {
                    ZStack {
                        Circle().stroke(Color.primary.opacity(0.1), lineWidth: 14)
                        Circle()
                            .trim(from: 0, to: focus.running ? focus.progress : 0)
                            .stroke(focus.mode == .focus ? Color.orange : Color.green,
                                    style: StrokeStyle(lineWidth: 14, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        VStack {
                            Text(focus.running ? focus.modeLabel : "Siap")
                                .foregroundColor(.secondary)
                            Text(focus.running ? focus.timeText : String(format: "%02d:00", store.config.general.focusMinutes))
                                .font(.system(size: 46, weight: .bold, design: .rounded)).monospacedDigit()
                        }
                    }
                    .frame(width: 220, height: 220)

                    VStack(alignment: .leading, spacing: 12) {
                        if focus.running {
                            HStack {
                                Button { focus.togglePause() } label: {
                                    Label(focus.paused ? "Lanjutkan" : "Jeda", systemImage: focus.paused ? "play" : "pause")
                                }
                                Button { focus.stop() } label: { Label("Stop", systemImage: "stop") }
                            }
                        } else {
                            Button("Mulai fokus \(store.config.general.focusMinutes) menit") {
                                focus.start(.focus, minutes: store.config.general.focusMinutes)
                            }
                            .keyboardShortcut(.defaultAction)
                            Button("Istirahat \(store.config.general.breakMinutes) menit") {
                                focus.start(.rest, minutes: store.config.general.breakMinutes)
                            }
                        }
                        Stepper("Lama fokus: \(store.config.general.focusMinutes) menit",
                                value: $store.config.general.focusMinutes, in: 5...120, step: 5)
                        Stepper("Lama istirahat: \(store.config.general.breakMinutes) menit",
                                value: $store.config.general.breakMinutes, in: 1...30)
                        Text("Sesi selesai hari ini: \(focus.sessionsToday)").foregroundColor(.secondary)
                        Button("Buka di Touch Bar") { actions.showTouchBar(.focus) }
                    }
                }
            }
        }
    }
}

// MARK: - Pesan di Touch Bar

struct NotifPage: View {
    @ObservedObject var store: Store
    @ObservedObject var watcher: NotificationWatcher
    @ObservedObject var sync: SyncService
    let router: Router
    let actions: AppActions

    var body: some View {
        let n = $store.config.notifications
        return PageScroll("Pesan di Touch Bar", subtitle: "WhatsApp, Telegram, Mail, dan aplikasi lain tampil di Touch Bar, bukan melayang di layar.") {
            ProGate(sync: sync, feature: "Pesan di Touch Bar", router: router) {
                Card("Pengaturan", icon: "slider.horizontal.3") {
                    Toggle("Tampilkan notifikasi & pesan masuk di Touch Bar", isOn: n.enabled)
                    HStack {
                        Text("Lama tampil: \(Int(store.config.notifications.displaySeconds)) detik")
                        Slider(value: n.displaySeconds, in: 3...30, step: 1).frame(maxWidth: 260)
                    }
                    Toggle("Bunyikan suara saat pesan masuk", isOn: n.playSound)
                    TextField("Abaikan aplikasi (pisah koma, mis. Mail, Music)", text: n.excluded)
                    Button("Tes notifikasi") { actions.testNotif() }
                }
            }
            Card("Status izin", icon: "lock.shield") {
                statusView
            }
            Card("Supaya notifikasi tidak melayang lagi", icon: "bell.slash.fill") {
                Text("Cara cepat: nyalakan Fokus “Jangan Ganggu”. Banner melayang hilang, tapi pesan tetap tampil di Touch Bar.")
                Text("Per aplikasi: Pengaturan Sistem → Notifikasi → pilih aplikasi → gaya peringatan “Tidak Ada”, dan biarkan “Tampilkan di Pusat Notifikasi” menyala.")
                Button("Buka Pengaturan Notifikasi macOS") {
                    openURL("x-apple.systempreferences:com.apple.preference.notifications")
                }
            }
        }
    }

    @ViewBuilder private var statusView: some View {
        switch watcher.status {
        case .ok:
            Label("Terhubung ke Pusat Notifikasi macOS", systemImage: "checkmark.circle.fill").foregroundColor(.green)
        case .off:
            Label("Nonaktif", systemImage: "pause.circle")
        case .noAccess(let msg):
            VStack(alignment: .leading, spacing: 6) {
                Label("Butuh izin Akses Disk Penuh", systemImage: "exclamationmark.triangle.fill").foregroundColor(.orange)
                Text("Tambahkan “Jagaku” di Pengaturan Sistem → Privasi & Keamanan → Akses Disk Penuh, lalu buka ulang aplikasinya.")
                Text(msg).font(.caption).foregroundColor(.secondary)
                Button("Buka Akses Disk Penuh") {
                    openURL("x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
                }
            }
        }
    }
}

// MARK: - Akun & Sinkron

struct AccountPage: View {
    @ObservedObject var sync: SyncService
    @State private var wa = ""
    @State private var code = ""
    @State private var codeSent = false
    @State private var registerMode = false
    @State private var regName = ""
    @State private var password = ""
    @State private var oldPass = ""
    @State private var newPass = ""
    @State private var passMsg: String?
    @State private var linkCode = ""
    @State private var linkMsg: String?
    @State private var inviteCode: String?
    @State private var inviteRole = "ortu"
    @State private var busy = false
    @State private var error: String?
    @State private var name = ""
    @State private var confirmLogout = false
    @State private var info = SyncService.PayInfo()
    @State private var bill: SyncService.Payment?
    @State private var payError: String?
    @State private var copied = false
    @State private var regType = ""
    @AppStorage(UserType.key) private var userType = ""

    private static let dt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.dateFormat = "d MMM yyyy, HH:mm"
        return f
    }()

    var body: some View {
        PageScroll("Akun & Sinkron", subtitle: "Data disimpan di Mac dan otomatis dikirim ke cloud saat ada internet.") {
            if let acc = sync.account, sync.isLoggedIn {
                loggedIn(acc)
            } else {
                loginForm
            }
        }
    }

    private var loginForm: some View {
        Card(registerMode ? "Daftar akun baru" : "Masuk akun", icon: "person.badge.key") {
            Picker("", selection: $registerMode) {
                Text("Masuk").tag(false)
                Text("Daftar").tag(true)
            }
            .pickerStyle(.segmented)
            .frame(width: 220)
            VStack(alignment: .leading, spacing: 4) {
                Label("Sinkron jadwal & to-do ke semua perangkat", systemImage: "arrow.triangle.2.circlepath")
                Label("Data aman walaupun Mac rusak atau ganti perangkat", systemImage: "externaldrive.badge.checkmark")
                Label("Coba semua fitur Pro gratis 14 hari", systemImage: "star")
            }
            .font(.callout)
            .foregroundColor(.secondary)
            TextField("Nomor WhatsApp (mis. 0812xxxxxxx)", text: $wa).frame(maxWidth: 300)
            if registerMode {
                TextField("Nama panggilan", text: $regName).frame(maxWidth: 300)
                Text("Daftar sebagai").fontWeight(.semibold)
                typePicker($regType)
            }
            SecureField(registerMode ? "Buat kata sandi (min. 6 karakter)" : "Kata sandi", text: $password)
                .frame(maxWidth: 300)
                .onSubmit(submitPassword)
            HStack {
                Button(registerMode ? "Daftar" : "Masuk") { submitPassword() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(busy || wa.filter(\.isNumber).count < 9 || password.count < 6 || (registerMode && regType.isEmpty))
                if busy { ProgressView().scaleEffect(0.6) }
            }
            if let e = error { Text(e).foregroundColor(.red) }
        }
    }

    private func submitPassword() {
        guard !busy else { return }
        busy = true
        error = nil
        let finish: (String?) -> Void = { err in
            busy = false
            if let e = err { error = e } else { password = "" }
        }
        if registerMode {
            sync.register(wa: wa, name: regName, password: password, type: regType, done: finish)
        } else {
            sync.loginPassword(wa: wa, password: password, done: finish)
        }
    }

    private func typePicker(_ sel: Binding<String>) -> some View {
        HStack(spacing: 8) {
            ForEach(UserType.options, id: \.id) { o in
                let on = sel.wrappedValue == o.id
                Button { sel.wrappedValue = o.id } label: {
                    Label(o.label, systemImage: o.icon)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 10).fill(on ? Color.neonCyan.opacity(0.25) : Color.primary.opacity(0.05)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(on ? Color.neonCyan : Color.primary.opacity(0.15), lineWidth: on ? 1.5 : 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var typeCard: some View {
        Card("Saya menggunakan Jagaku sebagai", icon: "slider.horizontal.3") {
            typePicker(Binding(get: { userType }, set: { sync.setUserType($0) }))
            Text(userType.isEmpty ? "Pilih salah satu supaya tampilan jadwal, tugas dan pengingat disesuaikan."
                 : "Tampilan jadwal, tugas dan pengingat mengikuti pilihan ini. Data lama tetap tersimpan.")
                .font(.caption).foregroundColor(userType.isEmpty ? .orange : .secondary)
        }
    }

    private var familyCard: some View {
        let pelajar = userType == "pelajar"
        return Card(pelajar ? "Orang tua & guru" : "Keluarga & murid", icon: "person.3") {
            Text(pelajar ? "Sambungkan dengan orang tua atau gurumu supaya mereka bisa melihat jadwal, PR dan nilaimu."
                 : "Orang tua bisa memantau dan membuatkan jadwal anak. Guru bisa memberi PR/ujian ke semua murid dan melihat siapa yang sudah selesai.")
                .foregroundColor(.secondary)
            if !pelajar { memberSection }
            if userType != "wali" || !sync.managers.isEmpty { linkSection }
            if !pelajar {
                Text("Untuk melihat agenda dan membuatkan jadwal anak/murid secara lengkap, pakai tombol “Pantau & atur” (membuka versi web).")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .onAppear { sync.refreshLinks() }
    }

    @ViewBuilder private var memberSection: some View {
            ForEach(sync.members) { m in
                HStack {
                    Image(systemName: m.role == "guru" ? "graduationcap" : "person").foregroundColor(.neonCyan)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(m.name).fontWeight(.semibold)
                        Text((m.role == "guru" ? "Murid · " : "Anak · ") + m.detail).font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    Button("Pantau & atur") { openURL("https://jagapatner.my.id/pengingat/") }
                    Button("Lepas") { sync.removeLink(m.id) }
                }
            }
            HStack {
                Button { makeInvite("ortu") } label: { Label("Undang anak", systemImage: "person.badge.plus") }
                Button { makeInvite("guru") } label: { Label("Undang murid", systemImage: "graduationcap") }
            }
            if let c = inviteCode {
                HStack(spacing: 12) {
                    Text(c).font(.system(size: 26, weight: .bold, design: .monospaced))
                    VStack(alignment: .leading) {
                        Text(inviteRole == "guru" ? "Untuk murid · berlaku 30 hari, bisa banyak murid" : "Untuk anak · sekali pakai, berlaku 7 hari")
                        Text("Di HP/Mac mereka: Jagaku → Akun → masukkan kode ini.").font(.caption).foregroundColor(.secondary)
                    }
                    Button("Salin") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(c, forType: .string)
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))
            }
            Divider()
    }

    @ViewBuilder private var linkSection: some View {
            Text("Masukkan kode dari orang tua/guru").fontWeight(.semibold)
            HStack {
                TextField("Kode, mis. K7XQ2M", text: $linkCode).frame(maxWidth: 180)
                Button("Sambungkan") {
                    linkMsg = nil
                    sync.joinLink(code: linkCode) { msg in linkMsg = msg; linkCode = "" }
                }
                .disabled(linkCode.trimmingCharacters(in: .whitespaces).count < 4)
            }
            ForEach(sync.managers) { g in
                HStack {
                    Text("Dipantau oleh \(g.name) (\(g.role == "guru" ? "guru" : "orang tua"))")
                    Spacer()
                    Button("Lepas") { sync.removeLink(g.id) }
                }
            }
            if let m = linkMsg { Text(m).foregroundColor(.neonCyan) }
    }

    private func makeInvite(_ role: String) {
        inviteRole = role
        linkMsg = nil
        sync.createInvite(role: role) { code, err in
            if let c = code { inviteCode = c } else { linkMsg = err }
        }
    }

    private func passwordCard(_ acc: Account) -> some View {
        Card(acc.hasPass ? "Ganti kata sandi" : "Buat kata sandi", icon: "key") {
            if !acc.hasPass {
                Text("Akunmu belum punya kata sandi. Buat sekarang supaya bisa masuk di HP atau Mac lain.")
                    .foregroundColor(.secondary)
            }
            HStack {
                if acc.hasPass {
                    SecureField("Kata sandi lama", text: $oldPass).frame(maxWidth: 200)
                }
                SecureField("Kata sandi baru (min. 6)", text: $newPass).frame(maxWidth: 220)
                Button("Simpan") {
                    passMsg = nil
                    sync.setPassword(old: oldPass, new: newPass) { err in
                        passMsg = err ?? "Kata sandi tersimpan"
                        if err == nil { oldPass = ""; newPass = "" }
                    }
                }
                .disabled(newPass.count < 6)
            }
            if let m = passMsg { Text(m).foregroundColor(m == "Kata sandi tersimpan" ? .neonGreen : .red) }
        }
    }

    private func loggedIn(_ acc: Account) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Card("Profil", icon: "person.crop.circle.fill") {
                HStack {
                    TextField("Nama panggilan", text: $name)
                        .frame(maxWidth: 260)
                        .onAppear { name = acc.name }
                    Button("Simpan") { sync.setName(name) }.disabled(name == acc.name)
                }
                Text("WhatsApp: \(acc.waDisplay)").foregroundColor(.secondary)
                HStack {
                    Badge(text: acc.planLabel, color: acc.isPro ? .green : .orange)
                    if acc.plan == "trial", let u = acc.planUntil {
                        Text("sampai \(Self.dt.string(from: u))").font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()

                }
            }
            typeCard
            if userType != "pekerja" { familyCard }
            passwordCard(acc)
            if acc.plan != "lifetime" { upgradeCard }
            Card("Sinkron", icon: "icloud.fill") {
                HStack {
                    Image(systemName: sync.isOnline ? "wifi" : "wifi.slash")
                        .foregroundColor(sync.isOnline ? .green : .orange)
                    Text(statusText)
                    Spacer()
                    Button("Sinkron sekarang") { sync.syncNow() }.disabled(!sync.isOnline)
                }
                if let d = sync.lastSync {
                    Text("Terakhir sinkron: \(Self.dt.string(from: d))").font(.caption).foregroundColor(.secondary)
                }
                if sync.pendingCount > 0 {
                    Text("\(sync.pendingCount) perubahan disimpan di Mac, akan dikirim saat tersambung internet.")
                        .font(.caption).foregroundColor(.orange)
                }
            }
            Card("Perangkat", icon: "laptopcomputer.and.iphone") {
                if sync.devices.isEmpty { Text("Memuat…").foregroundColor(.secondary) }
                ForEach(sync.devices) { d in
                    HStack {
                        Image(systemName: d.platform == "mac" ? "laptopcomputer" : "iphone")
                        Text(d.label.isEmpty ? "Perangkat" : d.label)
                        if d.isThis { Badge(text: "Mac ini", color: .green) }
                        Spacer()
                        if let s = d.lastSeen {
                            Text(Self.dt.string(from: s)).font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
                Text("Perangkat yang paling lama tidak dipakai otomatis keluar bila lebih dari 3.")
                    .font(.caption).foregroundColor(.secondary)
            }
            .onAppear { sync.refreshDevices() }
            HStack {
                Spacer()
                Button("Keluar dari akun") { confirmLogout = true }
            }
        }
        .alert(isPresented: $confirmLogout) {
            Alert(title: Text("Keluar dari akun?"),
                  message: Text("Jadwal tetap tersimpan di Mac ini, tapi tidak tersinkron lagi sampai kamu masuk kembali."),
                  primaryButton: .destructive(Text("Keluar")) { sync.logout() },
                  secondaryButton: .cancel(Text("Batal")))
        }
    }

    private static func rupiah(_ n: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = "."
        return "Rp " + (f.string(from: NSNumber(value: n)) ?? "\(n)")
    }

    private var upgradeCard: some View {
        Card("Upgrade ke Pro", icon: "star") {
            Text("Buka semua fitur: pesan di Touch Bar, tasbih & timer fokus di Touch Bar, dan dukungan prioritas.")
                .foregroundColor(.secondary)
            HStack(spacing: 12) {
                ForEach(info.plans, id: \.plan) { pl in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(pl.label).font(.headline)
                        Text(Self.rupiah(pl.price)).font(.system(size: 24, weight: .heavy, design: .rounded))
                            .foregroundColor(.jagaGold).neonGlow(.jagaGold, radius: 8)
                        Button("Pilih") {
                            payError = nil
                            sync.requestUpgrade(plan: pl.plan) { p, i, err in
                                if let e = err { payError = e } else { bill = p; info = i }
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).stroke(Color.neonPurple.opacity(0.6)))
                }
            }
            if let b = bill {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Kode tagihan").foregroundColor(.secondary)
                        Text(b.code).font(.system(size: 22, weight: .heavy, design: .monospaced))
                            .foregroundColor(.neonCyan).neonGlow(.neonCyan, radius: 8)
                        Text("· \(b.planLabel) · \(Self.rupiah(b.amount))").font(.headline)
                    }
                    Text(info.payInfo.isEmpty ? "Info pembayaran belum diatur JAGA. Hubungi JAGA lewat WhatsApp." : info.payInfo)
                        .textSelection(.enabled)
                    HStack {
                        if !info.ownerWA.isEmpty {
                            Button("Kirim bukti lewat WhatsApp") {
                                let msg = "Halo JAGA, saya sudah bayar Jagaku \(b.planLabel). Kode: \(b.code), WA akun: \(sync.account?.waDisplay ?? "")"
                                let wa = info.ownerWA.filter(\.isNumber)
                                let num = wa.hasPrefix("0") ? "62" + wa.dropFirst() : wa
                                openURL("https://wa.me/\(num)?text=" + (msg.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""))
                            }
                        }
                        Button(copied ? "Tersalin" : "Salin kode") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(b.code, forType: .string)
                            copied = true
                        }
                    }
                    Text("Setelah JAGA mengonfirmasi, akunmu otomatis jadi Pro (tunggu sinkron atau klik “Sinkron sekarang”).")
                        .font(.caption).foregroundColor(.secondary)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.neonPurple.opacity(0.12)))
            }
            if let e = payError { Text(e).foregroundColor(.red) }
        }
        .onAppear { sync.payInfo { info = $0 } }
    }

    private var statusText: String {
        if !sync.isOnline { return "Offline — perubahan disimpan dulu di Mac" }
        switch sync.phase {
        case .syncing: return "Menyinkron…"
        case .offline: return "Offline"
        case .error(let m): return m
        case .idle: return "Tersinkron"
        }
    }

    private func sendCode() {
        busy = true
        error = nil
        sync.sendCode(wa: wa) { err in
            busy = false
            if let e = err { error = e } else { codeSent = true }
        }
    }

    private func login() {
        guard code.filter(\.isNumber).count == 6 else { return }
        busy = true
        error = nil
        sync.login(wa: wa, code: code) { err in
            busy = false
            if let e = err { error = e } else { code = ""; codeSent = false }
        }
    }
}

// MARK: - Pengaturan

struct SettingsPage: View {
    @ObservedObject var store: Store
    @State private var launchAtLogin = false

    var body: some View {
        let g = $store.config.general
        return PageScroll("Pengaturan") {
            Card("Tampilan", icon: "macwindow") {
                ThemePicker()
                Toggle("Tampilkan ikon di Dock", isOn: g.showInDock)
                Toggle("Buka jendela ini saat aplikasi dimulai", isOn: g.openWindowOnLaunch)
                Toggle("Tampilkan juga banner di layar (untuk Mac tanpa Touch Bar)", isOn: g.screenBanner)
                if #available(macOS 13.0, *) {
                    Toggle("Jalankan otomatis saat Mac dinyalakan", isOn: $launchAtLogin)
                        .onAppear { launchAtLogin = SMAppService.mainApp.status == .enabled }
                        .onChange(of: launchAtLogin) { on in
                            if on { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
                        }
                }
            }
            Card("Widget desktop", icon: "square.grid.2x2") {
                Toggle("Widget waktu sholat", isOn: g.widgetPrayer)
                Toggle("Widget hari ini (jadwal & tugas)", isOn: g.widgetToday)
                Picker("Warna", selection: g.widgetTheme) {
                    ForEach(WidgetTheme.allCases, id: \.rawValue) { t in Text(t.label).tag(t.rawValue) }
                }.frame(maxWidth: 360)
                Picker("Ukuran widget sholat", selection: g.widgetPrayerScale) {
                    ForEach(WidgetSizes.all, id: \.value) { s in Text(s.label).tag(s.value) }
                }.pickerStyle(.segmented).frame(maxWidth: 420)
                Picker("Ukuran widget hari ini", selection: g.widgetTodayScale) {
                    ForEach(WidgetSizes.all, id: \.value) { s in Text(s.label).tag(s.value) }
                }.pickerStyle(.segmented).frame(maxWidth: 420)
                Toggle("Animasi halus (latar bergerak, ikon mengambang)", isOn: g.widgetAnimate)
                Text("Widget menempel di desktop seperti widget Kalender. Geser untuk memindahkan, klik untuk membuka Jagaku, klik kanan untuk menyembunyikan.")
                    .font(.caption).foregroundColor(.secondary)
            }
            Card("Touch Bar", icon: "rectangle.and.hand.point.up.left.fill") {
                HStack {
                    Text("Lebar banner: \(Int(store.config.general.bannerWidth)) pt")
                    Slider(value: g.bannerWidth, in: 500...1000, step: 10).frame(maxWidth: 300)
                }
                Text("Kecilkan kalau tombol “Oke” atau tombol tutup terpotong di Touch Bar.").font(.caption).foregroundColor(.secondary)
                HStack {
                    Text("Alarm tampil maksimal: \(Int(store.config.general.alarmSeconds)) detik")
                    Slider(value: g.alarmSeconds, in: 10...300, step: 10).frame(maxWidth: 300)
                }
            }
            Card("Data", icon: "folder.fill") {
                Text("Disimpan di: \(store.directory.path)").font(.caption).textSelection(.enabled)
                Button("Buka folder data") { NSWorkspace.shared.open(store.directory) }
            }
            Card("Tentang", icon: "info.circle.fill") {
                Text("\(JagaInfo.appName) \(JagaInfo.version) · dibuat oleh JAGA")
                Button("Kunjungi jagapatner.my.id") { openURL(JagaInfo.website) }.buttonStyle(.link)
            }
        }
    }
}


struct ThemePicker: View {
    @AppStorage(JagaTheme.key) private var theme = ""
    var body: some View {
        Picker("Tema", selection: $theme) {
            Text("Natural").tag("")
            Text("Jarvis (gelap, futuristik)").tag("jarvis")
        }
        .pickerStyle(.segmented)
    }
}
