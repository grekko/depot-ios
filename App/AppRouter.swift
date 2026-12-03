import DepotKit
@preconcurrency import HotwireNative
import SafariServices
import UIKit
import WebKit

/// Owns the window's root: the tab bar with one Hotwire Navigator per tab (ADR 0006), or the Access login before it.
/// Sends a page to its tab, answers the Depot's Basic Auth challenge with the native sheet (ADR 0002), opens PDFs and
/// the CSV export natively, holds an App-Mitteilung's target until a page has loaded signed in (spec AM-3), and keeps
/// each tab's ☰ menu as its page reports it.
@MainActor
final class AppRouter: NSObject, @preconcurrency NavigatorDelegate {
    static let shared = AppRouter()

    private var window: UIWindow?
    private var tabBar: TabBarController?
    private var pending: PushTarget?
    private var submitting: Visitable?
    private var lastUser = ""
    /// Challenges that came while the Basic sheet was up: one answer covers every tab's web view.
    private var basicWaiting: [(URLSession.AuthChallengeDisposition, URLCredential?) -> Void] = []
    /// Each tab's ☰ menu, as its own page last reported it: the ticked item belongs to that page.
    private var menus: [DepotTab: DepotMenu] = [:]
    /// The newest page's problem dot, on every tab's button; and the items that carried it (Status).
    private var problems = false
    private var dotPaths: Set<String> = []
    private var pathConfigurationReloaded = false

    func attach(_ window: UIWindow) {
        self.window = window
        startTabs()
    }

    /// An App-Mitteilung's target replaces the page in its tab, or in the current tab when it is no tab's page; the
    /// page already there reloads in place (spec AM-1, AM-6).
    func open(_ target: PushTarget) {
        guard tabBar != nil else {
            pending = target
            return
        }
        let url = target.url(base: AppConfig.base)
        log.info("App-Mitteilung opens \(url.path(), privacy: .public)")
        show(url)
    }

    /// Replaces the page of `url`'s tab, or of the current tab when it is no tab's page, and selects that tab
    /// (spec AB-17, AB-19, AM-1). A tab not shown yet starts at `url` instead of its own page.
    func show(_ url: URL) {
        guard let tabBar else { return }
        let tab = DepotTab(url: url, base: AppConfig.base) ?? tabBar.current
        tabBar.select(tab)
        tabBar.navigators[tab]!.route(url, options: VisitOptions(action: .replace))
    }

    /// A file download met a login answer: reload the page as a cold boot, which meets Access (the route handler
    /// shows its login, which returns to this page) or the Basic challenge (the native sheet) (DF-3). The download's
    /// Access `Location` would return to the file, which the login view never finishes on.
    func reloadForLogin() {
        log.info("login answer: reloading the page as a cold boot")
        tabBar?.activeNavigator.reload()
    }

    /// The Access login took over (first launch, or the Access session expired mid-use).
    func showLogin(_ url: URL) {
        guard !(window?.rootViewController is AccessLoginViewController) else { return }
        tabBar = nil
        menus = [:]
        window?.rootViewController = AccessLoginViewController(url: url) { [weak self] landed in
            FilePreview.lastLoginAnswer = nil
            self?.startTabs(landedAt: landed)
        }
    }

    /// A PDF or the CSV export: download with the web view's cookies, preview natively (spec DF-1…4).
    func openFile(_ url: URL) {
        guard let presenter = topController() else { return }
        FilePreview.open(url, from: presenter)
    }

    /// Another site's page (onvista, ING) in a Safari sheet over the current page, so the Main Operator stays in the
    /// app; swiping it down or its close button returns to the same page (spec AB-8). Not Hotwire's Safari handler: it first
    /// tries the URL as a universal link, which would open the site's own app.
    func openExternal(_ url: URL) {
        guard let presenter = topController() else { return }
        let safari = SFSafariViewController(url: url)
        safari.modalPresentationStyle = .pageSheet
        presenter.present(safari, animated: true)
    }

    /// Every tab starts fresh: at launch and after the Access login (spec AB-21).
    private func startTabs(landedAt landed: URL? = nil) {
        let tabBar = TabBarController(navigatorDelegate: self)
        self.tabBar = tabBar
        window?.rootViewController = tabBar
        // `pending` stays until a page has loaded signed in: if Access takes over first, the next tab bar opens it.
        if let target = pending.map({ $0.url(base: AppConfig.base) }) ?? landed { show(target) }
        tabBar.activeNavigator.start()  // Portfolio, unless the target already gave its tab a page
    }

    /// The page script's `depotMenu` message from one tab's web view (spec AB-17, AB-18).
    func menuArrived(_ body: Any, from webView: WKWebView?) {
        guard let tabBar, let tab = DepotTab.allCases.first(where: { tabBar.navigators[$0]!.session.webView === webView })
        else { return }
        let menu = DepotMenu(message: body, base: AppConfig.base)
        menus[tab] = menu
        if let menu {
            problems = menu.problems
            dotPaths.formUnion(menu.items.filter(\.dot).map { $0.url.path() })
        }
        DepotTab.allCases.forEach(updateMenuButton)
    }

    private func updateMenuButton(_ tab: DepotTab) {
        tabBar?.navigators[tab]!.rootViewController.topViewController?.navigationItem.rightBarButtonItem = menuButton(tab)
    }

    /// A new button each time: one bar button item can't sit in two navigation items, the old page's and the new one's.
    private func menuButton(_ tab: DepotTab) -> UIBarButtonItem? {
        menus[tab].map { MenuButton.make($0, problems: problems, dotPaths: dotPaths) { [weak self] url in self?.show(url) } }
    }

    private func topController() -> UIViewController? {
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    // MARK: NavigatorDelegate

    /// A link to another tab's page selects that tab instead (spec AB-19). A replace visit on a tab's stack (every Depot
    /// link, Depot ADR 0008, and every page the app opens) shows the page on screen until the next one has rendered
    /// (spec AB-15, AM-6).
    func handle(proposal: VisitProposal, from navigator: Navigator) -> ProposalResult {
        if let tab = DepotTab(url: proposal.url, base: AppConfig.base), let tabBar, tab != tabBar.tab(of: navigator) {
            let url = proposal.url
            DispatchQueue.main.async { [weak self] in self?.switchTab(to: tab, url: url) }
            return .reject
        }
        guard proposal.options.action == .replace, proposal.context == .default,
              let previous = navigator.rootViewController.topViewController else { return .accept }
        let controller = DepotWebViewController(url: proposal.url, replacing: previous)
        // The ☰ stays on screen while the next page loads; its message updates it after the render (AB-17).
        controller.navigationItem.rightBarButtonItem = tabBar?.tab(of: navigator).flatMap(menuButton)
        return .acceptCustom(controller)
    }

    /// The tab's page stays as it is when it is that page already; else `url` replaces it.
    private func switchTab(to tab: DepotTab, url: URL) {
        guard let tabBar else { return }
        let top = tabBar.navigators[tab]!.rootViewController.topViewController as? Visitable
        if top?.currentVisitableURL.absoluteString == url.absoluteString {
            tabBar.select(tab)
        } else {
            show(url)
        }
    }

    func requestDidFinish(at url: URL) {
        guard AppConfig.destination(of: url) == .app else { return }
        if let pending, url == pending.url(base: AppConfig.base) { self.pending = nil }
        // The first load of the Depot's path configuration ran before any login, so it got a redirect; the cookies
        // are in place now (spec path-configuration.md).
        if !pathConfigurationReloaded {
            pathConfigurationReloaded = true
            SceneDelegate.loadPathConfiguration()
        }
        Registrar.shared.signedInPageLoaded()
    }

    /// The Depot's HTTP Basic Auth during a cold boot: ask once in the native sheet; the credential is used for this
    /// one answer only (`.none`), and the Depot's `depot_auth` cookie carries the login from then on (spec AB-2, AB-3).
    func didReceiveAuthenticationChallenge(_ challenge: URLAuthenticationChallenge,
                                           completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let space = challenge.protectionSpace
        guard Anmeldung.isBasicChallenge(host: space.host, method: space.authenticationMethod, base: AppConfig.base),
              let presenter = topController() else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        log.info("Basic Auth challenge, previous failures \(challenge.previousFailureCount)")
        basicWaiting.append(completionHandler)
        guard basicWaiting.count == 1 else { return }  // the sheet is up already: its answer covers this one too
        BasicLoginView.present(on: presenter, user: lastUser, failed: challenge.previousFailureCount > 0) { [weak self] user, password in
            guard let self else { return }
            lastUser = user
            FilePreview.lastLoginAnswer = nil
            let credential = URLCredential(user: user, password: password, persistence: .none)
            let waiting = basicWaiting
            basicWaiting = []
            waiting.forEach { $0(.useCredential, credential) }
        }
    }

    /// Turbo's progress bar is the browser adapter's; under Hotwire Native a slow submit (Neu aufbauen) would show
    /// nothing. The spinner is native (spec AB-7).
    func formSubmissionDidStart(to url: URL) {
        submitting = tabBar?.activeNavigator.activeNavigationController.topViewController as? Visitable
        submitting?.showVisitableActivityIndicator()
    }

    func formSubmissionDidFinish(at url: URL) {
        submitting?.hideVisitableActivityIndicator()
        submitting = nil
    }

    func visitableDidFailRequest(_ visitable: Visitable, error: HotwireNativeError, retryHandler: RetryBlock?) {
        // A Turbo visit (a fetch) that got 401 never sees the challenge: reload as a cold boot, which does (AB-5).
        if let status = error.statusCode, Anmeldung.needsBasicLogin(statusCode: status), tabBar != nil {
            reloadForLogin()
            return
        }
        ConnectionErrorView.present(on: visitable.visitableViewController, retry: retryHandler)
    }
}

/// Decides every route with DepotKit's LinkPolicy (spec AB-1, AB-8, DF-1). Replaces Hotwire's default handlers:
/// the Access login would otherwise open in SFSafariViewController, which doesn't share the app's cookies.
struct LinkPolicyRouteHandler: RouteDecisionHandler {
    let name = "link-policy"

    func matches(proposal: VisitProposal, configuration: Navigator.Configuration) -> Bool { true }

    func handle(proposal: VisitProposal, configuration: Navigator.Configuration, navigator: Navigating) -> Router.Decision {
        let url = proposal.url
        switch AppConfig.destination(of: url) {
        case .app:
            return .navigate
        case .accessLogin:
            MainActor.assumeIsolated { AppRouter.shared.showLogin(url) }
        case .file:
            MainActor.assumeIsolated { AppRouter.shared.openFile(url) }
        case .external:
            switch url.scheme {
            case "https", "http": MainActor.assumeIsolated { AppRouter.shared.openExternal(url) }
            case "mailto", "tel": MainActor.assumeIsolated { UIApplication.shared.open(url) }
            default: break
            }
        }
        return .cancel
    }
}
