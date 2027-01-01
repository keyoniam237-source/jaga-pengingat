import SwiftUI
import AppKit
import ServiceManagement

// MARK: - Jadwal & Alarm

enum AlarmStyle {
    static var blue: Color { JagaTheme.jarvis ? .cahaya : Color(red: 0.20, green: 0.45, blue: 0.86) }
    static var teal: Color { JagaTheme.jarvis ? .neonGreen : Color(red: 0.05, green: 0.55, blue: 0.47) }
    static var violet: Color { JagaTheme.jarvis ? .neonPurple : Color(red: 0.49, green: 0.33, blue: 0.85) }
    static var amber: Color { JagaTheme.jarvis ? .emasJ : Color(red: 0.93, green: 0.58, blue: 0.16) }
    static var rose: Color { JagaTheme.jarvis ? .merahJ : Color(red: 0.90, green: 0.30, blue: 0.40) }
    /// Kategori cepat: emoji, nama, warna
    static var kategori: [(emoji: String, name: String, color: Color)] { [
        ("📌", "Umum", blue), ("💼", "Kerja", Color(red: 0.25, green: 0.50, blue: 0.95)), ("🕌", "Ibadah", teal),
        ("🏋️", "Olahraga", amber), ("📚", "Belajar", violet), ("🍽️", "Makan", Color(red: 0.85, green: 0.45, blue: 0.25)),
        ("💊", "Kesehatan", rose), ("🛏️", "Tidur", Color(red: 0.35, green: 0.40, blue: 0.75)), ("⭐️", "Penting", Color(red: 0.95, green: 0.70, blue: 0.10)),
    ].map { JagaTheme.jarvis ? ($0.0, $0.1, $0.0 == "⭐️" ? .emasJ : .cahaya) : $0 } }
    static func color(_ emoji: String) -> Color { kategori.first { $0.emoji == emoji }?.color ?? blue }
    /// Ikon garis yang sama dengan menu Jagaku. Emoji tetap disimpan sebagai data (untuk sinkron HP).
    static func icon(_ emoji: String) -> String {
        let e = emoji.replacingOccurrences(of: "\u{FE0F}", with: "")
        let peta = ["📌": "pin", "💼": "briefcase", "🕌": "moon.stars", "🏋": "flame", "📚": "book",
                    "🍽": "cup.and.saucer", "💊": "pills", "🛏": "bed.double", "⭐": "star", "💧": "drop"]
        return peta[e] ?? "alarm"
    }
    static let fKey: DateFormatter = { let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "id_ID"); f.dateFormat = "yyyy-MM-dd"; return f }()
    static let fDay: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "id_ID"); f.dateFormat = "EEEE, d MMM yyyy"; return f }()

    static let fTgl: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "id_ID"); f.dateFormat = "d MMM"; return f }()

    static func ulang(_ r: Reminder) -> String {
        if let d = r.date, let x = fKey.date(from: d) { return "Sekali · " + fDay.string(from: x) }
        let d = Set(r.days)
        if d.count == 7 { return "Setiap hari" }
        if d == [2, 3, 4, 5, 6] { return "Hari kerja (Sen–Jum)" }
        if d == [1, 7] { return "Akhir pekan" }
        if d.isEmpty { return "Tidak berulang" }
        return r.days.sorted().map { dayNames[$0 - 1] }.joined(separator: ", ")
    }

    /// Jadwal sekali yang tanggalnya sudah lewat
    static func lewat(_ r: Reminder, now: Date = Date()) -> Bool {
        guard let d = r.date else { return false }
        let k = fKey.string(from: now)
        if d < k { return true }
        if d == k { let c = Calendar.current.dateComponents([.hour, .minute], from: now); return r.hour * 60 + r.minute < (c.hour ?? 0) * 60 + (c.minute ?? 0) }
        return false
    }

    /// Kapan alarm ini berbunyi berikutnya
    static func berikutnya(_ r: Reminder, after now: Date = Date()) -> Date? {
        guard r.enabled else { return nil }
        let cal = Calendar.current
        if let d = r.date, let day = fKey.date(from: d) {
            let t = cal.date(bySettingHour: r.hour, minute: r.minute, second: 0, of: day)
            return t.flatMap { $0 > now ? $0 : nil }
        }
        for i in 0..<8 {
            guard let day = cal.date(byAdding: .day, value: i, to: cal.startOfDay(for: now)),
                  r.days.contains(cal.component(.weekday, from: day)),
                  let t = cal.date(bySettingHour: r.hour, minute: r.minute, second: 0, of: day), t > now else { continue }
            return t
        }
        return nil
    }

    static func sisa(_ d: Date, from now: Date = Date()) -> String {
        let m = Int(d.timeIntervalSince(now) / 60)
        if m < 1 { return "sebentar lagi" }
        if m < 60 { return "\(m) menit lagi" }
        let h = m / 60
        if h < 24 { return m % 60 == 0 ? "\(h) jam lagi" : "\(h) jam \(m % 60) menit lagi" }
        return "\(h / 24) hari lagi"
    }
}

struct SchedulePage: View {
    @ObservedObject var store: Store
    let actions: AppActions
    @State private var filter = "semua"
    @State private var form: Reminder?
    @State private var formBaru = false

    private struct Isi: Identifiable { let id: UUID }

    var body: some View {
        let all = store.config.reminders.sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
        let now = Date()
        let wd = Calendar.current.component(.weekday, from: now)
        let todayKey = AlarmStyle.fKey.string(from: now)
        let shown = all.filter {
            switch filter {
            case "hari": return $0.date.map { $0 == todayKey } ?? $0.days.contains(wd)
            case "sekali": return $0.date != nil
            case "ulang": return $0.date == nil
            default: return true
            }
        }
        let next = all.compactMap { r in AlarmStyle.berikutnya(r, after: now).map { (r, $0) } }.min { $0.1 < $1.1 }
        let hariIni = all.filter { $0.enabled && ($0.date.map { $0 == todayKey } ?? $0.days.contains(wd)) }.count

        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        TeksSandi("Jadwal & Alarm").font(.jaga(size: 34, weight: .bold))
                        Text(Azan.tanpaTouchBar ? "Saat jamnya tiba, layar menampilkan pengingat dan berbunyi sampai kamu tekan Oke." : "Saat jamnya tiba, Touch Bar jadi banner pengingat dan berbunyi sampai kamu tekan Oke.")
                            .font(.jaga(size: 13.5)).foregroundColor(.redup)
                    }
                    Spacer()
                    Button { formBaru = true; form = Reminder(hour: nextHour(), minute: 0, emoji: "📌", title: "") } label: {
                        HStack(spacing: 6) { Image(systemName: "plus"); Text("Jadwal baru") }
                            .font(.jaga(size: 14, weight: .semibold)).foregroundColor(.tinta)
                            .padding(.horizontal, 16).padding(.vertical, 9)
                            .background(Kapsul().fill(AlarmStyle.blue))
                            .shadow(color: AlarmStyle.blue.opacity(0.35), radius: 8, y: JagaTheme.jarvis ? 0 : 3)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut("n", modifiers: .command)
                }

                TimelineView(.periodic(from: Date(), by: 30)) { ctx in
                    HStack(spacing: 14) {
                        nextCard(next.map { ($0.0, $0.1) }, now: ctx.date)
                        stat("\(all.filter { $0.enabled }.count)", "alarm aktif", "alarm.fill", AlarmStyle.blue)
                        stat("\(hariIni)", "berbunyi hari ini", "sun.max.fill", AlarmStyle.amber)
                    }
                    .frame(height: 112)
                }

                HStack(spacing: 8) {
                    chip("semua", "Semua", all.count)
                    chip("hari", "Hari ini", nil)
                    chip("ulang", "Berulang", nil)
                    chip("sekali", "Sekali", nil)
                    Spacer()
                }

                if shown.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "alarm").font(.jaga(size: 34, weight: .light)).foregroundColor(.redup)
                        Text(all.isEmpty ? "Belum ada jadwal" : "Tidak ada jadwal di filter ini").font(.jaga(size: 16, weight: .semibold))
                        Text("Klik “Jadwal baru”, atau bilang ke Jagaku: “buat jadwal besok jam 9 untuk rapat”.")
                            .font(.jaga(size: 13)).foregroundColor(.redup)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 40)
                    .background(PanelBG(20))
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(shown.enumerated()), id: \.element.id) { i, r in
                            if i > 0 { Divider().padding(.leading, 20) }
                            AlarmRow(reminder: binding(r.id), onOpen: { formBaru = false; form = r },
                                     onTest: { actions.testItem(r.agendaItem(on: Date())) },
                                     onDelete: { hapus(r.id) })
                                .muncul(jika: i < 12)
                        }
                    }
                    .background(PanelBG(20))
                }
            }
            .padding(28)
            .frame(maxWidth: 980, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color.neonLatar)
        .sheet(item: Binding(get: { form.map { Isi(id: $0.id) } }, set: { if $0 == nil { form = nil } })) { _ in
            if let f = form {
                ReminderForm(draft: f, baru: formBaru,
                             onSave: { r, keTugas, penting in simpan(r, keTugas: keTugas, penting: penting); form = nil },
                             onDelete: { hapus(f.id); form = nil },
                             onTest: { actions.testItem($0.agendaItem(on: Date())) },
                             onCancel: { form = nil })
            }
        }
    }

    private func nextHour() -> Int { (Calendar.current.component(.hour, from: Date()) + 1) % 24 }

    private func binding(_ id: UUID) -> Binding<Reminder> {
        Binding(get: { store.config.reminders.first { $0.id == id } ?? Reminder() },
                set: { v in if let i = store.config.reminders.firstIndex(where: { $0.id == id }) { store.config.reminders[i] = v } })
    }

    private func hapus(_ id: UUID) { DispatchQueue.main.async { store.config.reminders.removeAll { $0.id == id } } }

    private func simpan(_ r: Reminder, keTugas: Bool, penting: Bool) {
        if let i = store.config.reminders.firstIndex(where: { $0.id == r.id }) { store.config.reminders[i] = r }
        else { store.config.reminders.append(r) }
        if keTugas {
            var t = TodoItem(title: r.title.isEmpty ? "Jadwal" : r.title)
            t.important = penting
            t.due = r.date.map { "\($0) \(r.timeText)" } ?? ""
            store.config.todos.insert(t, at: 0)
        }
    }

    private func nextCard(_ n: (Reminder, Date)?, now: Date) -> some View {
        let c = n.map { AlarmStyle.color($0.0.emoji) } ?? AlarmStyle.blue
        return HStack(spacing: 16) {
            Group {
                if JagaTheme.jarvis { IkonHologram(symbol: "alarm", size: 56, warna: .emasJ) } else {
                    ZStack { Circle().fill(Color.white.opacity(0.18)); Image(systemName: "alarm.fill").font(.system(size: 22)).foregroundColor(.white) }.frame(width: 52, height: 52)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("ALARM BERIKUTNYA").font(.jaga(size: 10.5, weight: .bold)).tracking(1).foregroundColor(.white.opacity(0.75))
                if let n = n {
                    Text(n.0.title.isEmpty ? "Jadwal" : n.0.title).font(.jaga(size: 19, weight: .bold)).foregroundColor(.white).lineLimit(1)
                    Text("\(n.0.timeText.replacingOccurrences(of: ":", with: ".")) · \(AlarmStyle.sisa(n.1, from: now))")
                        .font(.jaga(size: 13.5, weight: .medium)).foregroundColor(.white.opacity(0.9))
                } else {
                    Text("Tidak ada alarm aktif").font(.jaga(size: 18, weight: .bold)).foregroundColor(.white)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Group {
            if JagaTheme.jarvis { PanelBG(aksen: .emasJ, nyala: true) } else {
                RoundedRectangle(cornerRadius: 20, style: .continuous).fill(LinearGradient(colors: [c, c.opacity(0.72)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: c.opacity(0.3), radius: 10, y: 4)
            }
        })
        .muncul()
    }

    private func stat(_ v: String, _ label: String, _ icon: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon).font(.jaga(size: 15)).foregroundColor(c)
            Spacer(minLength: 0)
            Text(v).font(.jaga(size: 28, weight: .bold, design: .rounded))
            Text(label).font(.jaga(size: 12.5)).foregroundColor(.redup)
        }
        .padding(16)
        .frame(width: 160, alignment: .leading).frame(maxHeight: .infinity)
        .background(PanelBG(20))
        .muncul()
    }

    private func chip(_ id: String, _ t: String, _ n: Int?) -> some View {
        let on = filter == id
        return Button { withAnimation(.easeOut(duration: 0.15)) { filter = id } } label: {
            HStack(spacing: 5) {
                Text(t)
                if let n = n { Text("\(n)").foregroundColor(on ? .tinta.opacity(0.8) : .secondary) }
            }
            .font(.jaga(size: 13, weight: .semibold))
            .foregroundColor(on ? .tinta : .primary)
            .padding(.horizontal, 14).padding(.vertical, 7)
            .background(Kapsul().fill(on ? AlarmStyle.blue : Color.neonCard))
            .overlay(Kapsul().stroke(on ? .clear : Color.primary.opacity(0.08), lineWidth: 1))
        }.buttonStyle(.plain)
    }
}

/// Kotak ikon kategori, gaya yang sama dengan ikon menu Jagaku.
struct KategoriIcon: View {
    let emoji: String
    var size: CGFloat = 44
    var body: some View {
        if JagaTheme.jarvis { IkonHologram(symbol: AlarmStyle.icon(emoji), size: size, warna: AlarmStyle.color(emoji)) } else { biasa }
    }
    private var biasa: some View {
        let c = AlarmStyle.color(emoji)
        let kotak = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
        return ZStack {
            kotak.fill(LinearGradient(colors: [c.opacity(0.95), c.opacity(0.70)], startPoint: .topLeading, endPoint: .bottomTrailing))
            kotak.strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
            Image(systemName: AlarmStyle.icon(emoji)).font(.system(size: size * 0.44, weight: .medium)).foregroundColor(.white)
        }
        .frame(width: size, height: size)
    }
}

/// Satu baris alarm, gaya aplikasi Jam: jam besar, judul, pengulangan, sakelar.
struct AlarmRow: View {
    @Binding var reminder: Reminder
    let onOpen: () -> Void
    let onTest: () -> Void
    let onDelete: () -> Void
    @State private var hover = false

    var body: some View {
        let r = reminder
        let c = AlarmStyle.color(r.emoji)
        let selesai = AlarmStyle.lewat(r)
        HStack(spacing: 16) {
            KategoriIcon(emoji: r.emoji, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(r.timeText.replacingOccurrences(of: ":", with: "."))
                        .font(.jaga(size: 30, weight: .light, design: .rounded)).monospacedDigit()
                    Text(r.title.isEmpty ? "Jadwal" : r.title).font(.jaga(size: 15, weight: .semibold)).lineLimit(1)
                }
                HStack(spacing: 6) {
                    Image(systemName: r.date == nil ? "repeat" : "calendar").font(.jaga(size: 10.5))
                    Text(AlarmStyle.ulang(r))
                    if selesai { Text("· Selesai").foregroundColor(AlarmStyle.teal) }
                    if !r.message.isEmpty { Text("· " + r.message).lineLimit(1) }
                }
                .font(.jaga(size: 12.5)).foregroundColor(.redup)
            }
            Spacer(minLength: 8)
            if r.title.hasPrefix("Belanja") {
                Button { NotificationCenter.default.post(name: .jagaBukaBelanja, object: nil) } label: {
                    Label("Centang barang", systemImage: "checklist").font(.jaga(size: 12.5, weight: .semibold))
                        .foregroundColor(AlarmStyle.blue).padding(.horizontal, 12).padding(.vertical, 7)
                        .background(Kapsul().fill(AlarmStyle.blue.opacity(0.12)))
                }.buttonStyle(.plain).help("Buka daftar belanja, centang barang satu per satu")
            }
            TombolMisi(r: r)
            if hover {
                HStack(spacing: 6) {
                    iconBtn("play.fill", "Tes bunyi dan banner", onTest)
                    iconBtn("pencil", "Ubah", onOpen)
                    iconBtn("trash", "Hapus", onDelete, tint: AlarmStyle.rose)
                }.transition(.opacity)
            }
            Toggle("", isOn: $reminder.enabled).labelsHidden().toggleStyle(.switch)
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
        .opacity(reminder.enabled && !selesai ? 1 : 0.5)
        .background(hover ? Color.primary.opacity(0.03) : .clear)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hover = h } }
    }

    private func iconBtn(_ s: String, _ help: String, _ a: @escaping () -> Void, tint: Color = .secondary) -> some View {
        Button(action: a) {
            Image(systemName: s).font(.jaga(size: 11.5, weight: .semibold)).foregroundColor(tint)
                .frame(width: 30, height: 30).background(Circle().fill(Color.primary.opacity(0.06)))
        }.buttonStyle(.plain).help(help)
    }
}

/// Form tambah / ubah jadwal.
struct ReminderForm: View {
    @State var draft: Reminder
    let baru: Bool
    let onSave: (Reminder, Bool, Bool) -> Void
    let onDelete: () -> Void
    let onTest: (Reminder) -> Void
    let onCancel: () -> Void

    @State private var mode = "ulang"       // ulang | sekali
    @State private var tanggal = Date()
    @State private var keTugas = false
    @State private var penting = false
    @State private var siap = false

    init(draft: Reminder, baru: Bool, onSave: @escaping (Reminder, Bool, Bool) -> Void, onDelete: @escaping () -> Void,
         onTest: @escaping (Reminder) -> Void, onCancel: @escaping () -> Void) {
        _draft = State(initialValue: draft)
        self.baru = baru; self.onSave = onSave; self.onDelete = onDelete; self.onTest = onTest; self.onCancel = onCancel
        _mode = State(initialValue: draft.date == nil ? "ulang" : "sekali")
        _tanggal = State(initialValue: draft.date.flatMap { AlarmStyle.fKey.date(from: $0) } ?? Date())
    }

    var body: some View {
        let c = AlarmStyle.color(draft.emoji)
        VStack(spacing: 0) {
            // Kepala: jam besar
            VStack(spacing: 6) {
                Text(baru ? "JADWAL BARU" : "UBAH JADWAL").font(.jaga(size: 11, weight: .bold)).tracking(1.2).foregroundColor(.white.opacity(0.8))
                HStack(spacing: 4) {
                    stepper(value: $draft.hour, range: 0...23)
                    Text(":").font(.jaga(size: 52, weight: .light, design: .rounded)).foregroundColor(.white.opacity(0.8)).offset(y: -4)
                    stepper(value: $draft.minute, range: 0...59, step: 5)
                }
                Text(ringkas).font(.jaga(size: 13, weight: .medium)).foregroundColor(.white.opacity(0.9))
            }
            .frame(maxWidth: .infinity).padding(.vertical, 20)
            .background(LinearGradient(colors: JagaTheme.jarvis ? [Color.cahaya.opacity(0.16), Color.cahaya.opacity(0.03)] : [c, c.opacity(0.75)], startPoint: .top, endPoint: .bottom))
            .overlay(alignment: .bottom) { if JagaTheme.jarvis { Rectangle().fill(Color.cahaya.opacity(0.5)).frame(height: 1) } }

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    field("Judul") {
                        TextField("mis. Rapat klien, Minum obat, Gym", text: $draft.title)
                            .textFieldStyle(.plain).font(.jaga(size: 16, weight: .medium))
                            .padding(12).background(box)
                    }
                    field("Jam tepat") {
                        DatePicker("", selection: Binding(
                            get: { Calendar.current.date(bySettingHour: draft.hour, minute: draft.minute, second: 0, of: Date()) ?? Date() },
                            set: { v in let x = Calendar.current.dateComponents([.hour, .minute], from: v); draft.hour = x.hour ?? 0; draft.minute = x.minute ?? 0 }),
                                   displayedComponents: .hourAndMinute).labelsHidden().datePickerStyle(.field).frame(width: 110, alignment: .leading)
                    }
                    field("Kategori") {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                            ForEach(AlarmStyle.kategori, id: \.emoji) { k in
                                let on = draft.emoji == k.emoji
                                Button { draft.emoji = k.emoji } label: {
                                    HStack(spacing: 8) { KategoriIcon(emoji: k.emoji, size: 26); Text(k.name).font(.jaga(size: 12.5, weight: .semibold)); Spacer(minLength: 0) }
                                        .padding(.horizontal, 10).padding(.vertical, 8)
                                        .background(RoundedRectangle(cornerRadius: .sudut(10), style: .continuous).fill(on ? k.color.opacity(0.18) : Color.primary.opacity(0.04)))
                                        .overlay(RoundedRectangle(cornerRadius: .sudut(10), style: .continuous).stroke(on ? k.color : .clear, lineWidth: 1.5))
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                    field("Pengulangan") {
                        VStack(alignment: .leading, spacing: 10) {
                            Picker("", selection: $mode) {
                                Text("Berulang").tag("ulang"); Text("Sekali di tanggal").tag("sekali")
                            }.pickerStyle(.segmented).labelsHidden()
                            if mode == "sekali" {
                                DatePicker("Tanggal", selection: $tanggal, in: Calendar.current.startOfDay(for: Date())..., displayedComponents: .date)
                                    .datePickerStyle(.field)
                            } else {
                                HStack(spacing: 6) {
                                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { d in
                                        let on = draft.days.contains(d)
                                        Button {
                                            if on { draft.days.removeAll { $0 == d } } else { draft.days.append(d); draft.days.sort() }
                                        } label: {
                                            Text(dayNames[d - 1]).font(.jaga(size: 12.5, weight: .semibold))
                                                .foregroundColor(on ? .tinta : .primary)
                                                .frame(width: 40, height: 34)
                                                .background(RoundedRectangle(cornerRadius: .sudut(9), style: .continuous).fill(on ? c : Color.primary.opacity(0.05)))
                                        }.buttonStyle(.plain)
                                    }
                                }
                                HStack(spacing: 14) {
                                    quick("Setiap hari", [1, 2, 3, 4, 5, 6, 7]); quick("Hari kerja", [2, 3, 4, 5, 6]); quick("Akhir pekan", [1, 7])
                                }
                            }
                        }
                    }
                    field("Pesan di Touch Bar") {
                        TextField("Tulisan besar di banner (opsional)", text: $draft.message).textFieldStyle(.plain).padding(10).background(box)
                    }
                    field("Catatan") {
                        TextField("Detail tambahan (opsional)", text: $draft.note).textFieldStyle(.plain).padding(10).background(box)
                    }
                    field("Suara alarm") {
                        HStack {
                            Picker("", selection: $draft.sound) { ForEach(systemSounds, id: \.self) { Text($0).tag($0) } }
                                .labelsHidden().frame(width: 180)
                            Button { NSSound(named: NSSound.Name(draft.sound))?.play() } label: {
                                Label("Dengar", systemImage: "speaker.wave.2.fill").font(.jaga(size: 12.5, weight: .semibold))
                            }
                            Spacer()
                        }
                    }
                    if baru {
                        VStack(alignment: .leading, spacing: 8) {
                            Toggle("Masukkan juga ke Tugas", isOn: $keTugas)
                            if keTugas { Toggle("Tandai penting", isOn: $penting).padding(.leading, 20) }
                        }.toggleStyle(.switch).font(.jaga(size: 13.5))
                    }
                }
                .padding(22)
            }

            Divider()
            HStack(spacing: 10) {
                if !baru {
                    Button(role: .destructive) { onDelete() } label: { Label("Hapus", systemImage: "trash") }
                        .foregroundColor(AlarmStyle.rose)
                }
                Button { onTest(hasil) } label: { Label("Tes", systemImage: "play.fill") }
                Spacer()
                Button("Batal", action: onCancel).keyboardShortcut(.cancelAction)
                Button(baru ? "Tambah jadwal" : "Simpan") { onSave(hasil, keTugas, penting) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(mode == "ulang" && draft.days.isEmpty)
            }
            .padding(16)
        }
        .frame(width: 480, height: 680)
        .background(Color.neonBg)
    }

    private var hasil: Reminder {
        var r = draft
        if mode == "sekali" {
            r.date = AlarmStyle.fKey.string(from: tanggal)
            r.days = [Calendar.current.component(.weekday, from: tanggal)]
        } else { r.date = nil }
        if r.title.trimmingCharacters(in: .whitespaces).isEmpty { r.title = AlarmStyle.kategori.first { $0.emoji == r.emoji }?.name ?? "Jadwal" }
        r.enabled = true
        return r
    }

    private var ringkas: String {
        mode == "sekali" ? "Sekali · " + AlarmStyle.fDay.string(from: tanggal) : AlarmStyle.ulang(hasilUlang)
    }
    private var hasilUlang: Reminder { var r = draft; r.date = nil; return r }

    private var box: some View {
        RoundedRectangle(cornerRadius: .sudut(10), style: .continuous).fill(Color.primary.opacity(0.05))
            .overlay(RoundedRectangle(cornerRadius: .sudut(10), style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 1))
    }

    private func field<V: View>(_ label: String, @ViewBuilder _ v: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(label.uppercased()).font(.jaga(size: 10.5, weight: .bold)).tracking(0.9).foregroundColor(.redup)
            v()
        }
    }

    private func quick(_ t: String, _ d: [Int]) -> some View {
        Button(t) { draft.days = d }.buttonStyle(.plain).font(.jaga(size: 12.5, weight: .semibold)).foregroundColor(AlarmStyle.color(draft.emoji))
    }

    /// Angka jam/menit besar dengan panah naik-turun (bisa juga digulir).
    private func stepper(value: Binding<Int>, range: ClosedRange<Int>, step: Int = 1) -> some View {
        VStack(spacing: 0) {
            Button { value.wrappedValue = wrap(value.wrappedValue + step, range) } label: {
                Image(systemName: "chevron.up").font(.jaga(size: 13, weight: .bold)).frame(width: 70, height: 20)
            }.buttonStyle(.plain).foregroundColor(.white.opacity(0.8))
            Text(String(format: "%02d", value.wrappedValue))
                .font(.jaga(size: 56, weight: .light, design: .rounded)).monospacedDigit().foregroundColor(.white)
            Button { value.wrappedValue = wrap(value.wrappedValue - step, range) } label: {
                Image(systemName: "chevron.down").font(.jaga(size: 13, weight: .bold)).frame(width: 70, height: 20)
            }.buttonStyle(.plain).foregroundColor(.white.opacity(0.8))
        }
    }
    private func wrap(_ v: Int, _ r: ClosedRange<Int>) -> Int {
        let n = r.upperBound - r.lowerBound + 1
        return ((v - r.lowerBound) % n + n) % n + r.lowerBound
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
        return PageScroll("To-do", subtitle: Azan.tanpaTouchBar ? "\(open.count) belum selesai, \(done.count) selesai" : "Centang langsung dari Touch Bar: ketuk ikon jam → To-do.") {
            Card {
                HStack {
                    TextField("Tulis to-do baru lalu tekan Enter", text: $newTitle)
                        .onSubmit(add)
                    Toggle("Ulang setiap hari", isOn: $daily)
                    Button("Tambah", action: add).disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            Card("Belum selesai (\(open.count))", icon: "circle") {
                if open.isEmpty { Text("Semua beres").foregroundColor(.redup) }
                ForEach(Array(open.enumerated()), id: \.element.id) { i, t in
                    BarisTugas(nomor: i + 1, t: t, today: today, toggle: { toggle(t, today) }, hapus: { hapus(t) }).muncul(jika: i < 12)
                }
            }
            if !done.isEmpty {
                Card("Selesai (\(done.count))", icon: "checkmark.circle.fill") {
                    ForEach(Array(done.enumerated()), id: \.element.id) { i, t in
                        BarisTugas(nomor: i + 1, t: t, today: today, toggle: { toggle(t, today) }, hapus: { hapus(t) })
                    }
                    Button("Hapus yang sudah selesai") {
                        store.config.todos.removeAll { !$0.daily && $0.isDone(today: today) }
                    }
                    .padding(.top, 4)
                }
            }
            if !Azan.tanpaTouchBar {
                HStack {
                    Button("Tampilkan di Touch Bar") { actions.showTouchBar(.todo) }
                    Spacer()
                }
            }
        }
    }

    private func toggle(_ t: TodoItem, _ today: String) {
        if let i = store.config.todos.firstIndex(where: { $0.id == t.id }) { store.config.todos[i].toggle(today: today); (store.config.todos[i].isDone(today: today) ? Bunyi.selesai : .klik).main() }
    }
    private func hapus(_ t: TodoItem) { let id = t.id; DispatchQueue.main.async { store.config.todos.removeAll { $0.id == id } } }

    private func add() {
        let s = newTitle.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty else { return }
        store.config.todos.append(TodoItem(title: s, daily: daily))
        newTitle = ""
    }
}

/// Satu baris tugas: nomor, lingkaran centang, judul, dan tenggatnya.
struct BarisTugas: View {
    let nomor: Int
    let t: TodoItem
    let today: String
    let toggle: () -> Void
    let hapus: () -> Void
    @State private var hover = false
    private var tenggat: String {
        guard let d = AlarmStyle.fKey.date(from: String(t.due.prefix(10))) else { return "" }
        let c = Calendar.current, jam = t.due.count > 11 ? " " + t.due.dropFirst(11).replacingOccurrences(of: ":", with: ".") : ""
        return (c.isDateInToday(d) ? "Hari ini" : c.isDateInTomorrow(d) ? "Besok" : AlarmStyle.fTgl.string(from: d)) + jam
    }
    var body: some View {
        let isDone = t.isDone(today: today), w: Color = t.important ? .jagaGold : .neonCyan
        HStack(spacing: 14) {
            if JagaTheme.jarvis { Text(String(format: "%02d", nomor)).font(.jaga(size: 12)).foregroundColor(.redup).frame(width: 22, alignment: .leading) }
            Button(action: toggle) {
                ZStack {
                    Circle().stroke(w.opacity(isDone ? 1 : 0.55), lineWidth: 1.3)
                    Circle().trim(from: 0, to: isDone ? 1 : hover ? 0.6 : 0.2).stroke(w, lineWidth: 2.2).rotationEffect(.degrees(-90))
                    if isDone { Image(systemName: "checkmark").font(.system(size: 9.5, weight: .bold)).foregroundColor(w) }
                }.frame(width: 20, height: 20).contentShape(Circle().inset(by: -8))
            }.buttonStyle(.plain).accessibilityLabel(isDone ? "Batalkan centang" : "Centang")
            Text(t.title).font(.jaga(size: 15)).strikethrough(isDone).foregroundColor(isDone ? .redup : .primary).fixedSize(horizontal: false, vertical: true)
            if t.daily { Badge(text: "setiap hari") }
            Spacer(minLength: 12)
            if !tenggat.isEmpty { Text(tenggat).font(.jaga(size: 12.5)).foregroundColor(t.important ? .jagaGold : .redup).lineLimit(1) }
            Button(action: hapus) { Image(systemName: "trash").font(.system(size: 12)).foregroundColor(hover ? .neonPink : .redup.opacity(0.5)).frame(width: 26, height: 26).contentShape(Rectangle()) }
                .buttonStyle(.plain).help("Hapus")
        }
        .padding(.vertical, 8).padding(.horizontal, 6)
        .background(hover ? w.opacity(0.07) : .clear)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.neonCyan.opacity(0.10)).frame(height: 1) }
        .onHover { h in withAnimation(.easeOut(duration: 0.2)) { hover = h } }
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
                            Text(row.name).font(Font.j(.caption)).foregroundColor(.redup)
                            Text(row.time).font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: .sudut(10)).fill(Color.primary.opacity(0.05)))
                    }
                }
                Text(Hijri.text(for: Date(), offset: store.config.prayer.hijriOffset)).foregroundColor(.redup)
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
                        .font(Font.j(.caption)).foregroundColor(.redup)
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
                    Button("Dengarkan") { testMaghrib() }
                }
                Text("Azan berbunyi selama Jagaku terbuka dan Mac tidak ditidurkan. Layar boleh mati." + (Azan.terakhir.isEmpty ? "" : "\nAzan terakhir: " + Azan.terakhir))
                    .font(Font.j(.caption)).foregroundColor(.redup)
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
                    .font(Font.j(.caption)).foregroundColor(.redup)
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
        guard NSSound(contentsOf: url, byReference: true) != nil else {
            let a = NSAlert()
            a.messageText = "File itu tidak bisa diputar"
            a.informativeText = "Coba file azan lain dalam format MP3 atau M4A."
            a.runModal()
            return
        }
        let dest = store.directory.appendingPathComponent("adzan." + url.pathExtension.lowercased())
        if url.standardizedFileURL != dest.standardizedFileURL {
            guard let isi = try? Data(contentsOf: url), (try? isi.write(to: dest, options: .atomic)) != nil else { return }
        }
        store.config.prayer.sound = dest.path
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
                        if JagaTheme.jarvis {
                            CincinJarvis(maju: tasbih.maju)
                        } else {
                            Circle()
                                .fill(LinearGradient(colors: [Color(red: 0.2, green: 0.5, blue: 0.3), .jagaNavy],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                                .shadow(radius: 8)
                        }
                        VStack(spacing: 6) {
                            Text(tasbih.label).font(Font.j(.title2).weight(.semibold))
                            Text(tasbih.countText).font(.jaga(size: 50, weight: .bold, design: .rounded)).monospacedDigit()
                        }
                        .foregroundColor(.white)
                    }
                    .frame(width: 240, height: 240)
                    .contentShape(Circle())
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
                        if JagaTheme.jarvis {
                            CincinJarvis(maju: focus.running ? focus.progress : 0, warna: focus.running && focus.mode != .focus ? .emasJ : .cahaya)
                        } else {
                            Circle().stroke(Color.primary.opacity(0.1), lineWidth: 14)
                            Circle()
                                .trim(from: 0, to: focus.running ? focus.progress : 0)
                                .stroke(focus.mode == .focus ? Color.orange : Color.green,
                                        style: StrokeStyle(lineWidth: 14, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                        }
                        VStack {
                            Text(focus.running ? focus.modeLabel : "Siap")
                                .foregroundColor(.redup)
                            Text(focus.running ? focus.timeText : String(format: "%02d:00", store.config.general.focusMinutes))
                                .font(.jaga(size: 46, weight: .bold, design: .rounded)).monospacedDigit()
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
                        Text("Sesi selesai hari ini: \(focus.sessionsToday)").foregroundColor(.redup)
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
                Text(msg).font(Font.j(.caption)).foregroundColor(.redup)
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
            .font(Font.j(.callout))
            .foregroundColor(.redup)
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
                        .background(RoundedRectangle(cornerRadius: .sudut(10)).fill(on ? Color.neonCyan.opacity(0.25) : Color.primary.opacity(0.05)))
                        .overlay(RoundedRectangle(cornerRadius: .sudut(10)).stroke(on ? Color.neonCyan : Color.primary.opacity(0.15), lineWidth: on ? 1.5 : 1))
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
                .font(Font.j(.caption)).foregroundColor(userType.isEmpty ? .orange : .secondary)
        }
    }

    private var familyCard: some View {
        let pelajar = userType == "pelajar"
        return Card(pelajar ? "Orang tua & guru" : "Keluarga & murid", icon: "person.3") {
            Text(pelajar ? "Sambungkan dengan orang tua atau gurumu supaya mereka bisa melihat jadwal, PR dan nilaimu."
                 : "Orang tua bisa memantau dan membuatkan jadwal anak. Guru bisa memberi PR/ujian ke semua murid dan melihat siapa yang sudah selesai.")
                .foregroundColor(.redup)
            if !pelajar { memberSection }
            if userType != "wali" || !sync.managers.isEmpty { linkSection }
            if !pelajar {
                Text("Untuk melihat agenda dan membuatkan jadwal anak/murid secara lengkap, pakai tombol “Pantau & atur” (membuka versi web).")
                    .font(Font.j(.caption)).foregroundColor(.redup)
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
                        Text((m.role == "guru" ? "Murid · " : "Anak · ") + m.detail).font(Font.j(.caption)).foregroundColor(.redup)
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
                    Text(c).font(.jaga(size: 26, weight: .bold, design: .monospaced))
                    VStack(alignment: .leading) {
                        Text(inviteRole == "guru" ? "Untuk murid · berlaku 30 hari, bisa banyak murid" : "Untuk anak · sekali pakai, berlaku 7 hari")
                        Text("Di HP/Mac mereka: Jagaku → Akun → masukkan kode ini.").font(Font.j(.caption)).foregroundColor(.redup)
                    }
                    Button("Salin") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(c, forType: .string)
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: .sudut(10)).fill(Color.primary.opacity(0.05)))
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
                    .foregroundColor(.redup)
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
                Text("WhatsApp: \(acc.waDisplay)").foregroundColor(.redup)
                HStack {
                    Badge(text: acc.planLabel, color: acc.isPro ? .green : .orange)
                    if acc.plan == "trial", let u = acc.planUntil {
                        Text("sampai \(Self.dt.string(from: u))").font(Font.j(.caption)).foregroundColor(.redup)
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
                    Text("Terakhir sinkron: \(Self.dt.string(from: d))").font(Font.j(.caption)).foregroundColor(.redup)
                }
                if sync.pendingCount > 0 {
                    Text("\(sync.pendingCount) perubahan disimpan di Mac, akan dikirim saat tersambung internet.")
                        .font(Font.j(.caption)).foregroundColor(.orange)
                }
            }
            Card("Perangkat", icon: "laptopcomputer.and.iphone") {
                if sync.devices.isEmpty { Text("Memuat…").foregroundColor(.redup) }
                ForEach(sync.devices) { d in
                    HStack {
                        Image(systemName: d.platform == "mac" ? "laptopcomputer" : "iphone")
                        Text(d.label.isEmpty ? "Perangkat" : d.label)
                        if d.isThis { Badge(text: "Mac ini", color: .green) }
                        Spacer()
                        if let s = d.lastSeen {
                            Text(Self.dt.string(from: s)).font(Font.j(.caption)).foregroundColor(.redup)
                        }
                    }
                }
                Text("Perangkat yang paling lama tidak dipakai otomatis keluar bila lebih dari 3.")
                    .font(Font.j(.caption)).foregroundColor(.redup)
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
                .foregroundColor(.redup)
            HStack(spacing: 12) {
                ForEach(info.plans, id: \.plan) { pl in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(pl.label).font(Font.j(.headline))
                        Text(Self.rupiah(pl.price)).font(.jaga(size: 24, weight: .heavy, design: .rounded))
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
                    .background(RoundedRectangle(cornerRadius: .sudut(12)).stroke(Color.neonPurple.opacity(0.6)))
                }
            }
            if let b = bill {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Kode tagihan").foregroundColor(.redup)
                        Text(b.code).font(.jaga(size: 22, weight: .heavy, design: .monospaced))
                            .foregroundColor(.neonCyan).neonGlow(.neonCyan, radius: 8)
                        Text("· \(b.planLabel) · \(Self.rupiah(b.amount))").font(Font.j(.headline))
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
                        .font(Font.j(.caption)).foregroundColor(.redup)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: .sudut(12)).fill(Color.neonPurple.opacity(0.12)))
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
    @AppStorage(LayarJarvis.kunci) private var jarvis = true
    @AppStorage("laporan.aktif") private var laporan = true
    @AppStorage("laporan.suara") private var laporanSuara = true
    @AppStorage("laporan.doa") private var laporanDoa = true
    @AppStorage("laporan.menit") private var laporanMenit = 390

    var body: some View {
        let g = $store.config.general
        return PageScroll("Pengaturan") {
            Card("Tampilan", icon: "macwindow") {
                Toggle("Layar utama minimalis (jam dan bola suara)", isOn: $jarvis)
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
            Card("Laporan pagi", icon: "sun.max") {
                Toggle("Tampilkan isi hari ini setiap pagi di layar bola", isOn: $laporan)
                if laporan {
                    DatePicker("Jam", selection: Binding(
                        get: { Calendar.current.date(bySettingHour: laporanMenit / 60, minute: laporanMenit % 60, second: 0, of: Date()) ?? Date() },
                        set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); laporanMenit = (c.hour ?? 6) * 60 + (c.minute ?? 30) }),
                               displayedComponents: .hourAndMinute).datePickerStyle(.field).frame(maxWidth: 160, alignment: .leading)
                    Toggle("Dibacakan sekali dalam bahasa Inggris", isOn: $laporanSuara)
                    Button("Lihat sekarang") { PenjagaLaporan.shared.tampil() }
                }
                Toggle("Awali pagi dengan doa agar urusan dimudahkan", isOn: $laporanDoa)
                Text("Kalau Mac sedang tidur pada jam itu, laporannya tampil begitu Mac dibuka.").font(Font.j(.caption)).foregroundColor(.redup)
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
                    .font(Font.j(.caption)).foregroundColor(.redup)
            }
            Card("Touch Bar", icon: "rectangle.and.hand.point.up.left.fill") {
                HStack {
                    Text("Lebar banner: \(Int(store.config.general.bannerWidth)) pt")
                    Slider(value: g.bannerWidth, in: 500...1000, step: 10).frame(maxWidth: 300)
                }
                Text("Kecilkan kalau tombol “Oke” atau tombol tutup terpotong di Touch Bar.").font(Font.j(.caption)).foregroundColor(.redup)
                HStack {
                    Text("Alarm tampil maksimal: \(Int(store.config.general.alarmSeconds)) detik")
                    Slider(value: g.alarmSeconds, in: 10...300, step: 10).frame(maxWidth: 300)
                }
            }
            Card("Data", icon: "folder.fill") {
                Text("Disimpan di: \(store.directory.path)").font(Font.j(.caption)).textSelection(.enabled)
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
        Picker("Tema", selection: Binding(get: { theme == "natural" ? "natural" : "" }, set: { theme = $0 })) {
            Text("Jarvis").tag("")
            Text("Natural").tag("natural")
        }
        .pickerStyle(.segmented)
    }
}
