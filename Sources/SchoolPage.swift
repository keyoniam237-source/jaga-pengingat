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

    private var currentID: UUID? { selected ?? store.config.schools.first?.id }

    private func binding(_ id: UUID) -> Binding<SchoolProfile> {
        Binding(
            get: { store.config.schools.first(where: { $0.id == id }) ?? SchoolProfile(name: "") },
            set: { v in
                if let i = store.config.schools.firstIndex(where: { $0.id == id }) { store.config.schools[i] = v }
            }
        )
    }

    var body: some View {
        PageScroll("Sekolah", subtitle: "Jadwal pelajaran, PR & ujian, dan pengingat bawa buku. Untuk murid, orang tua, guru, dan sekolah/bimbel.") {
            profileBar
            if let id = currentID, store.config.schools.contains(where: { $0.id == id }) {
                profileCard(binding(id))
                lessonsCard(binding(id))
                homeworkCard(binding(id).wrappedValue)
                shareCard(binding(id))
            } else {
                emptyState
            }
        }
    }

    // MARK: Profil

    private var profileBar: some View {
        HStack(spacing: 8) {
            ForEach(store.config.schools) { p in
                let on = p.id == currentID
                Button {
                    selected = p.id
                } label: {
                    Label(p.name, systemImage: p.role == "guru" ? "graduationcap" : p.role == "kerja" ? "briefcase" : "backpack")
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(Capsule().fill(on ? Color.neonPurple.opacity(0.35) : Color.neonCard))
                        .overlay(Capsule().stroke(on ? Color.neonPurple : Color.white.opacity(0.12)))
                }
                .buttonStyle(.plain)
            }
            Button("+ Profil") {
                let p = SchoolProfile(name: store.config.schools.isEmpty ? "Saya" : "Anak \(store.config.schools.count + 1)")
                store.config.schools.append(p)
                selected = p.id
            }
            Spacer()
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 16) {
            Card("Mulai", icon: "sparkles") {
                Text("Buat jadwal kerja/harian untuk diri sendiri, jadwal sekolah tiap anak, atau jadwal mengajar sebagai guru.").foregroundColor(.secondary)
                HStack {
                    Button {
                        let p = SchoolProfile(name: "Kerja saya", role: "kerja"); store.config.schools.append(p); selected = p.id
                    } label: { Label("Buat jadwal kerja", systemImage: "briefcase") }
                    Button {
                        let p = SchoolProfile(name: "Saya"); store.config.schools.append(p); selected = p.id
                    } label: { Label("Buat jadwal murid", systemImage: "backpack") }
                    Button {
                        let p = SchoolProfile(name: "Jadwal mengajar", role: "guru")
                        store.config.schools.append(p); selected = p.id
                    } label: { Label("Buat jadwal guru", systemImage: "graduationcap") }
                }
            }
            joinCard
        }
    }

    private var joinCard: some View {
        Card("Punya kode kelas dari sekolah / bimbel?", icon: "qrcode") {
            Text("Masukkan kode, jadwal kelas langsung masuk dan ikut berubah otomatis bila sekolah mengubahnya.")
                .foregroundColor(.secondary)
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
                TextField("Nama (mis. Budi kelas 5A)", text: p.name).font(.headline)
                Picker("", selection: p.role) {
                    Text("Kerja").tag("kerja")
                    Text("Murid").tag("murid")
                    Text("Guru").tag("guru")
                }
                .pickerStyle(.segmented)
                .frame(width: 230)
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
                Text("Belum ada pelajaran hari \(dayNames[day - 1]).").foregroundColor(.secondary)
            }
            ForEach(todays) { l in
                lessonRow(p, lessonID: l.id, readOnly: prof.isFollowing)
            }
            if !prof.isFollowing {
                HStack {
                    Button("+ Jam pelajaran") { addLesson(p) }
                    Spacer()
                    Text("Isi jam seperti 07:00").font(.caption).foregroundColor(.secondary)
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
            Text("–").foregroundColor(.secondary)
            TextField("07:40", text: l.end).frame(width: 58).disabled(readOnly)
            TextField(p.wrappedValue.role == "guru" ? "Mapel / kelas" : "Mata pelajaran", text: l.subject)
                .font(.body.weight(.semibold)).disabled(readOnly)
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
        return Card("PR & ujian", icon: "doc.text.fill") {
            HStack {
                Picker("", selection: $hwKind) {
                    Text("PR").tag("pr")
                    Text("Ujian").tag("ujian")
                }
                .pickerStyle(.segmented)
                .frame(width: 150)
                TextField("Mapel", text: $hwSubject).frame(width: 140)
                TextField("Keterangan (mis. hal. 45 no 1–10)", text: $hwTitle)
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
                .font(.caption)
            }
            if list.isEmpty { Text("Belum ada PR atau ujian.").foregroundColor(.secondary) }
            ForEach(list) { h in
                HStack(spacing: 10) {
                    Button {
                        if let i = store.config.homework.firstIndex(where: { $0.id == h.id }) { store.config.homework[i].done.toggle() }
                    } label: {
                        Image(systemName: h.done ? "checkmark.circle.fill" : "circle")
                            .font(.title3).foregroundColor(h.done ? .neonGreen : .secondary)
                    }
                    .buttonStyle(.plain)
                    Image(systemName: h.kind == "ujian" ? "testtube.2" : "doc.text")
                        .foregroundColor(h.kind == "ujian" ? .neonPink : .neonCyan)
                        .neonGlow(h.kind == "ujian" ? .neonPink : .neonCyan, radius: 5)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(h.kindLabel) · \(h.subject) \(h.title)".trimmingCharacters(in: .whitespaces)).strikethrough(h.done && h.score == nil)
                        Text(dueText(h.due) + (h.dueTime.isEmpty ? "" : " \(h.dueTime)") + (h.fromTeacher.isEmpty ? "" : " · dari \(h.fromTeacher)"))
                            .font(.caption).foregroundColor(dueColor(h))
                    }
                    Spacer()
                    if let sc = h.score {
                        Text(sc == sc.rounded() ? String(Int(sc)) : String(format: "%.1f", sc))
                            .font(.headline.monospacedDigit())
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.4)))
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
                Text("Profil ini mengikuti kode kelas, jadi tidak bisa dibagikan ulang.").foregroundColor(.secondary)
            } else {
                Text("Untuk guru, sekolah, atau bimbel: bagikan jadwal ini sebagai kode kelas. Murid dan orang tua cukup memasukkan kodenya, dan jadwal ikut berubah saat kamu mengubahnya.")
                    .foregroundColor(.secondary)
                if !prof.shareCode.isEmpty {
                    HStack(spacing: 12) {
                        Text(prof.shareCode)
                            .font(.system(size: 30, weight: .heavy, design: .monospaced))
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
            Text("Gabung kelas lain:").foregroundColor(.secondary)
            TextField("Kode kelas", text: $joinCode).frame(width: 140)
            Button("Gabung") {
                busy = true; joinError = nil
                sync.joinClass(code: joinCode) { err in
                    busy = false
                    if let e = err { joinError = e } else { joinCode = ""; selected = store.config.schools.last?.id }
                }
            }
            .disabled(busy || joinCode.trimmingCharacters(in: .whitespaces).count < 4)
            if let e = joinError { Text(e).foregroundColor(.red).font(.caption) }
        }
    }
}
