import SwiftUI
import AppKit
import CoreText

// Tampilan Jarvis untuk semua halaman: warna, huruf, panel, ikon, tombol, dan gerakannya sama dengan layar bola.

// MARK: Huruf

enum HurufJaga {
    /// Dipanggil sekali saat aplikasi mulai.
    static func daftar() {
        let dir = WidgetAssets.directory.map { URL(fileURLWithPath: $0) } ?? Bundle.main.resourceURL
        for n in ["ExtraLight", "Light", "Regular"] {
            if let u = dir?.appendingPathComponent("jarvis/JagakuSora-\(n).ttf") { CTFontManagerRegisterFontsForURL(u as CFURL, .process, nil) }
        }
    }
}

extension Font {
    /// Pengganti `.system(size:)`: huruf Sora yang tipis di tema Jarvis, huruf sistem di tema Natural.
    static func jaga(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        guard JagaTheme.jarvis else { return .system(size: size, weight: weight, design: design) }
        let tebal = [Font.Weight.semibold, .bold, .heavy, .black, .medium].contains(weight)
        return .custom(size >= 24 ? "JagakuSora-ExtraLight" : tebal && size < 17 ? "JagakuSora-Regular" : "JagakuSora-Light", fixedSize: size * (size >= 24 ? 1 : 0.96))
    }
    static func j(_ s: Font.TextStyle) -> Font {
        guard JagaTheme.jarvis else { return .system(s) }
        switch s {
        case .largeTitle: return jaga(size: 30)
        case .title: return jaga(size: 25)
        case .title2: return jaga(size: 19)
        case .title3: return jaga(size: 17)
        case .headline: return jaga(size: 15, weight: .regular)
        case .callout, .subheadline: return jaga(size: 13)
        case .caption, .caption2, .footnote: return jaga(size: 11.5)
        default: return jaga(size: 13.5)
        }
    }
}

// MARK: Warna dan bentuk

extension Color {
    static let cahaya = Color(red: 0.435, green: 0.827, blue: 0.961)      // #6FD3F5
    static let emasJ = Color(red: 0.949, green: 0.757, blue: 0.306)       // #F2C14E
    static let merahJ = Color(red: 1.0, green: 0.49, blue: 0.42)
    /// Tulisan pendukung
    static var redup: Color { JagaTheme.jarvis ? Color(red: 0.55, green: 0.66, blue: 0.735) : .secondary }
    /// Tulisan di atas bidang warna aksen
    static var tinta: Color { JagaTheme.jarvis ? Color(red: 0.02, green: 0.06, blue: 0.09) : .white }
    /// Latar halaman: tembus ke latar bergerak di tema Jarvis
    static var neonLatar: Color { JagaTheme.jarvis ? .clear : neonBg }
}

extension CGFloat {
    static func sudut(_ n: CGFloat) -> CGFloat { JagaTheme.jarvis ? 3 : n }
}

struct Kapsul: Shape {
    func path(in r: CGRect) -> Path { JagaTheme.jarvis ? Path(roundedRect: r, cornerRadius: 3) : Capsule().path(in: r) }
}

// MARK: Latar bergerak

/// Cahaya biru dari bawah dan cincin ukur besar yang berputar pelan. Digerakkan Core Animation, jadi ringan.
struct LatarJarvis: NSViewRepresentable {
    final class V: NSView {
        private let cahaya = CAGradientLayer(), cincin = CALayer(), dalam = CALayer()
        private var garis: [CAShapeLayer] = []
        override var isFlipped: Bool { true }
        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            layer?.backgroundColor = NSColor(red: 0.016, green: 0.029, blue: 0.045, alpha: 1).cgColor
            cahaya.type = .radial
            cahaya.colors = [NSColor(red: 0.05, green: 0.16, blue: 0.22, alpha: 0.95).cgColor, NSColor(red: 0.016, green: 0.029, blue: 0.045, alpha: 0).cgColor]
            cahaya.startPoint = CGPoint(x: 0.5, y: 0.5); cahaya.endPoint = CGPoint(x: 1, y: 1)
            layer?.addSublayer(cahaya); layer?.addSublayer(cincin); layer?.addSublayer(dalam)
            let biru = NSColor(red: 0.435, green: 0.827, blue: 0.961, alpha: 1)
            func busur(_ r: CGFloat, _ a: CGFloat, _ b: CGFloat, _ l: CGFloat, _ o: Float, _ w: NSColor, _ putus: [NSNumber]? = nil) -> CAShapeLayer {
                let s = CAShapeLayer(), p = CGMutablePath(); p.addArc(center: .zero, radius: r, startAngle: a, endAngle: b, clockwise: false)
                s.path = p; s.fillColor = nil; s.strokeColor = w.cgColor; s.lineWidth = l; s.opacity = o; s.lineDashPattern = putus; return s
            }
            for s in [busur(300, 0, 6.283, 12, 0.10, biru, [1.5, 11]), busur(322, 0.3, 2.3, 1.2, 0.30, biru), busur(322, 3.6, 4.6, 1.2, 0.30, biru)] { cincin.addSublayer(s) }
            for s in [busur(262, 0, 1.4, 1.2, 0.28, NSColor(red: 0.949, green: 0.757, blue: 0.306, alpha: 1)), busur(262, 2.4, 5.2, 1, 0.16, biru), busur(214, 0, 6.283, 5, 0.09, biru, [1.2, 7])] { dalam.addSublayer(s) }
        }
        required init?(coder: NSCoder) { nil }
        override func layout() {
            super.layout()
            CATransaction.begin(); CATransaction.setDisableActions(true)
            let b = bounds, r = max(b.width * 0.75, 700)
            cahaya.frame = CGRect(x: b.midX - r, y: b.maxY - r * 0.42, width: r * 2, height: r * 0.95)
            for l in [cincin, dalam] { l.position = CGPoint(x: b.maxX - 90, y: 120) }
            CATransaction.commit()
        }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            for (l, d, k) in [(cincin, 90.0, 1.0), (dalam, 60.0, -1.0)] {
                l.removeAllAnimations()
                guard window != nil, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { continue }
                let a = CABasicAnimation(keyPath: "transform.rotation.z"); a.fromValue = 0; a.toValue = 2 * Double.pi * k; a.duration = d; a.repeatCount = .infinity
                a.isRemovedOnCompletion = false; l.add(a, forKey: "putar")
            }
        }
        override func hitTest(_ p: NSPoint) -> NSView? { nil }
    }
    func makeNSView(context: Context) -> V { V(frame: .zero) }
    func updateNSView(_ v: V, context: Context) {}
}

/// Titik cahaya yang berjalan di garis atas panel.
private struct TitikJalan: NSViewRepresentable {
    final class V: NSView {
        private let titik = CALayer()
        override init(frame: NSRect) {
            super.init(frame: frame); wantsLayer = true
            titik.backgroundColor = NSColor(red: 0.62, green: 0.9, blue: 1, alpha: 1).cgColor; titik.frame = CGRect(x: 0, y: 0, width: 12, height: 2.5); titik.opacity = 0
            layer?.addSublayer(titik)
        }
        required init?(coder: NSCoder) { nil }
        private var lebar: CGFloat = 0
        override func layout() {
            super.layout()
            guard window != nil, bounds.width > 40, abs(lebar - bounds.width) > 1, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
            lebar = bounds.width; titik.removeAllAnimations()
            let g = CABasicAnimation(keyPath: "position.x"); g.fromValue = 6; g.toValue = lebar - 6
            let o = CAKeyframeAnimation(keyPath: "opacity"); o.values = [0, 1, 1, 0]; o.keyTimes = [0, 0.2, 0.75, 1]
            let s = CAAnimationGroup(); s.animations = [g, o]; s.duration = 4.2; s.repeatCount = .infinity; s.timeOffset = Double.random(in: 0...4); s.isRemovedOnCompletion = false
            titik.add(s, forKey: "jalan")
        }
        override func hitTest(_ p: NSPoint) -> NSView? { nil }
    }
    func makeNSView(context: Context) -> V { V(frame: .zero) }
    func updateNSView(_ v: V, context: Context) {}
}

// MARK: Panel

/// Latar semua panel. Jarvis: bidang gelap tembus, garis cahaya di atas dan kiri. Natural: kartu membulat.
struct PanelBG: View {
    var r: CGFloat = 20
    var aksen: Color = .cahaya
    var nyala = false
    var titik = true
    init(_ r: CGFloat = 20, aksen: Color = .cahaya, nyala: Bool = false, titik: Bool = true) { self.r = r; self.aksen = aksen; self.nyala = nyala; self.titik = titik }
    @State private var gambar = false
    var body: some View {
        if JagaTheme.jarvis {
            ZStack(alignment: .topLeading) {
                Rectangle().fill(Color(red: 0.02, green: 0.045, blue: 0.068).opacity(0.72))
                Rectangle().fill(LinearGradient(colors: [aksen.opacity(nyala ? 0.17 : 0.075), aksen.opacity(0.012)], startPoint: .topLeading, endPoint: .bottomTrailing))
                Rectangle().fill(aksen.opacity(nyala ? 0.9 : 0.42)).frame(height: 1).scaleEffect(x: gambar ? 1 : 0.02, anchor: .leading)
                Rectangle().fill(LinearGradient(colors: [aksen.opacity(0.42), aksen.opacity(0.03)], startPoint: .top, endPoint: .bottom)).frame(width: 1).scaleEffect(y: gambar ? 1 : 0.02, anchor: .top)
                Rectangle().fill(aksen).frame(width: 26, height: 3).offset(y: -1)
                if titik { TitikJalan().frame(height: 3).offset(y: -1).allowsHitTesting(false) }
            }
            .onAppear { withAnimation(.easeOut(duration: 0.7).delay(0.08)) { gambar = true } }
        } else {
            RoundedRectangle(cornerRadius: r, style: .continuous).fill(Color.neonCard)
                .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).stroke(Color.primary.opacity(0.07), lineWidth: 1))
                .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
        }
    }
}

// MARK: Muncul satu per satu

/// Panel dan baris muncul bergiliran dengan bunyi "tek", seperti jawaban di layar bola.
struct Muncul: ViewModifier {
    private static var akhir = Date.distantPast, nomor = 0
    var geser: CGFloat = 14
    @State private var tampil = !JagaTheme.jarvis
    @Environment(\.accessibilityReduceMotion) private var tenang
    func body(content: Content) -> some View {
        content.opacity(tampil ? 1 : 0).offset(y: tampil || tenang ? 0 : geser).onAppear {
            guard !tampil else { return }
            let kini = Date(); if kini.timeIntervalSince(Self.akhir) > 0.4 { Self.nomor = 0 }
            Self.akhir = kini; let n = min(Self.nomor, 14); Self.nomor += 1
            let tunda = 0.04 + Double(n) * 0.05
            withAnimation(.easeOut(duration: 0.38).delay(tunda)) { tampil = true }
            if n < 8 { DispatchQueue.main.asyncAfter(deadline: .now() + tunda) { (n == 0 ? Bunyi.kolom : .tek).main() } }
        }
    }
}
extension View {
    func muncul(_ geser: CGFloat = 14) -> some View { modifier(Muncul(geser: geser)) }
    /// Hanya beberapa baris pertama yang beranimasi, supaya daftar panjang tetap ringan
    @ViewBuilder func muncul(jika: Bool) -> some View { if jika { modifier(Muncul(geser: 8)) } else { self } }
}

/// Judul yang "terbaca" huruf demi huruf.
struct TeksSandi: View {
    let teks: String
    @State private var mulai = Date()
    @State private var jadi = !JagaTheme.jarvis
    private static let simbol = Array("0123456789ABCDEF<>/|=+:.-")
    init(_ t: String) { teks = t }
    var body: some View {
        Group {
            if jadi { Text(teks) } else {
                TimelineView(.periodic(from: mulai, by: 1 / 24)) { c in Text(acak(c.date.timeIntervalSince(mulai) / 0.62)) }
            }
        }
        .accessibilityLabel(teks)
        .onAppear { guard !jadi else { return }; mulai = Date(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.72) { jadi = true } }
    }
    private func acak(_ p: Double) -> String {
        let h = Array(teks), m = Int(max(0, min(1, p)) * Double(h.count + 4))
        return String((0..<h.count).map { i in i < m - 4 || h[i] == " " ? h[i] : i < m ? Self.simbol.randomElement()! : " " })
    }
}

// MARK: Ikon hologram

struct IkonHologram: View {
    let symbol: String
    var size: CGFloat = 44
    var warna: Color = .cahaya
    var nyala = false
    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [warna.opacity(nyala ? 0.30 : 0.15), .clear], center: .center, startRadius: 0, endRadius: size * 0.5))
            Circle().stroke(warna.opacity(0.18), lineWidth: 1)
            if size >= 34 {
                Circle().inset(by: size * 0.07).stroke(warna.opacity(0.45), style: StrokeStyle(lineWidth: size * 0.05, dash: [1, size * 0.075]))
                Circle().trim(from: 0, to: 0.28).stroke(warna, lineWidth: 1.4).rotationEffect(.degrees(nyala ? 110 : -100))
                Circle().trim(from: 0, to: 0.12).stroke(Color.emasJ, lineWidth: 1.4).rotationEffect(.degrees(nyala ? 260 : 70))
            } else {
                Circle().trim(from: 0, to: 0.3).stroke(warna.opacity(0.9), lineWidth: 1.2).rotationEffect(.degrees(-100))
            }
            Image(systemName: symbol).font(.system(size: size * (size >= 34 ? 0.38 : 0.46), weight: .light)).foregroundColor(Color(red: 0.80, green: 0.95, blue: 1))
                .shadow(color: warna.opacity(0.8), radius: size * 0.09)
        }
        .frame(width: size, height: size)
    }
}

// MARK: Tombol, isian, centang

struct TombolJarvis: ButtonStyle {
    private struct Isi: View {
        let c: ButtonStyle.Configuration
        @Environment(\.isEnabled) private var aktif
        @State private var hover = false
        var body: some View {
            let w: Color = c.role == .destructive ? .merahJ : hover && aktif ? .emasJ : .cahaya
            c.label.font(.jaga(size: 12.5, weight: .medium)).lineLimit(1).foregroundColor(w)
                .padding(.horizontal, 13).padding(.vertical, 6.5)
                .background(w.opacity(c.isPressed ? 0.24 : hover ? 0.13 : 0.06))
                .overlay(Rectangle().stroke(w.opacity(hover ? 0.85 : 0.38), lineWidth: 1))
                .overlay(alignment: .topLeading) { Rectangle().fill(w).frame(width: 9, height: 2) }
                .opacity(aktif ? 1 : 0.38).contentShape(Rectangle())
                .onHover { hover = $0 }
                .onChange(of: c.isPressed) { if $0 { Bunyi.klik.main() } }
        }
    }
    func makeBody(configuration: Configuration) -> some View { Isi(c: configuration) }
}

struct IsianJarvis: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration.textFieldStyle(.plain).padding(.horizontal, 10).padding(.vertical, 7)
            .background(Color.cahaya.opacity(0.05))
            .overlay(alignment: .bottom) { Rectangle().fill(Color.cahaya.opacity(0.5)).frame(height: 1) }
    }
}

struct CentangJarvis: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle(); Bunyi.klik.main() } label: {
            HStack(spacing: 8) {
                ZStack {
                    Rectangle().fill(Color.cahaya.opacity(configuration.isOn ? 0.22 : 0.04))
                    Rectangle().stroke(Color.cahaya.opacity(configuration.isOn ? 1 : 0.45), lineWidth: 1)
                    if configuration.isOn { Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundColor(.cahaya) }
                }.frame(width: 16, height: 16)
                configuration.label
            }.contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

extension View {
    /// Dipasang sekali di akar jendela (dan ikut ke semua lembar formulir).
    @ViewBuilder func gayaJaga() -> some View {
        if JagaTheme.jarvis {
            self.environment(\.font, Font.j(.body)).buttonStyle(TombolJarvis()).textFieldStyle(IsianJarvis()).toggleStyle(CentangJarvis()).tint(.cahaya).preferredColorScheme(.dark)
        } else { self }
    }
}

// MARK: Cincin angka besar (Tasbih, Timer fokus)

/// Cincin ukur dengan garis kemajuan yang menyala, seperti cincin di layar bola.
struct CincinJarvis: View {
    var maju: Double
    var warna: Color = .cahaya
    var body: some View {
        ZStack {
            Circle().stroke(Color.cahaya.opacity(0.35), style: StrokeStyle(lineWidth: 7, dash: [1, 7.4])).padding(4)
            Circle().stroke(Color.cahaya.opacity(0.14), lineWidth: 1).padding(18)
            Circle().trim(from: 0, to: CGFloat(min(max(maju, 0), 1)))
                .stroke(warna, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90)).padding(18)
                .shadow(color: warna.opacity(0.8), radius: 7)
                .animation(.easeOut(duration: 0.3), value: maju)
            Circle().fill(RadialGradient(colors: [Color.cahaya.opacity(0.13), .clear], center: .center, startRadius: 0, endRadius: 100)).padding(24)
        }
    }
}
