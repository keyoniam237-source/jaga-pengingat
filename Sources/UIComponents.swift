import SwiftUI
import AppKit

enum JagaInfo {
    static let appName = "Jagaku"
    static let version = "2.0"
    /// Nomor WhatsApp JAGA untuk upgrade Pro (format 62…). Kosong = tombol membuka website.
    static let supportWA = ""
    static let website = "https://jagapatner.my.id"

    static func openUpgrade() {
        let s = supportWA.isEmpty
            ? website
            : "https://wa.me/\(supportWA)?text=" + ("Halo JAGA, saya mau upgrade Jagaku ke Pro."
                .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")
        if let u = URL(string: s) { NSWorkspace.shared.open(u) }
    }
}

/// Tema tampilan: "" atau "jarvis" = Jarvis (bawaan), "natural" = kartu terang/gelap biasa.
enum JagaTheme {
    static let key = "ui.theme"
    static var jarvis: Bool { UserDefaults.standard.string(forKey: key) != "natural" }

    static func applyAppearance() {
        NSApp.appearance = jarvis ? NSAppearance(named: .darkAqua) : nil
    }
}

extension Color {
    static let jagaNavy = Color(red: 20 / 255, green: 36 / 255, blue: 72 / 255)
    static let jagaNavy2 = Color(red: 34 / 255, green: 62 / 255, blue: 118 / 255)
    // palet natural & profesional; tema Jarvis = palet layar bola
    static var jagaGold: Color { JagaTheme.jarvis ? .emasJ : Color(red: 0.79, green: 0.60, blue: 0.16) }
    static var neonPink: Color { JagaTheme.jarvis ? .merahJ : Color(red: 0.78, green: 0.35, blue: 0.27) }
    static var neonCyan: Color { JagaTheme.jarvis ? .cahaya : Color(red: 0.19, green: 0.42, blue: 0.70) }
    static var neonPurple: Color { JagaTheme.jarvis ? Color(red: 0.62, green: 0.70, blue: 1.0) : Color(red: 0.24, green: 0.33, blue: 0.58) }
    static var neonGreen: Color { JagaTheme.jarvis ? Color(red: 0.42, green: 0.90, blue: 0.76) : Color(red: 0.18, green: 0.55, blue: 0.36) }
    static var neonBg: Color { JagaTheme.jarvis ? Color(red: 0.018, green: 0.036, blue: 0.055) : Color(NSColor.windowBackgroundColor) }
    static var neonCard: Color { JagaTheme.jarvis ? Color(red: 0.03, green: 0.075, blue: 0.11) : Color(NSColor.controlBackgroundColor) }
}

extension View {
    /// Tema Natural: tanpa efek. Tema Jarvis: cahaya lembut di sekitar ikon & angka.
    @ViewBuilder func neonGlow(_ c: Color, radius: CGFloat = 8) -> some View {
        if JagaTheme.jarvis { self.shadow(color: c.opacity(0.45), radius: radius * 0.6) } else { self }
    }
}

enum Page: String, CaseIterable, Identifiable {
    case web, home, schedule, gym, todo, school, prayer, tasbih, focus, notif, voice, account, settings, sunnah, quran, rekam, buku, hp, tangan
    var id: String { rawValue }

    var title: String {
        switch self {
        case .web: return "Jagaku Web"
        case .home: return "Beranda"
        case .schedule: return "Jadwal & Alarm"
        case .gym: return "Gym"
        case .todo: return "To-do"
        case .school: return UserType.current == "pekerja" ? "Kerja" : "Sekolah"
        case .prayer: return "Sholat & Puasa"
        case .tasbih: return "Tasbih"
        case .focus: return "Timer Fokus"
        case .notif: return "Pesan di Touch Bar"
        case .account: return "Akun & Sinkron"
        case .settings: return "Pengaturan"
        case .voice: return "Asisten Suara"
        case .sunnah: return "Sunnah"
        case .quran: return "Quran"
        case .rekam: return "Rekam Bacaan"
        case .buku: return "Ruang Baca"
        case .hp: return "Kendali HP"
        case .tangan: return "Kendali Tangan"
        }
    }

    var blurb: String {
        switch self {
        case .web: return "Selalu versi terbaru dari website"
        case .home: return "Ringkasan hari ini dan agenda"
        case .schedule: return "Pengingat dan alarm harian"
        case .gym: return "Latihan dan catatan gym"
        case .todo: return "Daftar tugas hari ini"
        case .school: return UserType.current == "pekerja" ? "Jadwal kegiatan kerja" : "Jadwal pelajaran dan nilai"
        case .prayer: return "Waktu sholat dan puasa"
        case .sunnah: return "Amalan sunnah harian"
        case .quran: return "Baca Al-Quran"
        case .rekam: return "Rekam dan simak hafalan"
        case .buku: return "Rak buku dan novelmu"
        case .hp: return "Layar, kamera, dan rekaman HP"
        case .tangan: return "Bentuk jari jadi perintah"
        case .tasbih: return "Hitungan dzikir"
        case .voice: return "Hai Jaga, perintah suara"
        case .focus: return "Sesi fokus dan istirahat"
        case .notif: return "Pesan tampil di Touch Bar"
        case .account: return "Masuk dan sinkron data"
        case .settings: return "Atur Jagaku"
        }
    }

    var icon: String {
        switch self {
        case .web: return "globe"
        case .home: return "house"
        case .school: return UserType.current == "pekerja" ? "briefcase" : "backpack"
        case .schedule: return "alarm"
        case .gym: return "flame"
        case .todo: return "checklist"
        case .prayer: return "moon.stars"
        case .tasbih: return "circle.grid.cross"
        case .focus: return "timer"
        case .notif: return "bubble.left.and.bubble.right"
        case .account: return "person.crop.circle"
        case .settings: return "gearshape"
        case .voice: return "mic.circle"
        case .sunnah: return "sparkles"
        case .quran: return "book"
        case .rekam: return "waveform"
        case .buku: return "books.vertical"
        case .hp: return "iphone"
        case .tangan: return "hand.raised"
        }
    }
}

final class Router: ObservableObject {
    /// nil = layar utama: Jarvis (minimalis), atau semua menu kalau `semua` / tampilan lengkap dipilih
    @Published var page: Page? = LayarJarvis.aktif ? nil : .web
    @Published var semua = false
}

/// Kumpulan aksi yang disediakan AppDelegate untuk tampilan.
final class AppActions {
    var testItem: (AgendaItem) -> Void = { _ in }
    var testNotif: () -> Void = {}
    var showTouchBar: (TouchBarController.Mode) -> Void = { _ in }
    var agendaToday: () -> [AgendaItem] = { [] }
    var agendaFor: (Date) -> [AgendaItem] = { _ in [] }
    var nextPrayer: () -> (name: String, date: Date)? = { nil }
    var location: LocationService?
}

let systemSounds = ["Glass", "Ping", "Hero", "Submarine", "Funk", "Purr", "Blow",
                    "Bottle", "Frog", "Morse", "Pop", "Sosumi", "Tink", "Basso"]
let dayNames = ["Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"]

func openURL(_ s: String) {
    if let url = URL(string: s) { NSWorkspace.shared.open(url) }
}

// MARK: - Komponen tampilan

struct Card<Content: View>: View {
    let title: String?
    let icon: String?
    let content: Content

    init(_ title: String? = nil, icon: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let t = title {
                HStack(spacing: 8) {
                    if let i = icon {
                        GlassIcon(symbol: i.replacingOccurrences(of: ".fill", with: ""), size: 28)
                    }
                    Text(t).font(Font.j(.headline))
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PanelBG(16))
        .muncul()
    }
}

struct PageScroll<Content: View>: View {
    let title: String
    let subtitle: String
    let content: Content

    init(_ title: String, subtitle: String = "", @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    TeksSandi(title).font(.jaga(size: 34, weight: .bold))
                    if !subtitle.isEmpty {
                        Text(subtitle).foregroundColor(.redup)
                    }
                }
                .padding(.bottom, 4)
                content
            }
            .padding(24)
            .frame(maxWidth: JagaTheme.jarvis ? 1180 : 900, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: JagaTheme.jarvis ? .center : .leading)
        }
        .background(Color.neonLatar)
    }
}

struct Badge: View {
    let text: String
    var color: Color = .jagaGold
    var body: some View {
        Text(text)
            .font(Font.j(.caption).weight(.semibold))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Kapsul().fill(color.opacity(0.18)))
            .foregroundColor(color)
    }
}

struct StatTile: View {
    let icon: String      // SF Symbol (garis)
    let title: String
    let value: String
    var sub: String = ""
    var color: Color = .neonCyan
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                GlassIcon(symbol: icon, size: 34)
                Text(title).font(Font.j(.subheadline)).foregroundColor(.redup)
            }
            Text(value).font(.jaga(size: 24, weight: .bold, design: .rounded)).foregroundColor(.primary)
                .neonGlow(color, radius: 6).lineLimit(1)
            if !sub.isEmpty { Text(sub).font(Font.j(.caption)).foregroundColor(.redup).lineLimit(1) }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PanelBG(16, aksen: JagaTheme.jarvis ? color : .cahaya))
        .muncul()
    }
}

/// Menampilkan isi hanya untuk pengguna Pro (atau masa uji coba).
struct ProGate<Content: View>: View {
    @ObservedObject var sync: SyncService
    let feature: String
    let router: Router
    let content: Content

    init(sync: SyncService, feature: String, router: Router, @ViewBuilder content: () -> Content) {
        self.sync = sync
        self.feature = feature
        self.router = router
        self.content = content()
    }

    var body: some View {
        if sync.isPro {
            content
        } else {
            Card {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "lock").font(Font.j(.title2)).foregroundColor(.jagaGold).neonGlow(.jagaGold, radius: 10)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(feature) termasuk fitur Pro").font(Font.j(.headline))
                        Text(sync.isLoggedIn
                             ? "Masa uji coba sudah berakhir. Upgrade ke Pro untuk membuka semua fitur."
                             : "Masuk dengan nomor WhatsApp untuk mencoba semua fitur Pro gratis 14 hari.")
                            .foregroundColor(.redup)
                    }
                    Spacer()
                    if sync.isLoggedIn {
                        Button("Upgrade ke Pro") { router.page = .account }
                    } else {
                        Button("Coba gratis 14 hari") { router.page = .account }
                    }
                }
            }
        }
    }
}


/// Ikon kaca buram: kotak membulat transparan biru keabuan, garis tepi putih tipis, ikon garis putih.
struct GlassIcon: View {
    let symbol: String
    var size: CGFloat = 32
    var active: Bool = true

    var body: some View {
        if JagaTheme.jarvis { IkonHologram(symbol: symbol, size: size) } else { kaca }
    }

    private var kaca: some View {
        let r = size * 0.28
        return ZStack {
            RoundedRectangle(cornerRadius: r, style: .continuous)
                .fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: r, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.60, green: 0.67, blue: 0.88).opacity(active ? 0.70 : 0.40),
                                              Color(red: 0.27, green: 0.36, blue: 0.59).opacity(active ? 0.60 : 0.30)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            RoundedRectangle(cornerRadius: r, style: .continuous)
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.70), .white.opacity(0.25)],
                                             startPoint: .top, endPoint: .bottom), lineWidth: 1)
            Image(systemName: symbol)
                .font(.system(size: size * 0.46, weight: .light))
                .foregroundColor(.white.opacity(active ? 0.95 : 0.75))
        }
        .frame(width: size, height: size)
        .shadow(color: Color(red: 0.08, green: 0.14, blue: 0.28).opacity(0.18), radius: 4, y: 2)
    }
}
