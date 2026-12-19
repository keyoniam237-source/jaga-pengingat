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

extension Color {
    static let jagaNavy = Color(red: 20 / 255, green: 36 / 255, blue: 72 / 255)
    static let jagaNavy2 = Color(red: 34 / 255, green: 62 / 255, blue: 118 / 255)
    static let jagaGold = Color(red: 0.79, green: 0.60, blue: 0.16)
    // palet natural & profesional (nama lama dipertahankan agar kode lain tetap jalan)
    static let neonPink = Color(red: 0.78, green: 0.35, blue: 0.27)     // merah bata
    static let neonCyan = Color(red: 0.19, green: 0.42, blue: 0.70)     // biru JAGA
    static let neonPurple = Color(red: 0.24, green: 0.33, blue: 0.58)   // navy lembut
    static let neonGreen = Color(red: 0.18, green: 0.55, blue: 0.36)    // hijau daun
    static let neonBg = Color(NSColor.windowBackgroundColor)
    static let neonCard = Color(NSColor.controlBackgroundColor)
}

extension View {
    /// Dulu efek neon; sekarang sengaja tanpa efek agar tampilan bersih & profesional.
    func neonGlow(_ c: Color, radius: CGFloat = 8) -> some View { self }
}

enum Page: String, CaseIterable, Identifiable {
    case home, schedule, gym, todo, school, prayer, tasbih, focus, notif, voice, account, settings
    var id: String { rawValue }

    var title: String {
        switch self {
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
        }
    }

    var icon: String {
        switch self {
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
        }
    }
}

final class Router: ObservableObject {
    @Published var page: Page? = .home
}

/// Kumpulan aksi yang disediakan AppDelegate untuk tampilan.
final class AppActions {
    var testItem: (AgendaItem) -> Void = { _ in }
    var testNotif: () -> Void = {}
    var showTouchBar: (TouchBarController.Mode) -> Void = { _ in }
    var agendaToday: () -> [AgendaItem] = { [] }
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
                        Image(systemName: i.replacingOccurrences(of: ".fill", with: ""))
                            .foregroundColor(.neonCyan).neonGlow(.neonCyan, radius: 6)
                    }
                    Text(t).font(.headline)
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.neonCard))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .stroke(Color.primary.opacity(0.08), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.05), radius: 6, y: 2)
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
                    Text(title).font(.system(size: 28, weight: .bold))
                    if !subtitle.isEmpty {
                        Text(subtitle).foregroundColor(.secondary)
                    }
                }
                .padding(.bottom, 4)
                content
            }
            .padding(24)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.neonBg)
    }
}

struct Badge: View {
    let text: String
    var color: Color = .jagaGold
    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.18)))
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
                Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundColor(color).neonGlow(color, radius: 8)
                Text(title).font(.subheadline).foregroundColor(.secondary)
            }
            Text(value).font(.system(size: 24, weight: .bold, design: .rounded)).foregroundColor(.primary)
                .neonGlow(color, radius: 6).lineLimit(1)
            if !sub.isEmpty { Text(sub).font(.caption).foregroundColor(.secondary).lineLimit(1) }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.neonCard))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.05), radius: 6, y: 2)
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
                    Image(systemName: "lock").font(.title2).foregroundColor(.jagaGold).neonGlow(.jagaGold, radius: 10)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(feature) termasuk fitur Pro").font(.headline)
                        Text(sync.isLoggedIn
                             ? "Masa uji coba sudah berakhir. Upgrade ke Pro untuk membuka semua fitur."
                             : "Masuk dengan nomor WhatsApp untuk mencoba semua fitur Pro gratis 14 hari.")
                            .foregroundColor(.secondary)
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
