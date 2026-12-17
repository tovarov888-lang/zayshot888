import UIKit
import WebKit

final class GameViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    private var webView: WKWebView!
    private let bg = UIColor(red: 0x14/255, green: 0x19/255, blue: 0x23/255, alpha: 1)

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        UIDevice.current.userInterfaceIdiom == .pad ? .all : .allButUpsideDown
    }

    // JS-шим: в WKWebView нет navigator.standalone и navigator.clipboard (file://)
    private let shim = """
    try { Object.defineProperty(navigator, 'standalone', { get: () => true }); } catch (e) {}
    try {
      Object.defineProperty(navigator, 'clipboard', { configurable: true, value: {
        writeText: function (t) {
          try { window.webkit.messageHandlers.copy.postMessage(String(t)); } catch (e) {}
          return Promise.resolve();
        }
      }});
    } catch (e) {}
    """

    override func loadView() {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.userContentController.add(self, name: "copy")
        cfg.userContentController.addUserScript(
            WKUserScript(source: shim, injectionTime: .atDocumentStart, forMainFrameOnly: true))

        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.isOpaque = false
        wv.backgroundColor = bg
        wv.scrollView.backgroundColor = bg
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        wv.scrollView.bounces = false
        wv.scrollView.isScrollEnabled = false
        wv.allowsLinkPreview = false
        wv.navigationDelegate = self
        wv.uiDelegate = self
        webView = wv
        view = wv
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "web") else {
            return
        }
        webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }

    // Копирование кода матча в буфер обмена
    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "copy", let s = message.body as? String {
            UIPasteboard.general.string = s
        }
    }

    // Внешние ссылки открываем в Safari
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = action.request.url, !url.isFileURL, action.navigationType == .linkActivated {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
        } else {
            decisionHandler(.allow)
        }
    }

    // Если iOS убила веб-процесс (нехватка памяти) — перезагружаем
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}
