import SwiftUI
import AppKit
import WebKit
import Combine

/// Layar utama Jagaku diambil dari website, jadi perubahan tampilan di website
/// langsung muncul di Mac tanpa pasang ulang. Alarm, Touch Bar, dan suara tetap bawaan aplikasi.
final class WebCenter: NSObject, ObservableObject {
    static let shared = WebCenter()
    static let host = "jagapatner.my.id"
    private static let alamat = URL(string: "https://jagapatner.my.id/pengingat/?app=mac")!

    @Published private(set) var gagal = false
    /// true kalau website sedang menampilkan dasbor layar penuh (bilah atas aplikasi disembunyikan)
    @Published private(set) var dasbor = false
    var buka: ((Page) -> Void)?
    private var pantauSuara: AnyCancellable?
    private var fasaSuara = VoiceAssistant.Phase.idle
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
        c.userContentController.add(self, name: "jagaku")   // tombol di dasbor website → aplikasi
        web = w
        pantauSuara = VoiceAssistant.shared.objectWillChange
            .throttle(for: .milliseconds(150), scheduler: RunLoop.main, latest: true)
            .sink { [weak self] _ in DispatchQueue.main.async { self?.kirimSuara() } }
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
        if let gaya = Self.skripGaya() { skrip.addUserScript(WKUserScript(source: gaya, injectionTime: .atDocumentStart, forMainFrameOnly: true)) }
        w.underPageBackgroundColor = JagaTheme.jarvis ? NSColor(red: 0.016, green: 0.029, blue: 0.045, alpha: 1) : nil
        gagal = false
        dasbor = false
        dimuat = Date()
        w.load(URLRequest(url: Self.alamat, cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 20))
    }

    /// Tema Jarvis dipasang di sini saja; websitenya sendiri tidak diubah.
    static func skripGaya() -> String? {
        guard JagaTheme.jarvis else { return nil }
        let dir = (WidgetAssets.directory.map { URL(fileURLWithPath: $0) } ?? Bundle.main.resourceURL)?.appendingPathComponent("jarvis")
        guard let dir = dir, var css = try? String(contentsOf: dir.appendingPathComponent("web.css"), encoding: .utf8) else { return nil }
        for (n, b) in [("200", "200"), ("300", "300"), ("400", "400 800")] {
            if let d = try? Data(contentsOf: dir.appendingPathComponent("sora-latin-\(n)-normal.woff2")) {
                css += "@font-face{font-family:Sora;font-weight:\(b);src:url(data:font/woff2;base64,\(d.base64EncodedString())) format('woff2')}"
            }
        }
        guard let j = try? JSONSerialization.data(withJSONObject: [css]), let isi = String(data: j, encoding: .utf8) else { return nil }
        return """
            (function () {
              if (location.protocol !== 'https:' || location.hostname !== '\(host)') return;
              var css = \(isi)[0], pasang = function () {
                var r = document.documentElement; if (!r) return;
                if (r.dataset.theme !== 'dark') r.dataset.theme = 'dark';
                if (!document.getElementById('jagaku-jarvis')) {
                  var s = document.createElement('style'); s.id = 'jagaku-jarvis'; s.textContent = css; (document.head || r).appendChild(s);
                }
              };
              pasang(); document.addEventListener('DOMContentLoaded', pasang);
            })();
            """
    }

    /// Dipanggil saat halaman dibuka lagi: ambil versi terbaru kalau sudah agak lama.
    func segarkan() {
        if gagal || sync?.sesiWeb()?["key"] != kunciDipakai || Date().timeIntervalSince(dimuat) > 15 * 60 { muat() }
    }

    private var mauBelanja = false
    /// Buka halaman Jadwal > Belanja di website (daftar barang yang bisa dicentang satu per satu).
    func bukaBelanja() {
        if web != nil, !gagal, Date().timeIntervalSince(dimuat) < 120 { keBelanja(); return }
        mauBelanja = true
        if web != nil { muat() }
    }
    private func keBelanja() {
        mauBelanja = false
        js("""
            (function () { var n = 0, t = setInterval(function () {
              var a = document.querySelector('nav [data-tab="sched"]'); if (a) a.click();
              var b = document.querySelector('[data-stab="belanja"]'); if (b) b.click();
              if (b || ++n > 40) clearInterval(t);
            }, 250); })();
            """)
    }

    private func js(_ kode: String) { web?.evaluateJavaScript(kode, completionHandler: nil) }

    private func kirimSuara() {
        guard dasbor else { return }
        let v = VoiceAssistant.shared
        let fasa: String
        switch v.phase {
        case .idle: fasa = "idle"
        case .listening: fasa = "listening"
        case .working: fasa = "working"
        case .speaking: fasa = "speaking"
        }
        let isi: [String: String] = ["phase": fasa, "live": v.liveText,
                                     "asked": v.entries.last(where: { $0.fromUser })?.text ?? "",
                                     "reply": v.entries.last(where: { !$0.fromUser })?.text ?? "",
                                     "error": v.lastError ?? ""]
        // Selesai mengerjakan perintah: kirim ke server, lalu dasbor mengambil datanya.
        if v.phase != fasaSuara {
            if v.phase == .idle || v.phase == .speaking {
                sync?.syncNow()
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in self?.js("window.jagakuSinkron && jagakuSinkron()") }
            }
            fasaSuara = v.phase
        }
        // Keadaan diam tanpa percakapan tidak perlu dikirim
        if v.phase == .idle && isi["asked"] == "" && isi["reply"] == "" && isi["error"] == "" && isi["live"] == "" { return }
        if let d = try? JSONSerialization.data(withJSONObject: isi), let j = String(data: d, encoding: .utf8) {
            js("window.jagakuSuara && jagakuSuara(\(j))")
        }
    }

    private func tandaiGagal(_ e: Error) {
        if (e as NSError).code != NSURLErrorCancelled { gagal = true }
    }
}

extension WebCenter: WKScriptMessageHandler {
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        // Hanya halaman utama Jagaku yang boleh memerintah aplikasi.
        guard m.frameInfo.isMainFrame, m.frameInfo.securityOrigin.host == Self.host,
              m.frameInfo.securityOrigin.protocol == "https", let isi = m.body as? [String: Any] else { return }
        if isi["siap"] != nil {
            dasbor = (isi["siap"] as? Bool) == true
            js("window.jagakuTema && jagakuTema('\(JagaTheme.jarvis ? "jarvis" : "biasa")')")
        }
        if let id = isi["buka"] as? String, let halaman = Page(rawValue: id), halaman != .web { buka?(halaman) }
        if let s = isi["suara"] as? String {
            if s == "selesai" { VoiceAssistant.shared.finishListening() } else { VoiceAssistant.shared.toggle() }
        }
        if isi["ubah"] != nil { sync?.syncNow() }
    }
}

extension WebCenter: WKNavigationDelegate, WKUIDelegate {
    func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { tandaiGagal(e) }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) { if mauBelanja { keBelanja() } }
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
    let openPage: (Page) -> Void
    @ObservedObject private var pusat = WebCenter.shared

    var body: some View {
        ZStack {
            WebJagakuView()
            if pusat.gagal {
                VStack(spacing: 14) {
                    Image(systemName: "wifi.slash").font(.jaga(size: 34)).foregroundColor(.redup)
                    Text("Halaman ini butuh internet").font(Font.j(.title3).bold())
                    Text("Alarm dan menu bawaan Mac tetap jalan.").foregroundColor(.redup)
                    HStack {
                        Button("Buka menu Mac", action: openMenu)
                        Button("Coba lagi") { pusat.muat() }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.neonBg)
            }
        }
        .onAppear { pusat.sync = sync; pusat.buka = openPage }
        .onDisappear { sync.syncNow() }   // perubahan dari web cepat sampai ke alarm Mac
    }
}
