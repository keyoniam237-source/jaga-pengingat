import AppKit
import SwiftUI
import WebKit

/// Banner di layar (atas tengah) — untuk Mac tanpa Touch Bar, atau sebagai tambahan.
final class ScreenBanner {
    private var panel: NSPanel?
    private lazy var kristal = KristalBanner()
    var keadaanKristal: String { kristal.keadaan }

    func show(_ b: Banner, onClose: @escaping () -> Void, onOpen: (() -> Void)?, onSudah: (() -> Void)? = nil) {
        hide()
        if JagaTheme.jarvis {
            kristal.tampil(b, onClose: onClose, onOpen: onOpen, onSudah: onSudah) { [weak self] in self?.biasa(b, onClose: onClose, onOpen: onOpen) }
        } else { biasa(b, onClose: onClose, onOpen: onOpen) }
    }
    private func biasa(_ b: Banner, onClose: @escaping () -> Void, onOpen: (() -> Void)?) {
        let size = NSSize(width: 640, height: b.tall ? 96 : 66)
        let host = NSHostingView(rootView: ScreenBannerView(banner: b, onClose: onClose, onOpen: onOpen))
        host.frame = NSRect(origin: .zero, size: size)

        let p = NSPanel(contentRect: host.frame, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        p.isFloatingPanel = true
        p.level = .statusBar
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.contentView = host
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            p.setFrameOrigin(NSPoint(x: f.midX - size.width / 2, y: f.maxY - size.height - 10))
        }
        p.alphaValue = 0
        p.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.25
            p.animator().alphaValue = 1
        }
        panel = p
    }

    func hide() {
        if JagaTheme.jarvis { kristal.tutup() }
        panel?.orderOut(nil)
        panel = nil
    }
}

private extension Banner { var tall: Bool { mascot != nil || tujuan != nil } }

struct ScreenBannerView: View {
    let banner: Banner
    let onClose: () -> Void
    let onOpen: (() -> Void)?

    var body: some View {
        let pal = BannerView.palette(for: banner.kind)
        HStack(spacing: 12) {
            if let m = banner.mascotImage {
                Image(nsImage: m).resizable().frame(width: 76, height: 76)
            } else if let icon = banner.icon {
                Image(nsImage: icon).resizable().frame(width: 36, height: 36)
            } else {
                Image(systemName: banner.symbolName).font(.system(size: 26, weight: .semibold))
                    .foregroundColor(Color(pal.title)).neonGlow(Color(pal.title), radius: 10)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(banner.title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Color(pal.title))
                    .lineLimit(1)
                Text(banner.detail)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.92))
                    .lineLimit(banner.tall ? 2 : 1)
            }
            Spacer(minLength: 8)
            if let open = onOpen {
                Button("Buka", action: open)
            }
            Button(banner.kind == .notification ? "Tutup" : "Oke", action: onClose)
        }
        .padding(.horizontal, 16)
        .frame(width: 640, height: banner.tall ? 96 : 66)
        .background(LinearGradient(colors: pal.bg.map { Color($0) }, startPoint: .leading, endPoint: .trailing))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// Notifikasi berbentuk kristal: digambar di Resources/jarvis/kristal.html, jendelanya transparan dan tidak merebut fokus.
final class KristalBanner: NSObject, WKScriptMessageHandler {
    private final class Web: WKWebView {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }   // tombolnya langsung bisa diklik dari aplikasi lain
    }
    private final class Penerima: NSObject, WKScriptMessageHandler {
        weak var tujuan: KristalBanner?
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { if m.frameInfo.isMainFrame { tujuan?.userContentController(c, didReceive: m) } }
    }
    static let ukuran = NSSize(width: 760, height: 190)
    private var panel: NSPanel?, web: WKWebView?
    private var siap = false, terbuka = false, merayakan = false, air = false, giliran = 0
    private var isi: [String: Any]?
    private var tutupnya: (() -> Void)?, bukanya: (() -> Void)?, sudahnya: (() -> Void)?

    private func siapkan() {
        guard web == nil else { return }
        let k = WKWebViewConfiguration(), p = Penerima(); p.tujuan = self; k.userContentController.add(p, name: "jarvis")
        let w = Web(frame: NSRect(origin: .zero, size: Self.ukuran), configuration: k); w.setValue(false, forKey: "drawsBackground")
        let n = NSPanel(contentRect: w.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        n.isFloatingPanel = true; n.level = .statusBar; n.backgroundColor = .clear; n.isOpaque = false; n.hasShadow = false
        n.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]; n.contentView = w; n.isReleasedWhenClosed = false
        let dir = WidgetAssets.directory.map { URL(fileURLWithPath: $0) } ?? Bundle.main.resourceURL ?? URL(fileURLWithPath: "/")
        let u = URL(fileURLWithPath: dir.appendingPathComponent("jarvis/kristal.html").path)
        w.loadFileURL(u, allowingReadAccessTo: u.deletingLastPathComponent()); web = w; panel = n
    }

    static func ikon(_ b: Banner) -> String {
        let t = b.title.lowercased()
        func ada(_ p: String) -> Bool { t.range(of: #"\b("# + p + ")", options: .regularExpression) != nil }
        if b.kind == .notification { return "pesan" }
        if ada("quran|qur'an|baca|ngaji|mengaji|surah|juz|sunnah|dzikir|zikir|doa") { return "quran" }
        if ada("minum|air") { return "air" }
        if b.kind == .prayer || ada("sholat|salat|subuh|dzuhur|ashar|maghrib|isya|tahajud|dhuha|puasa|sahur|imsak|buka puasa") { return "sholat" }
        if ada("gym|latihan|olahraga|push|pull|legs|lari|siap-siap gym") { return "gym" }
        if ada("sarapan|makan|camilan|whey|ngopi|masak") { return "makan" }
        if ada("timer|fokus|istirahat|waktu") { return "waktu" }
        if b.kind == .school || ada("pr|ujian|tugas|kirim|laporan") { return "tugas" }
        return b.kind == .info ? "info" : "jadwal"
    }

    func tampil(_ b: Banner, onClose: @escaping () -> Void, onOpen: (() -> Void)?, onSudah: (() -> Void)?, gagal: @escaping () -> Void) {
        siapkan(); guard let p = panel else { return gagal() }
        giliran += 1; let g = giliran; terbuka = true; merayakan = false; air = Self.ikon(b) == "air"
        tutupnya = onClose; bukanya = onOpen; sudahnya = onSudah
        var t: [[Any]] = []
        if onOpen != nil { t.append(["Buka", "buka", 0]) }
        if onSudah != nil { t.append(["Sudah", "sudah", 1]) }
        t.append([b.kind == .notification ? "Tutup" : "Oke", "oke", 0])
        var d: [String: Any] = ["judul": b.title, "isi": b.detail, "ikon": Self.ikon(b), "tombol": t]
        if let i = b.icon ?? b.mascotImage, let c = i.cgImage(forProposedRect: nil, context: nil, hints: nil), let png = NSBitmapImageRep(cgImage: c).representation(using: .png, properties: [:]), png.count < 600_000 {
            d["foto"] = "data:image/png;base64," + png.base64EncodedString()
        }
        isi = d
        if let s = NSScreen.main { let f = s.visibleFrame; p.setFrameOrigin(NSPoint(x: f.midX - Self.ukuran.width / 2, y: f.maxY - Self.ukuran.height + 14)) }
        p.orderFrontRegardless(); kirim()
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self = self, !self.siap, self.terbuka, g == self.giliran else { return }
            self.panel?.orderOut(nil); gagal()   // halamannya tidak termuat: pakai banner biasa
        }
    }
    private func kirim() {
        guard siap, let d = isi, let j = try? JSONSerialization.data(withJSONObject: d), let s = String(data: j, encoding: .utf8) else { return }
        isi = nil; web?.evaluateJavaScript("kristal.tampil(\(s))", completionHandler: nil)
    }
    func tutup() {
        guard terbuka else { return }
        terbuka = false; isi = nil; let g = giliran, lama = merayakan ? (air ? 3.2 : 2.3) : 0
        DispatchQueue.main.asyncAfter(deadline: .now() + lama) { [weak self] in
            guard let self = self, g == self.giliran else { return }
            self.web?.evaluateJavaScript("kristal.tutup()", completionHandler: nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) { if g == self.giliran { self.panel?.orderOut(nil) } }
        }
    }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        switch m.body as? String {
        case "siap": siap = true; kirim()
        case "buka": bukanya?()
        case "oke": tutupnya?()
        case "sudah": merayakan = true; if !air { Bunyi.selesai.main() }; sudahnya?(); tutupnya?()   // alarmnya berhenti, kristalnya merayakan sebentar
        default: break
        }
    }
    /// Untuk tes: apakah kristalnya benar-benar tampil
    var keadaan: String { "siap \(siap), tampil \(panel?.isVisible ?? false)" }
}
