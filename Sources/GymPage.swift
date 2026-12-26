import SwiftUI
import AppKit

private let gymTemplates: [(String, [(String, Int, Int)])] = [
    ("Full body", [("Squat", 3, 10), ("Bench press", 3, 10), ("Barbell row", 3, 10), ("Overhead press", 3, 10), ("Plank (detik)", 3, 45)]),
    ("Push", [("Bench press", 4, 8), ("Incline dumbbell press", 3, 10), ("Overhead press", 3, 10), ("Lateral raise", 3, 15), ("Triceps pushdown", 3, 12)]),
    ("Pull", [("Deadlift", 3, 5), ("Lat pulldown", 3, 10), ("Seated row", 3, 10), ("Face pull", 3, 15), ("Biceps curl", 3, 12)]),
    ("Legs", [("Squat", 4, 8), ("Romanian deadlift", 3, 10), ("Leg press", 3, 12), ("Leg curl", 3, 12), ("Calf raise", 4, 15)]),
    ("Upper", [("Bench press", 4, 8), ("Barbell row", 4, 8), ("Overhead press", 3, 10), ("Lat pulldown", 3, 10), ("Biceps curl", 3, 12), ("Triceps pushdown", 3, 12)]),
    ("Lower", [("Squat", 4, 8), ("Romanian deadlift", 3, 10), ("Lunges", 3, 12), ("Leg curl", 3, 12), ("Calf raise", 4, 15)]),
    ("Core / perut", [("Plank (detik)", 3, 45), ("Crunch", 3, 20), ("Leg raise", 3, 15), ("Russian twist", 3, 20), ("Mountain climber (detik)", 3, 30)]),
    ("HIIT", [("Burpee", 4, 12), ("Jump squat", 4, 15), ("Push-up", 4, 12), ("High knees (detik)", 4, 30), ("Mountain climber (detik)", 4, 30)]),
    ("Lari / kardio", [("Pemanasan jalan (menit)", 1, 5), ("Lari (menit)", 1, 30), ("Pendinginan jalan (menit)", 1, 5), ("Peregangan (menit)", 1, 5)]),
    ("Rest / pemulihan", [("Jalan santai (menit)", 1, 20), ("Peregangan (menit)", 1, 10), ("Foam rolling (menit)", 1, 10)]),
]
/// Satuan "rep" untuk gerakan berbasis waktu.
func gymUnit(_ name: String) -> String { name.contains("(menit)") ? "menit" : name.contains("(detik)") ? "detik" : "rep" }
private let activityLevels: [(Double, String)] = [(1.2, "Jarang olahraga"), (1.375, "Ringan (1–3x/minggu)"), (1.55, "Sedang (3–5x/minggu)"), (1.725, "Berat (6–7x/minggu)"), (1.9, "Sangat berat / kerja fisik")]
private let goals: [(String, String)] = [("turun", "Turunkan lemak"), ("jaga", "Jaga berat"), ("naik", "Tambah otot")]

func fmt1(_ v: Double) -> String {
    let f = NumberFormatter(); f.locale = Locale(identifier: "id_ID"); f.maximumFractionDigits = 1; f.minimumFractionDigits = 0
    return f.string(from: NSNumber(value: v)) ?? String(format: "%.1f", v)
}
func fmt0(_ v: Double) -> String {
    let f = NumberFormatter(); f.locale = Locale(identifier: "id_ID"); f.maximumFractionDigits = 0; f.numberStyle = .decimal
    return f.string(from: NSNumber(value: v.rounded())) ?? "\(Int(v))"
}
private func parseNum(_ s: String) -> Double { Double(s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) ?? 0 }
private func dayLabel(_ key: String) -> String {
    guard let d = Store.dayFormatter.date(from: key) else { return key }
    let f = DateFormatter(); f.locale = Locale(identifier: "id_ID"); f.dateFormat = "d MMM"; return f.string(from: d)
}

struct GymPoint: Identifiable { let id = UUID(); let d: String; let v: Double }

/// Grafik garis satu seri (gaya sama dengan versi HP).
struct GymLineChart: View {
    let title: String
    let unit: String
    let points: [GymPoint]
    @State private var hover: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).fontWeight(.semibold)
                Spacer()
                if let i = hover, i < pts.count { Text("\(dayLabel(pts[i].d)): \(fmt1(pts[i].v)) \(unit)").font(Font.j(.caption)).foregroundColor(.redup) }
            }
            GeometryReader { geo in
                let W = geo.size.width, H = geo.size.height, L: CGFloat = 46, R: CGFloat = 12, T: CGFloat = 10, B: CGFloat = 22
                let sc = scale
                let x = { (i: Int) -> CGFloat in pts.count == 1 ? L + (W - L - R) / 2 : L + CGFloat(i) * (W - L - R) / CGFloat(pts.count - 1) }
                let y = { (v: Double) -> CGFloat in T + CGFloat((sc.hi - v) / (sc.hi - sc.lo)) * (H - T - B) }
                ZStack(alignment: .topLeading) {
                    ForEach(sc.ticks, id: \.self) { t in
                        Path { p in p.move(to: CGPoint(x: L, y: y(t))); p.addLine(to: CGPoint(x: W - R, y: y(t))) }
                            .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                        Text(sc.label(t)).font(.jaga(size: 10)).foregroundColor(.redup)
                            .frame(width: L - 6, alignment: .trailing).position(x: (L - 6) / 2, y: y(t))
                    }
                    if pts.count > 1 {
                        Path { p in
                            for (i, pt) in pts.enumerated() { let c = CGPoint(x: x(i), y: y(pt.v)); i == 0 ? p.move(to: c) : p.addLine(to: c) }
                        }.stroke(Color.neonCyan, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    }
                    ForEach(Array(pts.enumerated()), id: \.offset) { i, pt in
                        Circle().fill(Color.neonCyan).frame(width: hover == i ? 11 : 8, height: hover == i ? 11 : 8)
                            .overlay(Circle().stroke(Color.neonCard, lineWidth: 2))
                            .position(x: x(i), y: y(pt.v))
                        Color.clear.frame(width: 28, height: 28).contentShape(Rectangle())
                            .position(x: x(i), y: y(pt.v))
                            .onHover { h in hover = h ? i : (hover == i ? nil : hover) }
                    }
                    if let lastPt = pts.last {
                        Text("\(lastPt.v >= 100 ? fmt0(lastPt.v) : fmt1(lastPt.v)) \(unit)").font(.jaga(size: 11, weight: .bold))
                            .position(x: x(pts.count - 1) - 26, y: max(8, y(lastPt.v) - 12))
                    }
                    Text(dayLabel(pts.first?.d ?? "")).font(.jaga(size: 10)).foregroundColor(.redup).position(x: L + 20, y: H - 8)
                    if pts.count > 1 { Text(dayLabel(pts.last?.d ?? "")).font(.jaga(size: 10)).foregroundColor(.redup).position(x: W - R - 20, y: H - 8) }
                }
            }
            .frame(height: 170)
        }
    }

    private var pts: [GymPoint] { Array(points.suffix(30)) }
    private var scale: (lo: Double, hi: Double, ticks: [Double], label: (Double) -> String) {
        let v = pts.map(\.v)
        var lo = v.min() ?? 0, hi = v.max() ?? 1
        if hi - lo < 1 { lo -= 1; hi += 1 }
        let raw = (hi - lo) / 3, mag = pow(10, floor(log10(raw)))
        let step = [1, 2, 2.5, 5, 10].map { $0 * mag }.first { $0 >= raw } ?? raw
        lo = floor(lo / step) * step; hi = ceil(hi / step) * step; if hi == lo { hi = lo + step }
        var ticks: [Double] = []; var t = lo
        while t <= hi + step / 2 { ticks.append(t); t += step }
        let whole = step == step.rounded()
        return (lo, hi, ticks, { whole ? fmt0($0) : fmt1($0) })
    }
}

private struct StatBox: View {
    let k: String, v: String
    var sub = ""
    var tone: Color = .neonGreen
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(k).font(Font.j(.caption)).foregroundColor(.redup)
            Text(v).font(.jaga(size: 18, weight: .bold, design: .rounded)).lineLimit(2)
            if !sub.isEmpty { Badge(text: sub, color: tone) }
        }
        .padding(10).frame(maxWidth: .infinity, minHeight: 70, alignment: .topLeading)
        .overlay(RoundedRectangle(cornerRadius: .sudut(12)).stroke(Color.primary.opacity(0.12)))
    }
}

struct GymPage: View {
    @ObservedObject var store: Store
    @State private var editing: GymPlan?
    @State private var logging: GymPlan?
    @State private var exName = ""
    @State private var showBody = false
    @State private var peraga: GymPlan?
    @State private var showProfile = false
    @State private var quickW = ""
    @State private var quickErr: String?

    private var plans: [GymPlan] { store.config.gymPlans.sorted { ($0.hour * 60 + $0.minute, $0.createdAt) < ($1.hour * 60 + $1.minute, $1.createdAt) } }
    private var workouts: [GymLog] { store.config.gymLogs.filter { $0.type == "workout" }.sorted { ($0.date, $0.at) < ($1.date, $1.at) } }
    private var bodyLogs: [GymLog] { store.config.gymLogs.filter { $0.type == "body" }.sorted { ($0.date, $0.at) < ($1.date, $1.at) } }
    private var calc: BodyCalc { BodyCalc(profile: store.config.body.isSet ? store.config.body : nil, logs: store.config.gymLogs) }

    var body: some View {
        PageScroll("Gym", subtitle: "Program latihan, catatan set & repetisi, grafik progres, dan hitungan badan otomatis. Tersinkron dengan Jagaku di HP.") {
            todayCard
            plansCard
            progressCard
            bodyCard
        }
        .sheet(item: $editing) { p in PlanEditor(plan: p, isNew: !store.config.gymPlans.contains { $0.id == p.id }, onSave: savePlan, onDelete: deletePlan, onClose: { editing = nil }) }
        .sheet(item: $peraga) { p in PeragaanSheet(judul: p.name, isi: p.exercises) { peraga = nil } }
        .sheet(item: $logging) { p in WorkoutLogger(plan: p, history: workouts, onSave: { log in upsertLog(log); exName = log.ex.first?.name ?? exName; logging = nil }, onClose: { logging = nil }) }
        .sheet(isPresented: $showProfile) {
            ProfileEditor(profile: store.config.body, last: calc) { b, w, wa, ne, hi in
                var cfg = store.config; cfg.body = b; store.config = cfg
                saveBody(w, wa, ne, hi, Store.todayKey); showProfile = false
            } onClose: { showProfile = false }
        }
        .sheet(isPresented: $showBody) { BodyLogger(female: store.config.body.sex == "p", last: calc) { log in saveBody(log.weight, log.waist, log.neck, log.hip, log.date); showBody = false } onClose: { showBody = false } }
    }

    // MARK: kartu
    private var todayCard: some View {
        let wd = Calendar.current.component(.weekday, from: Date()), tk = Store.todayKey
        let today = plans.filter { $0.days.contains(wd) }
        return Card("Latihan hari ini", icon: "flame") {
            if today.isEmpty {
                Text(plans.isEmpty ? "Belum ada program. Buat program di bawah." : "Hari ini jadwal istirahat. Pemulihan juga bagian dari latihan.").foregroundColor(.redup)
            }
            ForEach(today) { p in
                let done = workouts.first { $0.planId == p.id.uuidString.lowercased() && $0.date == tk }
                HStack {
                    VStack(alignment: .leading) {
                        Text(p.name).fontWeight(.semibold)
                        Text("\(p.timeText) · \(p.exercises.count) gerakan\(done != nil ? " · ✓ selesai, volume \(fmt0(done!.volume)) kg" : "")").font(Font.j(.caption)).foregroundColor(.redup)
                    }
                    Spacer()
                    if p.exercises.contains(where: { !Gerakan.cari($0.name).isEmpty }) { Button("Contoh gerakan") { peraga = p } }
                    Button(done == nil ? "Mulai latihan" : "Ubah catatan") { logging = p }
                }
                DeretGerakan(ex: p.exercises, ukuran: 74) { peraga = p }
            }
        }
    }

    private var plansCard: some View {
        Card("Program latihan", icon: "calendar") {
            ForEach(plans) { p in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(p.name).fontWeight(.semibold)
                        Text("\(daysText(p.days)) · \(p.timeText)\(p.remind ? " · ada alarm" : "")").font(Font.j(.caption)).foregroundColor(.redup)
                        Text(p.exercises.map { "\($0.name) \($0.sets)×\($0.reps)\($0.weight > 0 ? " @\(fmt1($0.weight))kg" : "")" }.joined(separator: " · "))
                            .font(Font.j(.caption)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Button("Contoh") { peraga = p }.disabled(!p.exercises.contains { !Gerakan.cari($0.name).isEmpty })
                    Button("Catat") { logging = p }
                    Button("Ubah") { editing = p }
                }
                Divider()
            }
            HStack {
                Button { editing = GymPlan() } label: { Label("Program baru", systemImage: "plus") }
                Menu("Mulai dari contoh") {
                    ForEach(gymTemplates, id: \.0) { t in
                        Button(t.0) {
                            var p = GymPlan(); p.name = t.0; p.type = t.0
                            p.exercises = t.1.map { GymExercise(name: $0.0, sets: $0.1, reps: $0.2) }
                            editing = p
                        }
                    }
                }.fixedSize()
            }
        }
    }

    private var progressCard: some View {
        let names = Array(NSOrderedSet(array: workouts.flatMap { $0.ex.filter { $0.sets.contains { $0.r > 0 } }.map(\.name) })) as? [String] ?? []
        let sel = names.contains(exName) ? exName : (names.first ?? "")
        var rows: [(d: String, sets: [GymSet], top: Double, vol: Double, reps: Int, best: Double)] = []
        for l in workouts {
            guard let e = l.ex.first(where: { $0.name == sel }) else { continue }
            let ss = e.sets.filter { $0.r > 0 }; if ss.isEmpty { continue }
            rows.append((l.date, ss, ss.map(\.w).max() ?? 0, ss.reduce(0) { $0 + Double($1.r) * $1.w }, ss.reduce(0) { $0 + $1.r }, ss.map { e1rm($0.w, $0.r) }.max() ?? 0))
        }
        let weekAgo = Store.dayFormatter.string(from: Date().addingTimeInterval(-7 * 86400))
        let week = workouts.filter { $0.date >= weekAgo }
        return Card("Progres latihan", icon: "chart.xyaxis.line") {
            if workouts.isEmpty {
                Text("Catat latihan pertamamu. Grafik kekuatan & volume muncul di sini.").foregroundColor(.redup)
            } else {
                HStack { StatBox(k: "Sesi 7 hari", v: "\(week.count)"); StatBox(k: "Volume 7 hari", v: "\(fmt0(week.reduce(0) { $0 + $1.volume })) kg") }
                Picker("Gerakan", selection: Binding(get: { sel }, set: { exName = $0 })) { ForEach(names, id: \.self) { Text($0).tag($0) } }.frame(maxWidth: 360)
                if let last = rows.last {
                    let prev = rows.count > 1 ? rows[rows.count - 2] : nil
                    let pct = (prev?.vol ?? 0) > 0 && last.vol > 0 ? Int(((last.vol - prev!.vol) / prev!.vol * 100).rounded()) : nil
                    HStack {
                        StatBox(k: "Beban terberat", v: "\(fmt1(rows.map { $0.top }.max() ?? 0)) kg")
                        StatBox(k: "Perkiraan 1RM", v: "\(fmt1(rows.map { $0.best }.max() ?? 0)) kg", sub: "rumus Epley")
                        StatBox(k: "Sesi terakhir", v: last.sets.map { "\($0.r)\($0.w > 0 ? "×" + fmt1($0.w) : "")" }.joined(separator: ", "),
                                sub: pct.map { "\($0 >= 0 ? "+" : "")\($0)% volume" } ?? "", tone: (pct ?? 0) < 0 ? .jagaGold : .neonGreen)
                        StatBox(k: "Total repetisi", v: "\(last.reps)", sub: dayLabel(last.d))
                    }
                    let oneRM = rows.filter { $0.best > 0 }.map { GymPoint(d: $0.d, v: $0.best) }
                    if !oneRM.isEmpty { GymLineChart(title: "Perkiraan 1RM \(sel) (kg)", unit: "kg", points: oneRM) }
                    else { Text("Isi beban (kg) saat mencatat supaya grafik kekuatan muncul.").font(Font.j(.caption)).foregroundColor(.redup) }
                    if rows.count > 1 { GymLineChart(title: "Volume \(sel) per sesi (kg)", unit: "kg", points: rows.filter { $0.vol > 0 }.map { GymPoint(d: $0.d, v: $0.vol) }) }
                }
                DisclosureGroup("Riwayat latihan (\(workouts.count))") {
                    ForEach(workouts.reversed().prefix(15)) { l in
                        HStack {
                            Text("\(l.planName ?? "Latihan") · \(dayLabel(l.date)) · \(l.ex.count) gerakan · \(fmt0(l.volume)) kg\(l.dur > 0 ? " · \(l.dur) mnt" : "")\(l.feel.map { " · " + $0 } ?? "")").font(Font.j(.callout))
                            Spacer()
                            Button("Hapus") { store.config.gymLogs.removeAll { $0.id == l.id } }
                        }
                    }
                }
            }
        }
    }

    private var bodyCard: some View {
        let c = calc, b = store.config.body
        return Card("Badan saya", icon: "heart.text.square") {
            if !b.isSet {
                Text("Isi jenis kelamin, umur dan tinggi badan sekali saja. Setelah itu BMI, persentase lemak, kalori harian dan kebutuhan protein dihitung otomatis setiap kamu mencatat berat.").foregroundColor(.redup)
                Button { showProfile = true } label: { Label("Isi data badan", systemImage: "slider.horizontal.3") }
            } else {
                if c.w == 0 {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Masukkan berat badanmu").fontWeight(.semibold)
                        Text("Setelah diisi, BMI, kalori harian, target kalori, protein & air langsung terhitung otomatis.").font(Font.j(.caption)).foregroundColor(.redup)
                        HStack {
                            TextField("Berat (kg), mis. 70,5", text: $quickW).frame(maxWidth: 200)
                            Button("Hitung") {
                                let w = parseNum(quickW)
                                if w < 25 || w > 300 { quickErr = "Isi berat badan 25–300 kg."; return }
                                quickErr = nil; quickW = ""; saveBody(w, 0, 0, 0, Store.todayKey)
                            }.keyboardShortcut(.defaultAction)
                        }
                        if let e = quickErr { Text(e).foregroundColor(.red).font(Font.j(.caption)) }
                    }
                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(RoundedRectangle(cornerRadius: .sudut(12)).stroke(Color.neonCyan.opacity(0.6), lineWidth: 1.5))
                }
                let cols = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
                LazyVGrid(columns: cols, spacing: 8) {
                    StatBox(k: "Berat", v: c.w > 0 ? "\(fmt1(c.w)) kg" : "—", sub: c.dW.map { "\($0 > 0 ? "+" : "")\(fmt1($0)) kg sejak awal" } ?? "")
                    StatBox(k: "BMI", v: c.bmi.map(fmt1) ?? "—", sub: c.bmiCat ?? "", tone: c.bmiCat == "Normal" ? .neonGreen : .jagaGold)
                    StatBox(k: "Lemak tubuh", v: c.fat.map { fmt1($0) + "%" } ?? "—", sub: c.fatCat ?? ("klik Catat: isi pinggang & leher" + (c.male ? "" : " & pinggul")), tone: ["Atletis", "Bugar"].contains(c.fatCat ?? "") ? .neonGreen : .jagaGold)
                    StatBox(k: "Massa lemak", v: c.fatKg.map { fmt1($0) + " kg" } ?? "—", sub: c.lean.map { "tanpa lemak \(fmt1($0)) kg" } ?? "")
                    StatBox(k: "BMR (istirahat)", v: c.bmr.map { fmt0($0) + " kkal" } ?? "—")
                    StatBox(k: "Kalori harian", v: c.tdee.map { fmt0($0) + " kkal" } ?? "—", sub: c.tdee != nil ? "untuk menjaga berat" : "")
                    StatBox(k: "Target kalori", v: c.target.map { fmt0($0) + " kkal" } ?? "—", sub: goals.first { $0.0 == c.goal }?.1 ?? "")
                    StatBox(k: "Protein / hari", v: c.protein.map { fmt0($0) + " g" } ?? "—", sub: c.water.map { "air ± \(fmt1($0)) L" } ?? "")
                }
                if let i = c.ideal { Text("Berat ideal (BMI normal) untuk tinggi \(fmt1(c.h)) cm: \(fmt0(i.0))–\(fmt0(i.1)) kg.").foregroundColor(.redup) }
                HStack {
                    Button { showBody = true } label: { Label("Catat berat & ukuran", systemImage: "plus") }
                    Button("Ubah data badan") { showProfile = true }
                }
                let ws = bodyLogs.filter { $0.weight > 0 }.map { GymPoint(d: $0.date, v: $0.weight) }
                if !ws.isEmpty { GymLineChart(title: "Berat badan (kg)", unit: "kg", points: ws) }
                let fs = fatSeries
                if !fs.isEmpty { GymLineChart(title: "Lemak tubuh (%)", unit: "%", points: fs) }
                Text("Perkiraan: lemak tubuh memakai rumus US Navy (pita ukur), kalori memakai Mifflin-St Jeor/Katch-McArdle. Hasil bisa berbeda dengan alat ukur; untuk kondisi kesehatan tertentu, konsultasikan ke dokter atau ahli gizi.")
                    .font(Font.j(.caption)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true)
                if !bodyLogs.isEmpty {
                    DisclosureGroup("Riwayat ukuran (\(bodyLogs.count))") {
                        ForEach(bodyLogs.reversed().prefix(12)) { l in
                            HStack {
                                Text(dayLabel(l.date)).fontWeight(.semibold)
                                Text([l.weight > 0 ? "\(fmt1(l.weight)) kg" : nil, l.waist > 0 ? "pinggang \(fmt1(l.waist))" : nil, l.neck > 0 ? "leher \(fmt1(l.neck))" : nil, l.hip > 0 ? "pinggul \(fmt1(l.hip))" : nil].compactMap { $0 }.joined(separator: " · "))
                                    .foregroundColor(.redup)
                                Spacer()
                                Button("Hapus") { store.config.gymLogs.removeAll { $0.id == l.id } }
                            }
                        }
                    }
                }
            }
        }
    }

    private var fatSeries: [GymPoint] {
        let b = store.config.body
        return bodyLogs.compactMap { l in
            BodyCalc.navyFat(male: b.sex != "p", h: b.height, waist: l.waist, neck: l.neck, hip: l.hip).map { GymPoint(d: l.date, v: $0) }
        }
    }

    private func daysText(_ d: [Int]) -> String {
        if d.count == 7 { return "Setiap hari" }
        if d.sorted() == [2, 3, 4, 5, 6] { return "Hari kerja" }
        return d.sorted().map { dayNames[$0 - 1] }.joined(separator: ", ")
    }

    // MARK: simpan
    /// Ukuran badan: satu catatan per hari (digabung), hitungan otomatis langsung diperbarui.
    private func saveBody(_ w: Double, _ wa: Double, _ ne: Double, _ hi: Double, _ day: String) {
        if w == 0 && wa == 0 && ne == 0 && hi == 0 { return }
        var l = store.config.gymLogs.last(where: { $0.type == "body" && $0.date == day }) ?? { var x = GymLog(); x.type = "body"; x.date = day; return x }()
        if w > 0 { l.weight = w }; if wa > 0 { l.waist = wa }; if ne > 0 { l.neck = ne }; if hi > 0 { l.hip = hi }
        upsertLog(l)
    }
    private func upsertLog(_ l: GymLog) {
        if let i = store.config.gymLogs.firstIndex(where: { $0.id == l.id }) { store.config.gymLogs[i] = l } else { store.config.gymLogs.append(l) }
    }
    /// Program + alarmnya disimpan sekaligus (alarm ikut Touch Bar, notifikasi HP & widget).
    private func savePlan(_ plan: GymPlan) {
        var cfg = store.config, p = plan
        let pid = p.id.uuidString.lowercased()
        cfg.reminders.removeAll { $0.gymPlan == pid && $0.id.uuidString.lowercased() != (p.remId ?? "") }
        if p.remind {
            let rid = p.remId.flatMap { UUID(uuidString: $0) } ?? UUID()
            p.remId = rid.uuidString.lowercased()
            var r = cfg.reminders.first { $0.id == rid } ?? Reminder(id: rid, hour: p.hour, minute: p.minute, emoji: "🏋️", title: "")
            r.hour = p.hour; r.minute = p.minute; r.days = p.days; r.emoji = "🏋️"; r.gymPlan = pid
            r.title = "Gym · " + p.name; r.message = p.exercises.prefix(4).map(\.name).joined(separator: ", ")
            if let i = cfg.reminders.firstIndex(where: { $0.id == rid }) { cfg.reminders[i] = r } else { cfg.reminders.append(r) }
        } else if let rid = p.remId.flatMap({ UUID(uuidString: $0) }) {
            cfg.reminders.removeAll { $0.id == rid }
        }
        if let i = cfg.gymPlans.firstIndex(where: { $0.id == p.id }) { cfg.gymPlans[i] = p } else { cfg.gymPlans.append(p) }
        store.config = cfg
        editing = nil
    }
    private func deletePlan(_ p: GymPlan) {
        var cfg = store.config
        let pid = p.id.uuidString.lowercased()
        cfg.reminders.removeAll { $0.gymPlan == pid || $0.id.uuidString.lowercased() == (p.remId ?? "-") }
        cfg.gymPlans.removeAll { $0.id == p.id }
        store.config = cfg
        editing = nil
    }
}

// MARK: - Lembar isian

private struct PlanEditor: View {
    @State var plan: GymPlan
    let isNew: Bool
    let onSave: (GymPlan) -> Void
    let onDelete: (GymPlan) -> Void
    let onClose: () -> Void
    @State private var time = Date()
    @State private var err: String?
    @State private var sure = false
    /// Baris gerakan sebagai teks, supaya angka yang diketik langsung tersimpan (tanpa harus tekan Enter).
    struct ExRow: Identifiable { var id: String; var name: String; var sets: String; var reps: String; var weight: String }
    @State private var rows: [ExRow] = []

    /// Isi gerakan sesuai jenis latihan; nama ikut diisi bila masih kosong / masih nama jenis sebelumnya.
    private func applyType(_ name: String, _ ex: [(String, Int, Int)]) {
        let trimmed = plan.name.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty || trimmed == plan.type || gymTemplates.contains(where: { $0.0 == trimmed }) { plan.name = name }
        plan.type = name
        rows = ex.map { ExRow(id: UUID().uuidString.lowercased(), name: $0.0, sets: "\($0.1)", reps: "\($0.2)", weight: "") }
        err = nil
    }

    private func dayBinding(_ d: Int) -> Binding<Bool> {
        Binding(get: { plan.days.contains(d) },
                set: { on in plan.days = on ? Array(Set(plan.days + [d])).sorted() : plan.days.filter { $0 != d } })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isNew ? "Program latihan baru" : "Ubah program").font(Font.j(.title2).bold())
            TextField("Nama, mis. Push day / Kaki", text: $plan.name)
            VStack(alignment: .leading, spacing: 6) {
                Text("Jenis latihan — pilih untuk mengisi gerakan otomatis, lalu hapus (×) yang tidak cocok").font(Font.j(.caption)).foregroundColor(.redup)
                ForEach(0..<2, id: \.self) { li in
                    let line = li == 0 ? Array(gymTemplates.prefix(5)) : Array(gymTemplates.dropFirst(5))
                    HStack(spacing: 6) {
                        ForEach(line, id: \.0) { t in
                            Toggle(t.0, isOn: Binding(get: { plan.type == t.0 }, set: { on in if on { applyType(t.0, t.1) } else { plan.type = "" } }))
                                .toggleStyle(.button)
                        }
                    }
                }
            }
            HStack(spacing: 6) {
                Text("Hari").foregroundColor(.redup).frame(width: 40, alignment: .leading)
                ForEach(1...7, id: \.self) { d in
                    Toggle(dayNames[d - 1], isOn: dayBinding(d)).toggleStyle(.button)
                }
                Spacer()
                Button("Sen–Jum") { plan.days = [2, 3, 4, 5, 6] }.buttonStyle(.borderless)
                Button("Setiap hari") { plan.days = Array(1...7) }.buttonStyle(.borderless)
            }
            HStack {
                DatePicker("Jam latihan", selection: $time, displayedComponents: .hourAndMinute)
                Toggle("Alarm pengingat", isOn: $plan.remind).padding(.leading, 16)
            }
            Text("Gerakan").fontWeight(.semibold)
            ScrollView {
                VStack(spacing: 6) {
                    HStack { Text("Nama gerakan").frame(maxWidth: .infinity, alignment: .leading); Text("Set").frame(width: 54); Text("Rep / menit").frame(width: 70); Text("Kg").frame(width: 64); Spacer().frame(width: 28) }
                        .font(Font.j(.caption)).foregroundColor(.redup)
                    ForEach($rows) { $e in
                        HStack {
                            TextField("mis. Squat", text: $e.name)
                            TextField("3", text: $e.sets).frame(width: 54)
                            TextField("10", text: $e.reps).frame(width: 70)
                            TextField("0", text: $e.weight).frame(width: 64)
                            Button { rows.removeAll { $0.id == e.id } } label: { Image(systemName: "xmark.circle") }.buttonStyle(.borderless).frame(width: 28).help("Hapus gerakan")
                        }
                    }
                }
            }.frame(minHeight: 120, maxHeight: 260)
            Button { rows.append(ExRow(id: UUID().uuidString.lowercased(), name: "", sets: "3", reps: "10", weight: "")) } label: { Label("Tambah gerakan", systemImage: "plus") }
            if let e = err { Text(e).foregroundColor(.red) }
            HStack {
                if !isNew {
                    Button(sure ? "Klik lagi untuk menghapus" : "Hapus program") { if sure { onDelete(plan) } else { sure = true } }.foregroundColor(.red)
                }
                Spacer()
                Button("Batal", action: onClose).keyboardShortcut(.cancelAction)
                Button("Simpan") {
                    var p = plan
                    p.name = p.name.trimmingCharacters(in: .whitespaces)
                    p.exercises = rows.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }.map { r in
                        var e = GymExercise(name: r.name.trimmingCharacters(in: .whitespaces), sets: min(12, max(1, Int(parseNum(r.sets)) == 0 ? 3 : Int(parseNum(r.sets)))),
                                            reps: min(200, max(1, Int(parseNum(r.reps)) == 0 ? 10 : Int(parseNum(r.reps)))), weight: min(1000, max(0, parseNum(r.weight))))
                        e.id = r.id; return e
                    }
                    if p.name.isEmpty { err = "Beri nama programnya."; return }
                    if p.exercises.isEmpty { err = "Tambahkan minimal satu gerakan."; return }
                    if p.days.isEmpty { err = "Pilih minimal satu hari latihan."; return }
                    let c = Calendar.current.dateComponents([.hour, .minute], from: time)
                    p.hour = c.hour ?? 17; p.minute = c.minute ?? 0
                    onSave(p)
                }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20).frame(width: 640)
        .onAppear {
            time = Calendar.current.date(bySettingHour: plan.hour, minute: plan.minute, second: 0, of: Date()) ?? Date()
            rows = plan.exercises.map { ExRow(id: $0.id, name: $0.name, sets: "\($0.sets)", reps: "\($0.reps)", weight: $0.weight > 0 ? fmt1($0.weight) : "") }
            if rows.isEmpty { rows = [ExRow(id: UUID().uuidString.lowercased(), name: "", sets: "3", reps: "10", weight: "")] }
        }
    }
}

private struct WorkoutLogger: View {
    let plan: GymPlan
    let history: [GymLog]
    let onSave: (GymLog) -> Void
    let onClose: () -> Void
    struct Row: Identifiable { let id = UUID(); var r = ""; var w = ""; var pr = ""; var pw = "" }
    struct ExRows: Identifiable { let id = UUID(); var name: String; var rows: [Row]; var prev: String }
    @State private var items: [ExRows] = []
    @State private var date = Date()
    @State private var existing: GymLog?
    @State private var err: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(plan.name).font(Font.j(.title2).bold())
            DatePicker("Tanggal", selection: $date, in: ...Date(), displayedComponents: .date).frame(maxWidth: 260)
            Text("Angka abu-abu = target/terakhir kali. Klik “Sesuai target” untuk menyalin, atau isi angka yang benar-benar kamu lakukan.").font(Font.j(.caption)).foregroundColor(.redup)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach($items) { $e in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                if let g = Gerakan.cari(e.name).first { HologramGerak(slug: g.slug, gerak: true).frame(width: 64, height: 64) }
                                Text(e.name).fontWeight(.semibold)
                                Spacer()
                                Button("✓ Sesuai target") { for i in e.rows.indices { if e.rows[i].r.isEmpty { e.rows[i].r = e.rows[i].pr }; if e.rows[i].w.isEmpty { e.rows[i].w = e.rows[i].pw } } }
                            }
                            if !e.prev.isEmpty { Text("Terakhir: \(e.prev)").font(Font.j(.caption)).foregroundColor(.redup) }
                            ForEach(Array(e.rows.indices), id: \.self) { i in
                                HStack {
                                    Text("Set \(i + 1)").frame(width: 48, alignment: .leading).foregroundColor(.redup)
                                    TextField(e.rows[i].pr, text: $e.rows[i].r).frame(width: 70); Text(gymUnit(e.name)).foregroundColor(.redup)
                                    TextField(e.rows[i].pw, text: $e.rows[i].w).frame(width: 80); Text("kg").foregroundColor(.redup)
                                }
                            }
                            Button("+ set") { let l = e.rows.last; e.rows.append(Row(pr: l.map { $0.r.isEmpty ? $0.pr : $0.r } ?? "10", pw: l.map { $0.w.isEmpty ? $0.pw : $0.w } ?? "")) }.buttonStyle(.borderless)
                        }
                        .padding(10).overlay(RoundedRectangle(cornerRadius: .sudut(10)).stroke(Color.primary.opacity(0.12)))
                    }
                }
            }.frame(minHeight: 200, maxHeight: 420)
            if let e = err { Text(e).foregroundColor(.red) }
            HStack {
                Spacer()
                Button("Batal", action: onClose).keyboardShortcut(.cancelAction)
                Button("Simpan latihan") {
                    let ex = items.map { GymLogExercise(name: $0.name, sets: $0.rows.map { GymSet(r: Int(parseNum($0.r)), w: parseNum($0.w)) }.filter { $0.r > 0 && $0.r <= 500 && $0.w >= 0 && $0.w <= 1000 }) }.filter { !$0.sets.isEmpty }
                    if ex.isEmpty { err = "Isi repetisi minimal satu set (atau klik ✓ Sesuai target)."; return }
                    var l = existing ?? GymLog()
                    l.type = "workout"; l.date = Store.dayFormatter.string(from: date); l.planId = plan.id.uuidString.lowercased(); l.planName = plan.name; l.ex = ex
                    onSave(l)
                }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20).frame(width: 520)
        .onAppear(perform: setup)
    }

    private func setup() {
        let pid = plan.id.uuidString.lowercased(), tk = Store.todayKey
        existing = history.first { $0.planId == pid && $0.date == tk }
        if let d = existing.flatMap({ Store.dayFormatter.date(from: $0.date) }) { date = d }
        items = plan.exercises.map { e in
            let prev = history.reversed().first { $0.id != existing?.id && $0.ex.contains { $0.name == e.name } }?.ex.first { $0.name == e.name }
            if let done = existing?.ex.first(where: { $0.name == e.name }) {
                return ExRows(name: e.name, rows: done.sets.map { Row(r: "\($0.r)", w: $0.w > 0 ? fmt1($0.w) : "") }, prev: "")
            }
            let rows = (0..<max(1, e.sets)).map { i -> Row in
                let ps = prev.flatMap { i < $0.sets.count ? $0.sets[i] : nil }
                return Row(pr: "\(ps?.r ?? e.reps)", pw: (ps?.w ?? e.weight) > 0 ? fmt1(ps?.w ?? e.weight) : "")
            }
            return ExRows(name: e.name, rows: rows, prev: prev.map { $0.sets.map { "\($0.r)\($0.w > 0 ? "×" + fmt1($0.w) : "")" }.joined(separator: ", ") } ?? "")
        }
    }
}

private struct ProfileEditor: View {
    @State var profile: BodyProfile
    let last: BodyCalc
    let onSave: (BodyProfile, Double, Double, Double, Double) -> Void
    let onClose: () -> Void
    @State private var age = ""
    @State private var height = ""
    @State private var weight = ""
    @State private var waist = ""
    @State private var neck = ""
    @State private var hip = ""
    @State private var err: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Data badan").font(Font.j(.title2).bold())
            Picker("Jenis kelamin", selection: $profile.sex) { Text("Laki-laki").tag("l"); Text("Perempuan").tag("p") }.pickerStyle(.segmented)
            HStack { TextField("Umur (tahun)", text: $age); TextField("Tinggi (cm)", text: $height); TextField("Berat sekarang (kg)", text: $weight) }
            HStack {
                TextField("Pinggang (cm, opsional)", text: $waist)
                TextField("Leher (cm, opsional)", text: $neck)
                if profile.sex == "p" { TextField("Pinggul (cm, opsional)", text: $hip) }
            }
            Text("Isi berat supaya BMI, kalori, protein & air langsung terhitung. Isi pinggang & leher\(profile.sex == "p" ? " & pinggul" : "") untuk persentase lemak tubuh.")
                .font(Font.j(.caption)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true)
            Picker("Aktivitas", selection: $profile.activity) { ForEach(activityLevels, id: \.0) { Text($0.1).tag($0.0) } }
            Picker("Tujuan", selection: $profile.goal) { ForEach(goals, id: \.0) { Text($0.1).tag($0.0) } }
            if let e = err { Text(e).foregroundColor(.red) }
            HStack {
                Spacer()
                Button("Batal", action: onClose).keyboardShortcut(.cancelAction)
                Button("Simpan") {
                    let a = parseNum(age), h = parseNum(height)
                    if a < 10 || a > 100 { err = "Isi umur 10–100 tahun."; return }
                    if h < 100 || h > 230 { err = "Isi tinggi badan dalam cm (100–230)."; return }
                    let W = parseNum(weight), WA = parseNum(waist), N = parseNum(neck), HI = profile.sex == "p" ? parseNum(hip) : 0
                    if W > 0 && (W < 25 || W > 300) { err = "Berat badan harus 25–300 kg."; return }
                    if (WA > 0 && (WA < 40 || WA > 250)) || (N > 0 && (N < 20 || N > 70)) || (HI > 0 && (HI < 50 || HI > 250)) { err = "Cek lagi ukuran lingkar (cm)."; return }
                    if WA > 0 && N > 0 && WA <= N { err = "Lingkar pinggang harus lebih besar dari leher."; return }
                    var p = profile; p.birthYear = Calendar.current.component(.year, from: Date()) - Int(a.rounded()); p.height = h
                    if !activityLevels.contains(where: { $0.0 == p.activity }) { p.activity = 1.375 }
                    // hanya kirim ukuran yang berubah supaya tidak membuat catatan dobel
                    func changed(_ v: Double, _ old: Double) -> Double { v > 0 && abs(v - old) >= 0.05 ? v : 0 }
                    onSave(p, changed(W, last.w), changed(WA, last.waist), changed(N, last.neck), changed(HI, last.hip))
                }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20).frame(width: 520)
        .onAppear {
            if profile.age > 0 { age = "\(profile.age)" }
            if profile.height > 0 { height = fmt1(profile.height) }
            if last.w > 0 { weight = fmt1(last.w) }
            if last.waist > 0 { waist = fmt1(last.waist) }
            if last.neck > 0 { neck = fmt1(last.neck) }
            if last.hip > 0 { hip = fmt1(last.hip) }
            if !activityLevels.contains(where: { $0.0 == profile.activity }) { profile.activity = 1.375 }
        }
    }
}

private struct BodyLogger: View {
    let female: Bool
    let last: BodyCalc
    let onSave: (GymLog) -> Void
    let onClose: () -> Void
    @State private var date = Date()
    @State private var w = ""
    @State private var waist = ""
    @State private var neck = ""
    @State private var hip = ""
    @State private var err: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Catat berat & ukuran").font(Font.j(.title2).bold())
            DatePicker("Tanggal", selection: $date, in: ...Date(), displayedComponents: .date).frame(maxWidth: 260)
            TextField(last.w > 0 ? "Berat (kg) — terakhir \(fmt1(last.w))" : "Berat (kg)", text: $w)
            Text("Untuk menghitung lemak tubuh, ukur dengan pita ukur (cm): pinggang setinggi pusar, leher di bawah jakun\(female ? ", pinggul di bagian terlebar" : ""). Boleh dikosongkan.")
                .font(Font.j(.caption)).foregroundColor(.redup).fixedSize(horizontal: false, vertical: true)
            HStack {
                TextField(last.waist > 0 ? "Pinggang (\(fmt1(last.waist)))" : "Pinggang (cm)", text: $waist)
                TextField(last.neck > 0 ? "Leher (\(fmt1(last.neck)))" : "Leher (cm)", text: $neck)
                if female { TextField(last.hip > 0 ? "Pinggul (\(fmt1(last.hip)))" : "Pinggul (cm)", text: $hip) }
            }
            if let e = err { Text(e).foregroundColor(.red) }
            HStack {
                Spacer()
                Button("Batal", action: onClose).keyboardShortcut(.cancelAction)
                Button("Simpan") {
                    let W = parseNum(w), WA = parseNum(waist), N = parseNum(neck), HI = female ? parseNum(hip) : 0
                    if W == 0 && WA == 0 && N == 0 && HI == 0 { err = "Isi minimal berat badan atau salah satu ukuran."; return }
                    if W > 0 && (W < 25 || W > 300) { err = "Berat badan harus 25–300 kg."; return }
                    if (WA > 0 && (WA < 40 || WA > 250)) || (N > 0 && (N < 20 || N > 70)) || (HI > 0 && (HI < 50 || HI > 250)) { err = "Cek lagi ukuran lingkar (cm)."; return }
                    if WA > 0 && N > 0 && WA <= N { err = "Lingkar pinggang harus lebih besar dari leher."; return }
                    var l = GymLog(); l.type = "body"; l.date = Store.dayFormatter.string(from: date)
                    l.weight = W; l.waist = WA; l.neck = N; l.hip = HI
                    onSave(l)
                }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20).frame(width: 460)
    }
}
