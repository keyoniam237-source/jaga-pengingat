import SwiftUI
import AppKit

struct SchoolPage: View {
    @ObservedObject var store: Store
    @ObservedObject var sync: SyncService
    let actions: AppActions
    let router: Router

    @State private var selected: UUID?
    @State private var day = Calendar.current.component(.weekday, from: Date()) == 1 ? 2 : Calendar.current.component(.weekday, from: Date())
    @State private var joinCode = ""
    @State private var joinError: String?
    @State private var busy = false
    @State private var shareMsg: String?
    @State private var schoolName = ""
    @State private var hwTitle = ""
    @State private var hwSubject = ""
    @State private var hwKind = "pr"
    @State private var hwDue = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
    @State private var confirmDelete = false
    @AppStorage(UserType.key) private var userType = ""

    /// Profil yang sesuai pilihan "menggunakan Jagaku sebagai".
    private var visible: [SchoolProfile] { store.config.schools.filter { UserType.allows($0.role, type: userType) } }
    private var currentID: UUID? {
        if let s = selected, visible.contains(where: { $0.id == s }) { return s }
        return visible.first?.id
    }
    private var isWorker: Bool { userType == "pekerja" }

    private func addProfile(_ role: String) {
        let n = visible.filter { $0.role == role }.count
        let name: String
        switch role {
        case "kerja": name = n == 0 ? "Kerja saya" : "Kerja \(n + 1)"
        case "guru": name = "Jadwal mengajar"
        default:
            if userType == "pelajar" { name = n == 0 ? "Jadwal saya" : "Jadwal \(n + 1)" }
            else if userType == "wali" { name = "Anak \(n + 1)" }
            else { name = store.config.schools.isEmpty ? "Saya" : "Anak \(store.config.schools.count + 1)" }
        }
        let p = SchoolProfile(name: name, role: role)
        store.config.schools.append(p)
        selected = p.id
    }

    private func binding(_ id: UUID) -> Binding<SchoolProfile> {
        Binding(
            get: { store.config.schools.first(where: { $0.id == id }) ?? SchoolProfile(name: "") },
            set: { v in
                if let i = store.config.schools.firstIndex(where: { $0.id == id }) { store.config.schools[i] = v }
            }
        )
    }

    var body: some View {
        PageScroll(isWorker ? "Kerja" : "Sekolah",
                   subtitle: isWorker ? "Jadwal harian, rapat dan tugas kerjaan beserta tenggatnya."
                       : userType == "pelajar" ? "Jadwal pelajaran, PR, tugas dan ujian, plus pengingat bawa buku."
                       : "Jadwal pelajaran, PR & ujian, dan pengingat bawa buku. Untuk murid, orang tua, guru, dan sekolah/bimbel.") {
            if userType.isEmpty && sync.isLoggedIn { typeCard }
            profileBar
            if let id = currentID {
                profileCard(binding(id))
                lessonsCard(binding(id))
                homeworkCard(binding(id).wrappedValue)
                if userType != "pelajar" && binding(id).wrappedValue.role != "kerja" { shareCard(binding(id)) }
            } else {
                emptyState
            }
        }
    }

    // MARK: Profil

    private var profileBar: some View {
        HStack(spacing: 8) {
            ForEach(visible) { p in
                let on = p.id == currentID
                Button {
                    selected = p.id
                } label: {
                    Label(p.name, systemImage: p.role == "guru" ? "graduationcap" : p.role == "kerja" ? "briefcase" : "backpack")
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(Kapsul().fill(on ? Color.neonPurple.opacity(0.35) : Color.neonCard))
                        .overlay(Kapsul().stroke(on ? Color.neonPurple : Color.white.opacity(0.12)))
                }
                .buttonStyle(.plain)
            }
            if userType == "wali" {
                Menu("+ Profil") {
                    Button("Jadwal sekolah anak / murid") { addProfile("murid") }
                    Button("Jadwal mengajar guru") { addProfile("guru") }
                }
                .fixedSize()
            } else {
                Button("+ Profil") { addProfile(isWorker ? "kerja" : "murid") }
            }
            Spacer()
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 16) {
            Card("Mulai", icon: "sparkles") {
                Text(isWorker ? "Isi kegiatan rutin (rapat, kunjungan, shift) dan catat tugas kerjaan beserta tenggatnya."
                     : userType == "pelajar" ? "Isi jadwal pelajaranmu, lalu catat PR, tugas dan ujian setelah pelajaran selesai."
                     : userType == "wali" ? "Buat jadwal sekolah anak, atau jadwal mengajar kalau kamu guru."
                     : "Buat jadwal kerja/harian untuk diri sendiri, jadwal sekolah tiap anak, atau jadwal mengajar sebagai guru.").foregroundColor(.redup)
                HStack {
                    if UserType.allows("kerja", type: userType) {
                        Button { addProfile("kerja") } label: { Label("Buat jadwal kerja", systemImage: "briefcase") }
                    }
                    if UserType.allows("murid", type: userType) {
                        Button { addProfile("murid") } label: { Label(userType == "wali" ? "Buat jadwal sekolah anak" : userType == "pelajar" ? "Buat jadwal pelajaran" : "Buat jadwal murid", systemImage: "backpack") }
                    }
                    if UserType.allows("guru", type: userType) {
                        Button { addProfile("guru") } label: { Label("Buat jadwal guru", systemImage: "graduationcap") }
                    }
                }
            }
            if !isWorker { joinCard }
        }
    }

    private var typeCard: some View {
        Card("Kamu menggunakan Jagaku sebagai apa?", icon: "person.crop.circle.badge.questionmark") {
            Text("Tampilan dan pengingat akan disesuaikan. Bisa diubah kapan saja di menu Akun.").foregroundColor(.redup)
            HStack {
                ForEach(UserType.options, id: \.id) { o in
                    Button { sync.setUserType(o.id); selected = nil } label: { Label(o.label, systemImage: o.icon) }
                }
            }
        }
    }

    private var joinCard: some View {
        Card("Punya kode kelas dari sekolah / bimbel?", icon: "qrcode") {
            Text("Masukkan kode, jadwal kelas langsung masuk dan ikut berubah otomatis bila sekolah mengubahnya.")
                .foregroundColor(.redup)
            HStack {
                TextField("Kode kelas, mis. K7XQ2M", text: $joinCode).frame(maxWidth: 220)
                Button("Gabung") {
                    busy = true; joinError = nil
                    sync.joinClass(code: joinCode) { err in
                        busy = false
                        if let e = err { joinError = e } else {
                            joinCode = ""
                            selected = store.config.schools.last?.id
                        }
                    }
                }
                .disabled(busy || joinCode.trimmingCharacters(in: .whitespaces).count < 4)
            }
            if let e = joinError { Text(e).foregroundColor(.red) }
        }
    }

    private func profileCard(_ p: Binding<SchoolProfile>) -> some View {
        Card("Profil", icon: "person.fill") {
            HStack {
                Image(systemName: p.wrappedValue.role == "guru" ? "graduationcap" : p.wrappedValue.role == "kerja" ? "briefcase" : "backpack")
                    .foregroundColor(.neonCyan).neonGlow(.neonCyan, radius: 6)
                TextField("Nama (mis. Budi kelas 5A)", text: p.name).font(Font.j(.headline))
                let roles = [("kerja", "Kerja"), ("murid", "Murid"), ("guru", "Guru")]
                    .filter { UserType.allows($0.0, type: userType) || $0.0 == p.wrappedValue.role }
                if roles.count > 1 {
                    Picker("", selection: p.role) {
                        ForEach(roles, id: \.0) { r in Text(r.1).tag(r.0) }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: CGFloat(roles.count) * 76)
                }
                Toggle("Aktif", isOn: p.enabled).toggleStyle(.switch)
            }
            Stepper("Ingatkan \(p.wrappedValue.remindMinutes) menit sebelum pelajaran mulai", value: p.remindMinutes, in: 0...30)
            HStack {
                Toggle("Malam sebelumnya ingatkan bawaan & PR besok, jam", isOn: p.bringReminder)
                Stepper("\(p.wrappedValue.bringHour):00", value: p.bringHour, in: 15...23)
            }
            HStack {
                Toggle("Kirim pengingat PR & ujian ke WhatsApp (sore hari, Pro)", isOn: p.waReminder)
                TextField("No. WA murid/orang tua (kosong = nomor akun)", text: p.waNumber)
                    .frame(maxWidth: 260)
                    .disabled(!p.wrappedValue.waReminder)
            }
            if p.wrappedValue.waReminder && !sync.isLoggedIn {
                Button("Masuk akun dulu agar pengingat WhatsApp bisa dikirim") { router.page = .account }.buttonStyle(.link)
            }
            HStack {
                Spacer()
                Button("Hapus profil") { confirmDelete = true }
            }
            .alert(isPresented: $confirmDelete) {
                Alert(title: Text("Hapus profil \(p.wrappedValue.name)?"),
                      message: Text("Jadwal, PR, dan ujian profil ini ikut terhapus."),
                      primaryButton: .destructive(Text("Hapus")) {
                          let id = p.wrappedValue.id
                          DispatchQueue.main.async {
                              store.config.homework.removeAll { $0.profileId.lowercased() == id.uuidString.lowercased() }
                              store.config.schools.removeAll { $0.id == id }
                              selected = nil
                          }
                      },
                      secondaryButton: .cancel(Text("Batal")))
            }
        }
    }

    // MARK: Jadwal pelajaran

    private func lessonsCard(_ p: Binding<SchoolProfile>) -> some View {
        let prof = p.wrappedValue
        let todays = prof.lessons.filter { $0.day == day }.sorted { ($0.startMinutes ?? 0) < ($1.startMinutes ?? 0) }
        return Card("Jadwal pelajaran", icon: "calendar") {
            Picker("", selection: $day) {
                ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { d in Text(dayNames[d - 1]).tag(d) }
            }
            .pickerStyle(.segmented)

            if prof.isFollowing {
                HStack {
                    Image(systemName: "link").foregroundColor(.neonCyan).neonGlow(.neonCyan)
                    Text("Mengikuti kelas \(prof.className.isEmpty ? prof.classCode : prof.className) (kode \(prof.classCode)). Jadwal diatur oleh sekolah/guru.")
                        .foregroundColor(.neonCyan)
                    Spacer()
                    Button("Perbarui") { sync.refreshClasses(force: true) }
                    Button("Lepas & ubah sendiri") {
                        var v = p.wrappedValue; v.classCode = ""; p.wrappedValue = v
                    }
                }
            }
            if todays.isEmpty {
                Text("Belum ada pelajaran hari \(dayNames[day - 1]).").foregroundColor(.redup)
            }
            ForEach(todays) { l in
                lessonRow(p, lessonID: l.id, readOnly: prof.isFollowing)
            }
            if !prof.isFollowing {
                HStack {
                    Button("+ Jam pelajaran") { addLesson(p) }
                    Spacer()
                    Text("Isi jam seperti 07:00").font(Font.j(.caption)).foregroundColor(.redup)
                }
            }
        }
    }

    private func lessonBinding(_ p: Binding<SchoolProfile>, _ id: String) -> Binding<Lesson> {
        Binding(
            get: { p.wrappedValue.lessons.first(where: { $0.id == id }) ?? Lesson(day: day) },
            set: { v in
                var prof = p.wrappedValue
                if let i = prof.lessons.firstIndex(where: { $0.id == id }) { prof.lessons[i] = v; p.wrappedValue = prof }
            }
        )
    }

    private func lessonRow(_ p: Binding<SchoolProfile>, lessonID: String, readOnly: Bool) -> some View {
        let l = lessonBinding(p, lessonID)
        return HStack(spacing: 8) {
            TextField("07:00", text: l.start).frame(width: 58).disabled(readOnly)
            Text("–").foregroundColor(.redup)
            TextField("07:40", text: l.end).frame(width: 58).disabled(readOnly)
            TextField(p.wrappedValue.role == "guru" ? "Mapel / kelas" : "Mata pelajaran", text: l.subject)
                .font(Font.j(.body).weight(.semibold)).disabled(readOnly)
            TextField(p.wrappedValue.role == "guru" ? "Kelas" : "Guru", text: l.teacher).frame(width: 120).disabled(readOnly)
            TextField("Ruang", text: l.room).frame(width: 70).disabled(readOnly)
            TextField("Bawa (buku, LKS…)", text: l.books).frame(width: 170)
            if !readOnly {
                Button(role: .destructive) {
                    DispatchQueue.main.async {
                        var prof = p.wrappedValue
                        prof.lessons.removeAll { $0.id == lessonID }
                        p.wrappedValue = prof
                    }
                } label: { Image(systemName: "trash") }
                .buttonStyle(.borderless)
            }
        }
    }

    private func addLesson(_ p: Binding<SchoolProfile>) {
        var prof = p.wrappedValue
        let last = prof.lessons.filter { $0.day == day }.compactMap { l in Lesson.minutes(l.end) }.max() ?? (7 * 60 - 5)
        let start = last + 5
        let end = start + 40
        let fmt: (Int) -> String = { String(format: "%02d:%02d", min(23, $0 / 60), $0 % 60) }
        prof.lessons.append(Lesson(day: day, start: fmt(start), end: fmt(end), subject: ""))
        p.wrappedValue = prof
    }

    // MARK: PR & ujian

    private func homeworkCard(_ prof: SchoolProfile) -> some View {
        let pid = prof.id.uuidString.lowercased()
        let list = store.config.homework.filter { $0.profileId.lowercased() == pid }
            .sorted { ($0.done ? 1 : 0, $0.due) < ($1.done ? 1 : 0, $1.due) }
        let work = prof.role == "kerja"
        let kinds = work ? [("tugas", "Tugas"), ("laporan", "Laporan"), ("rapat", "Rapat"), ("followup", "Follow-up")] : [("pr", "PR"), ("ujian", "Ujian")]
        return Card(work ? "Tugas kerjaan" : "PR & ujian", icon: work ? "briefcase.fill" : "doc.text.fill") {
            HStack {
                Picker("", selection: $hwKind) {
                    ForEach(kinds, id: \.0) { k in Text(k.1).tag(k.0) }
                }
                .pickerStyle(.segmented)
                .frame(width: work ? 300 : 150)
                .onAppear { if !kinds.contains(where: { $0.0 == hwKind }) { hwKind = kinds[0].0 } }
                .onChange(of: prof.id) { _ in if !kinds.contains(where: { $0.0 == hwKind }) { hwKind = kinds[0].0 } }
                TextField(work ? "Klien / proyek" : "Mapel", text: $hwSubject).frame(width: 140)
                TextField(work ? "Keterangan (mis. kirim laporan bulanan)" : "Keterangan (mis. hal. 45 no 1–10)", text: $hwTitle)
                DatePicker("", selection: $hwDue, displayedComponents: .date).labelsHidden().frame(width: 120)
                Button("Tambah") {
                    let h = Homework(profileId: pid, subject: hwSubject.trimmingCharacters(in: .whitespaces),
                                     title: hwTitle.trimmingCharacters(in: .whitespaces), kind: hwKind,
                                     due: Store.dayFormatter.string(from: hwDue))
                    store.config.homework.append(h)
                    hwTitle = ""
                }
                .disabled(hwSubject.trimmingCharacters(in: .whitespaces).isEmpty && hwTitle.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if !prof.subjects.isEmpty {
                HStack(spacing: 6) {
                    ForEach(prof.subjects.prefix(8), id: \.self) { s in
                        Button(s) { hwSubject = s }.buttonStyle(.link)
                    }
                }
                .font(Font.j(.caption))
            }
            if list.isEmpty { Text("Belum ada PR atau ujian.").foregroundColor(.redup) }
            ForEach(list) { h in
                HStack(spacing: 10) {
                    Button {
                        if let i = store.config.homework.firstIndex(where: { $0.id == h.id }) { store.config.homework[i].done.toggle() }
                    } label: {
                        Image(systemName: h.done ? "checkmark.circle.fill" : "circle")
                            .font(Font.j(.title3)).foregroundColor(h.done ? .neonGreen : .secondary)
                    }
                    .buttonStyle(.plain)
                    Image(systemName: h.kind == "ujian" ? "testtube.2" : "doc.text")
                        .foregroundColor(h.kind == "ujian" ? .neonPink : .neonCyan)
                        .neonGlow(h.kind == "ujian" ? .neonPink : .neonCyan, radius: 5)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(h.kindLabel) · \(h.subject) \(h.title)".trimmingCharacters(in: .whitespaces)).strikethrough(h.done && h.score == nil)
                        Text(dueText(h.due) + (h.dueTime.isEmpty ? "" : " \(h.dueTime)") + (h.fromTeacher.isEmpty ? "" : " · dari \(h.fromTeacher)"))
                            .font(Font.j(.caption)).foregroundColor(dueColor(h))
                    }
                    Spacer()
                    if let sc = h.score {
                        Text(sc == sc.rounded() ? String(Int(sc)) : String(format: "%.1f", sc))
                            .font(Font.j(.headline).monospacedDigit())
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .overlay(RoundedRectangle(cornerRadius: .sudut(8)).stroke(Color.secondary.opacity(0.4)))
                            .help("Nilai")
                    }
                    Button(role: .destructive) {
                        let id = h.id
                        DispatchQueue.main.async { store.config.homework.removeAll { $0.id == id } }
                    } label: { Image(systemName: "trash") }
                    .buttonStyle(.borderless)
                }
            }
        }
    }

    private func dueText(_ s: String) -> String {
        guard let d = Store.dayFormatter.date(from: s) else { return s }
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: d).day ?? 0
        let f = DateFormatter(); f.locale = Locale(identifier: "id_ID"); f.dateFormat = "EEEE, d MMM"
        let rel = days == 0 ? "hari ini" : days == 1 ? "besok" : days < 0 ? "lewat \(-days) hari" : "\(days) hari lagi"
        return "Tenggat \(f.string(from: d)) · \(rel)"
    }

    private func dueColor(_ h: Homework) -> Color {
        guard !h.done, let d = Store.dayFormatter.date(from: h.due) else { return .secondary }
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: d).day ?? 0
        return days <= 1 ? .neonPink : .secondary
    }

    // MARK: Bagikan (sekolah / guru / bimbel)

    private func shareCard(_ p: Binding<SchoolProfile>) -> some View {
        let prof = p.wrappedValue
        return Card("Bagikan ke murid / orang tua", icon: "person.3.fill") {
            if prof.isFollowing {
                Text("Profil ini mengikuti kode kelas, jadi tidak bisa dibagikan ulang.").foregroundColor(.redup)
            } else {
                Text("Untuk guru, sekolah, atau bimbel: bagikan jadwal ini sebagai kode kelas. Murid dan orang tua cukup memasukkan kodenya, dan jadwal ikut berubah saat kamu mengubahnya.")
                    .foregroundColor(.redup)
                if !prof.shareCode.isEmpty {
                    HStack(spacing: 12) {
                        Text(prof.shareCode)
                            .font(.jaga(size: 30, weight: .heavy, design: .monospaced))
                            .foregroundColor(.neonGreen).neonGlow(.neonGreen, radius: 12)
                        Button("Salin kode") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(prof.shareCode, forType: .string)
                            shareMsg = "Kode disalin"
                        }
                    }
                }
                HStack {
                    TextField("Nama sekolah / bimbel (opsional)", text: $schoolName).frame(maxWidth: 280)
                    Button(prof.shareCode.isEmpty ? "Buat kode kelas" : "Kirim pembaruan jadwal") {
                        busy = true; shareMsg = nil
                        sync.shareClass(profileID: prof.id, school: schoolName) { code, err in
                            busy = false
                            shareMsg = err ?? "Jadwal dibagikan dengan kode \(code ?? "")"
                        }
                    }
                    .disabled(busy || prof.lessons.isEmpty)
                }
                if !sync.isLoggedIn {
                    Button("Masuk akun dulu untuk membuat kode") { router.page = .account }.buttonStyle(.link)
                }
            }
            if let m = shareMsg { Text(m).foregroundColor(.neonCyan) }
            Divider()
            joinInline
        }
    }

    private var joinInline: some View {
        HStack {
            Text("Gabung kelas lain:").foregroundColor(.redup)
            TextField("Kode kelas", text: $joinCode).frame(width: 140)
            Button("Gabung") {
                busy = true; joinError = nil
                sync.joinClass(code: joinCode) { err in
                    busy = false
                    if let e = err { joinError = e } else { joinCode = ""; selected = store.config.schools.last?.id }
                }
            }
            .disabled(busy || joinCode.trimmingCharacters(in: .whitespaces).count < 4)
            if let e = joinError { Text(e).foregroundColor(.red).font(Font.j(.caption)) }
        }
    }
}
