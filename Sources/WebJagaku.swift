import SwiftUI
import AppKit
import WebKit

/// Layar utama Jagaku diambil dari website, jadi perubahan tampilan di website
/// langsung muncul di Mac tanpa pasang ulang. Alarm, Touch Bar, dan suara tetap bawaan aplikasi.
final class WebCenter: NSObject, ObservableObject {
    static let shared = WebCenter()
    static let host = "jagapatner.my.id"
    private static let alamat = URL(string: "https://jagapatner.my.id/pengingat/?app=mac")!

    @Published private(set) var gagal = false
    weak var sync: SyncService?
    private var web: WKWebView?
    private var dimuat = Date.distantPast
    private var kunciDipakai: String?

    func view() -> WKWebView {
        if let w = web { return w }
        let c = WKWebViewConfiguration()
        let w = WKWebView(frame: NSRect(x: 0, y: 0, width: 960, height: 640), configuration: c)
        w.navigationDelegate = self
        w.uiDelegate = self
        web = w
        muat()
        return w
    }

    /// Muat ulang dari server. Kalau Mac sudah masuk akun, halaman web ikut masuk akun yang sama.
    func muat() {
        guard let w = web else { return }
        let skrip = w.configuration.userContentController
        skrip.removeAllUserScripts()
        let sesi = sync?.sesiWeb()
        kunciDipakai = sesi?["key"]
        var json = "null"
        if let s = sesi, let d = try? JSONSerialization.data(withJSONObject: s), let j = String(data: d, encoding: .utf8) { json = j }
        // Akun web mengikuti akun Mac: diganti hanya kalau Mac masuk/keluar akun.
        skrip.addUserScript(WKUserScript(source: """
            (function () {
              if (location.protocol !== 'https:' || location.hostname !== '\(Self.host)') return;
              try {
                var LS = 'jagaPengingat.v1', TANDA = 'jagaku-mac-sesi', m = \(json);
                var lama = localStorage.getItem(TANDA);
                if (m && lama !== m.key) {
                  localStorage.setItem(LS, JSON.stringify({ key: m.key, account: { name: m.name }, cursor: 0, items: {}, pending: {} }));
                  localStorage.setItem(TANDA, m.key);
                } else if (!m && lama) {
                  var s = JSON.parse(localStorage.getItem(LS) || '{}');
                  if (s.key === lama) localStorage.removeItem(LS);
                  localStorage.removeItem(TANDA);
                }
              } catch (e) {}
            })();
            """, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        gagal = false
        dimuat = Date()
        w.load(URLRequest(url: Self.alamat, cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 20))
    }

    /// Dipanggil saat halaman dibuka lagi: ambil versi terbaru kalau sudah agak lama.
    func segarkan() {
        if gagal || sync?.sesiWeb()?["key"] != kunciDipakai || Date().timeIntervalSince(dimuat) > 15 * 60 { muat() }
    }

    private func tandaiGagal(_ e: Error) {
        if (e as NSError).code != NSURLErrorCancelled { gagal = true }
    }
}

extension WebCenter: WKNavigationDelegate, WKUIDelegate {
    func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { tandaiGagal(e) }
    func webView(_ w: WKWebView, didFail n: WKNavigation!, withError e: Error) { tandaiGagal(e) }
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { muat() }

    // Hanya halaman Jagaku yang dibuka di dalam aplikasi; tautan lain dibuka di browser.
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = a.request.url else { return decisionHandler(.cancel) }
        if a.targetFrame?.isMainFrame == false || url.host == Self.host || url.scheme == "blob" || url.scheme == "about" {
            return decisionHandler(.allow)
        }
        if ["https", "http", "mailto", "tel"].contains(url.scheme ?? "") { NSWorkspace.shared.open(url) }
        decisionHandler(.cancel)
    }

    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction,
                 windowFeatures f: WKWindowFeatures) -> WKWebView? {
        if let url = a.request.url, ["https", "http"].contains(url.scheme ?? "") { NSWorkspace.shared.open(url) }
        return nil
    }

    // Tanpa ini, konfirmasi "hapus?" di halaman web diam-diam dianggap batal.
    func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        let a = NSAlert(); a.messageText = m; a.addButton(withTitle: "Oke"); a.runModal()
        completionHandler()
    }
    func webView(_ w: WKWebView, runJavaScriptConfirmPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo,
                 completionHandler: @escaping (Bool) -> Void) {
        let a = NSAlert(); a.messageText = m; a.addButton(withTitle: "Ya"); a.addButton(withTitle: "Batal")
        completionHandler(a.runModal() == .alertFirstButtonReturn)
    }
    func webView(_ w: WKWebView, runJavaScriptTextInputPanelWithPrompt m: String, defaultText: String?,
                 initiatedByFrame f: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        let a = NSAlert(); a.messageText = m; a.addButton(withTitle: "Oke"); a.addButton(withTitle: "Batal")
        let t = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24)); t.stringValue = defaultText ?? ""
        a.accessoryView = t
        completionHandler(a.runModal() == .alertFirstButtonReturn ? t.stringValue : nil)
    }
    func webView(_ w: WKWebView, runOpenPanelWith p: WKOpenPanelParameters, initiatedByFrame f: WKFrameInfo,
                 completionHandler: @escaping ([URL]?) -> Void) {
        let o = NSOpenPanel()
        o.allowsMultipleSelection = p.allowsMultipleSelection
        completionHandler(o.runModal() == .OK ? o.urls : nil)
    }
}

private struct WebJagakuView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        let w = WebCenter.shared.view()
        w.removeFromSuperview()
        w.frame = v.bounds
        w.autoresizingMask = [.width, .height]
        v.addSubview(w)
        WebCenter.shared.segarkan()
        return v
    }
    func updateNSView(_ v: NSView, context: Context) {}
}

struct WebPage: View {
    let sync: SyncService
    let openMenu: () -> Void
    @ObservedObject private var pusat = WebCenter.shared

    var body: some View {
        ZStack {
            WebJagakuView()
            if pusat.gagal {
                VStack(spacing: 14) {
                    Image(systemName: "wifi.slash").font(.system(size: 34)).foregroundColor(.secondary)
                    Text("Halaman ini butuh internet").font(.title3.bold())
                    Text("Alarm dan menu bawaan Mac tetap jalan.").foregroundColor(.secondary)
                    HStack {
                        Button("Buka menu Mac", action: openMenu)
                        Button("Coba lagi") { pusat.muat() }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.neonBg)
            }
        }
        .onAppear { pusat.sync = sync }
        .onDisappear { sync.syncNow() }   // perubahan dari web cepat sampai ke alarm Mac
    }
}
