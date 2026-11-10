import UIKit
import WebKit

/// The Cloudflare Access login (email one-time PIN) in a plain web view on the default data store, so the cookie it
/// sets is the one the Hotwire web views and native requests use (spec AB-1, ADR 0002). Done when Access hands back
/// to a Depot page: it loads, or asks for the Depot's Basic Auth, which the Navigator's cold boot then answers.
final class AccessLoginViewController: UIViewController, WKNavigationDelegate {
    private let url: URL
    private let done: (URL) -> Void
    private var finished = false
    private lazy var webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())

    init(url: URL, done: @escaping (URL) -> Void) {
        self.url = url
        self.done = done
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        webView.navigationDelegate = self
        #if DEBUG
        webView.isInspectable = true
        #endif
        view = webView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        webView.load(URLRequest(url: url))
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let target = action.request.url, action.targetFrame?.isMainFrame ?? false else { return .allow }
        if AppConfig.destination(of: target) == .external {
            await UIApplication.shared.open(target)
            return .cancel
        }
        return .allow
    }

    func webView(_ webView: WKWebView, respondTo challenge: URLAuthenticationChallenge) async
        -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        // The Depot's Basic Auth after Access: the CF cookie is set; let the Navigator take over and ask.
        if challenge.protectionSpace.host == AppConfig.base.host(),
           challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodHTTPBasic {
            finish(at: webView.url ?? AppConfig.base)
            return (.cancelAuthenticationChallenge, nil)
        }
        return (.performDefaultHandling, nil)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let landed = webView.url, AppConfig.destination(of: landed) == .app else { return }
        finish(at: landed)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard !finished else { return }
        ConnectionErrorView.present(on: self) { [weak self] in
            guard let self else { return }
            webView.load(URLRequest(url: url))
        }
    }

    private func finish(at landed: URL) {
        guard !finished else { return }
        finished = true
        log.info("Access login done at \(landed.path(), privacy: .public)")
        Task { await NativeClient.keepAccessCookie() }
        done(AppConfig.destination(of: landed) == .app ? landed : AppConfig.base)
    }
}
