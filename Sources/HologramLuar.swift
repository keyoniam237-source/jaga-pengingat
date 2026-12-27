import SwiftUI
import AppKit
import WebKit

/// Jawaban Jaga di luar aplikasi: hologram tembus pandang yang melayang di atas layar apa pun, tanpa membuka jendela Jagaku.
final class HologramLuar {
    static let shared = HologramLuar()
    static let kunci = "jagaku.hologramLuar"
    static var nyala: Bool { UserDefaults.standard.object(forKey: kunci) as? Bool ?? true }
    /// Aplikasi lain sedang dipakai, atau sedang membaca buku, jadi jawabannya muncul di atasnya
    static var perlu: Bool { nyala && LayarJarvis.aktif && JagaTheme.jarvis && shared.actions != nil && (!NSApp.isActive || RuangBacaPage.membaca) }

    var actions: AppActions?
    private var panel: NSPanel?, web: WKWebView?, otak: JarvisHome.Otak?
    private(set) var terbuka = false

    private final class Web: WKWebView {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    /// Halamannya dimuat begitu Jaga dipanggil, supaya sudah siap saat jawabannya datang.
    func siapkan() {
        guard web == nil, let a = actions else { return }
        let o = JarvisHome.Otak(JarvisHome(store: .shared, actions: a, buka: { AppCommand.bukaHalaman?($0.rawValue) }, menu: { AppCommand.bukaHalaman?("menu") }), luar: true)
        let c = WKWebViewConfiguration(); c.userContentController.add(JarvisHome.PenerimaLemah(o), name: "jarvis")
        let w = Web(frame: NSRect(x: 0, y: 0, width: 1240, height: 780), configuration: c); w.setValue(false, forKey: "drawsBackground")
        let p = NSPanel(contentRect: w.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false; p.level = .floating; p.isReleasedWhenClosed = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]; p.contentView = w
        o.pasang(w)
        let dir = WidgetAssets.directory.map { URL(fileURLWithPath: $0) } ?? Bundle.main.resourceURL ?? URL(fileURLWithPath: "/")
        let f = URL(fileURLWithPath: dir.appendingPathComponent("jarvis/index.html").path), u = URL(string: f.absoluteString + "#luar") ?? f
        w.loadFileURL(u, allowingReadAccessTo: f.deletingLastPathComponent())
        web = w; panel = p; otak = o
    }

    func tampil() {
        siapkan(); guard let p = panel, let w = web else { return }
        if !terbuka {
            let di = NSEvent.mouseLocation, s = NSScreen.screens.first { $0.frame.contains(di) } ?? NSScreen.main   // layar yang sedang dipakai
            if let v = s?.visibleFrame {
                let l = min(1560, v.width * 0.74, v.height * 0.86 * 1.6), t = l / 1.6
                p.setFrame(NSRect(x: v.midX - l / 2, y: v.midY - t / 2, width: l, height: t), display: true)
            }
        }
        terbuka = true
        p.orderFrontRegardless()
        w.evaluateJavaScript("window.jarvis&&jarvis.muncul()", completionHandler: nil)
        VoiceAssistant.shared.daftarBola(w, true)   // bola di hologram menggantikan bola melayang
    }
    func tutup() {
        guard terbuka, let w = web else { return }
        terbuka = false; panel?.orderOut(nil)
        VoiceAssistant.shared.daftarBola(w, false)
    }
    func periksa(_ f: @escaping (String) -> Void) { web?.evaluateJavaScript("JSON.stringify([PL,!!kartu,tahan-now(),antre.length,urut.length,D.fasa,now()-akhir,document.hidden])") { r, e in f("\(r ?? e ?? "-")") } }
    /// Untuk tes otomatis
    var keadaan: String { "termuat \(web != nil), tampil \(panel?.isVisible ?? false), ukuran \(Int(panel?.frame.width ?? 0))x\(Int(panel?.frame.height ?? 0)), aplikasi aktif \(NSApp.isActive)" }
    var nomorJendela: CGWindowID? { panel.map { CGWindowID($0.windowNumber) } }
}
