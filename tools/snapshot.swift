// Membuat gambar pratinjau widget desktop (dipakai CI). Bukan bagian aplikasi.
import AppKit
import SwiftUI

@available(macOS 13.0, *)
@MainActor
func run() {
    WidgetAssets.directory = FileManager.default.currentDirectoryPath + "/Resources"
    let store = Store.shared
    var cfg = store.config
    let now = Date()
    let cal = Calendar.current
    let wd = cal.component(.weekday, from: now)
    let c = cal.dateComponents([.hour, .minute], from: now)
    let n = (c.hour ?? 12) * 60 + (c.minute ?? 0)
    func t(_ m: Int) -> String { let x = max(0, min(1439, m)); return String(format: "%02d:%02d", x / 60, x % 60) }
    var prof = SchoolProfile(name: "Budi kelas 5A")
    func L(_ a: Int, _ b: Int, _ s: String, _ g: String) -> Lesson { var l = Lesson(day: wd, start: t(n + a), end: t(n + b), subject: s); l.teacher = g; return l }
    prof.lessons = [L(-60, -20, "Matematika", "Bu Rina"), L(-12, 28, "Bahasa Indonesia", "Bu Sari"), L(32, 72, "Bahasa Inggris", "Ms. Laila")]
    cfg.schools = [prof]
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
    func day(_ k: Int) -> String { f.string(from: cal.date(byAdding: .day, value: k, to: now)!) }
    var h1 = Homework(profileId: prof.id.uuidString.lowercased(), subject: "Matematika", title: "Hal. 45 no 1–10", kind: "pr", due: day(1))
    h1.dueTime = "07:00"
    let h2 = Homework(profileId: prof.id.uuidString.lowercased(), subject: "IPA", title: "Ulangan bab 3", kind: "ujian", due: day(3))
    let h3 = Homework(profileId: prof.id.uuidString.lowercased(), subject: "Bahasa Inggris", title: "Latihan vocabulary", kind: "latihan", due: day(5))
    cfg.homework = [h1, h2, h3]
    cfg.prayer.city = "Surakarta"; cfg.prayer.latitude = -7.5755; cfg.prayer.longitude = 110.8243
    store.config = cfg
    let sched = Scheduler(store: store)

    func render<V: View>(_ v: V, _ size: NSSize, _ name: String) {
        let card = ZStack {
            LinearGradient(colors: [Color(red: 0.78, green: 0.70, blue: 0.62), Color(red: 0.42, green: 0.45, blue: 0.50)], startPoint: .top, endPoint: .bottom)
            RoundedRectangle(cornerRadius: 22).fill(Color(white: 0.12, opacity: 0.78))
                .frame(width: size.width, height: size.height)
            v.frame(width: size.width, height: size.height)
        }
        .frame(width: size.width + 40, height: size.height + 40)
        .environment(\.colorScheme, .dark)
        let r = ImageRenderer(content: card)
        r.scale = 2
        guard let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { print("gagal", name); return }
        try? FileManager.default.createDirectory(atPath: "build/snapshots", withIntermediateDirectories: true)
        try? png.write(to: URL(fileURLWithPath: "build/snapshots/\(name).png"))
        print("ok", name)
    }
    render(PrayerWidgetView(store: store, scheduler: sched), DesktopWidgets.prayerSize, "widget-sholat")
    render(TodayWidgetView(store: store, scheduler: sched), DesktopWidgets.todaySize, "widget-hari-ini")
}

@main
struct SnapMain {
    @MainActor static func main() {
        if #available(macOS 13.0, *) { run() }
    }
}
