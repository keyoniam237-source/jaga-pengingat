import AppKit
import SwiftUI

/// Banner di layar (atas tengah) — untuk Mac tanpa Touch Bar, atau sebagai tambahan.
final class ScreenBanner {
    private var panel: NSPanel?

    func show(_ b: Banner, onClose: @escaping () -> Void, onOpen: (() -> Void)?) {
        hide()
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
