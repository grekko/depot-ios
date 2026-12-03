@preconcurrency import HotwireNative
import UIKit
import WebKit

/// Every Depot page: tells the router once it has rendered (spec AB-9). One that replaces the page on screen keeps
/// showing that page until then (spec AB-15, ADR 0004).
/// Hotwire Native 1.3.1 builds a new controller for every replace visit; on it, the visit starts by covering the web
/// view with a screenshot it never took, so the screen went blank until the next page rendered.
final class DepotWebViewController: HotwireWebViewController {
    private var previousPage: UIView?

    /// Takes the page and the title of `previous`, the controller this one replaces, before the web view leaves it.
    init(url: URL, replacing previous: UIViewController?) {
        previousPage = previous?.view.snapshotView(afterScreenUpdates: false)
        super.init(url: url)
        navigationItem.title = previous?.navigationItem.title
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Runs after Hotwire put up its empty screenshot, so the old page goes above it; the spinner still comes to front.
    override func visitableDidActivateWebView(_ webView: WKWebView) {
        super.visitableDidActivateWebView(webView)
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

    override func visitableDidRender() {
        super.visitableDidRender()
        previousPage?.removeFromSuperview()
        previousPage = nil
        if let landed = visitableView.webView?.url {
            AppRouter.shared.pageRendered(requested: initialVisitableURL, landed: landed)
        }
    }
}
