@preconcurrency import HotwireNative
import UIKit
import WebKit

/// Every Depot page. One that replaces the page on screen keeps showing that page until it has rendered (spec AB-15,
/// ADR 0004): Hotwire Native 1.3.1 builds a new controller for every replace visit; on it, the visit starts by covering
/// the web view with a screenshot it never took, so the screen went blank until the next page rendered. On iPad the tab
/// bar takes the bar's centre, so the title goes to the leading edge (spec AB-6).
final class DepotWebViewController: HotwireWebViewController {
    private var previousPage: UIView?
    /// The page's `<title>`: Hotwire reads it once at the render, when WebKit may not have it yet (a page opened in
    /// the Menü-Sheet from another tab kept the old page's title).
    private var titleObservation: NSKeyValueObservation?

    /// Takes the page and the title of `previous`, the controller this one replaces, before the web view leaves it.
    init(url: URL, replacing previous: UIViewController? = nil) {
        previousPage = previous?.view.snapshotView(afterScreenUpdates: false)
        super.init(url: url)
        navigationItem.title = previous?.navigationItem.title
        if UIDevice.current.userInterfaceIdiom == .pad { navigationItem.style = .editor }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Its bar button and pull to refresh depend on the stack it is in (`AppRouter.fit`). Hotwire sets pull to refresh
    /// from the path configuration before it puts the page into its stack, so this comes after.
    override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        guard let parent else { return }
        AppRouter.shared.fit(self, into: parent)
    }

    /// Runs after Hotwire put up its empty screenshot, so the old page goes above it; the spinner still comes to front.
    override func visitableDidActivateWebView(_ webView: WKWebView) {
        super.visitableDidActivateWebView(webView)
        titleObservation = webView.observe(\.title) { [weak self] webView, _ in
            MainActor.assumeIsolated {
                guard let self, let title = webView.title, !title.isEmpty, self.previousPage == nil else { return }
                self.navigationItem.title = title
            }
        }
        guard let previousPage, previousPage.superview == nil else { return }
        previousPage.translatesAutoresizingMaskIntoConstraints = false
        visitableView.addSubview(previousPage)
        NSLayoutConstraint.activate([
            previousPage.topAnchor.constraint(equalTo: visitableView.topAnchor),
            previousPage.leadingAnchor.constraint(equalTo: visitableView.leadingAnchor),
            previousPage.widthAnchor.constraint(equalToConstant: previousPage.bounds.width),
            previousPage.heightAnchor.constraint(equalToConstant: previousPage.bounds.height),
        ])
    }

    override func visitableWillDeactivateWebView() {
        titleObservation = nil
        super.visitableWillDeactivateWebView()
    }

    override func visitableDidRender() {
        super.visitableDidRender()
        previousPage?.removeFromSuperview()
        previousPage = nil
        if let webView = visitableView.webView, let landed = webView.url {
            AppRouter.shared.pageRendered(landed: landed, from: webView)
        }
    }
}
