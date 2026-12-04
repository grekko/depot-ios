import DepotKit
@preconcurrency import HotwireNative
import SafariServices
import UIKit
import WebKit

/// Owns the window's root: the tab bar with one Hotwire Navigator per tab, ☰ included (ADR 0006, ADR 0007, ADR 0008),
/// or the Access login before it.
/// Sends a page to its tab, answers the Depot's Basic Auth challenge with the native sheet (ADR 0002), opens PDFs and
/// the CSV export natively, holds an App-Mitteilung's target until a page has loaded signed in (spec AM-3) or the Basic
/// sheet is answered, and keeps the tabs and each tab's ☰ menu as the pages report them.
@MainActor
final class AppRouter: NSObject, @preconcurrency NavigatorDelegate {
    static let shared = AppRouter()

    private var window: UIWindow?
    private var tabBar: TabBarController?
    private var held = HeldTarget()
    private var submitting: Visitable?
    private var lastUser = ""
    /// Challenges waiting for the Basic sheet's answer: one answer covers every tab's web view (two tabs can meet the
    /// challenge at once, a launch and a quick tab tap).
    private var basicWaiting: [(URLSession.AuthChallengeDisposition, URLCredential?) -> Void] = []
    private var menus = DepotMenus()
    private var pathConfigurationReloaded = false

    func attach(_ window: UIWindow) {
        self.window = window
        startTabs()
    }

    /// An App-Mitteilung's target replaces the page in its tab, or under ☰ when it is no web tab's page; the page
    /// already there reloads in place (spec AM-1, AM-6). Held while the Access login or the Basic sheet is up: a
    /// route would take the sheet away unanswered and leave every tab waiting for it (AB-21).
    func open(_ target: PushTarget) {
        let url = target.url(base: AppConfig.base)
        held.hold(url)  // the newest target, until its page has loaded: an older one never opens over it
        guard tabBar != nil, basicWaiting.isEmpty else {
            log.info("App-Mitteilung held: \(url.path(), privacy: .public)")
            return
        }
        log.info("App-Mitteilung opens \(url.path(), privacy: .public)")
        held.routed()
        show(url)
    }

    /// Replaces the page of `url`'s tab, ☰ when it is no web tab's page, and selects that tab (spec AB-17, AB-19,
    /// AM-1). A tab not shown yet starts at `url` instead of its own page.
    func show(_ url: URL) {
        guard let tabBar else { return }
        // Hotwire pushes a visit while its stack has something presented (the PDF preview, a Safari sheet): close it.
        if tabBar.presentedViewController != nil {
            tabBar.dismiss(animated: false) { [weak self] in self?.show(url) }
            return
        }
        let key = tabBar.key(for: url)
        tabBar.navigators[key]!.route(url, options: VisitOptions(action: .replace))
        tabBar.select(key)  // after the route, so the tab's first show finds its page and doesn't load its own first
    }

    /// A link or a ☰ item: selects `url`'s tab, which keeps its page when it is that page already (query included),
    /// scrolled to the row the fragment names (the share page's "← Portfolio"), else `url` replaces it (spec AB-17,
    /// AB-19).
    private func go(_ url: URL) {
        guard let tabBar else { return }
        let key = tabBar.key(for: url)
        let top = tabBar.navigators[key]?.rootViewController.topViewController as? Visitable
        if DepotTab.isShown(url, top: top?.currentVisitableURL) {
            tabBar.select(key)
            // Hotwire turns a route to the page on screen into a refresh that keeps the scroll position: scroll here.
            if let row = url.fragment(), let webView = tabBar.navigators[key]?.session.webView {
                let id = String(data: try! JSONEncoder().encode(row), encoding: .utf8)!
                webView.evaluateJavaScript("document.getElementById(\(id))?.scrollIntoView()")
            }
        } else {
            show(url)
        }
    }

    /// The ☰ list over the page on screen (spec AB-20); nothing before any page reported a menu.
    private func openList() {
        guard let tabBar, tabBar.presentedViewController == nil,
              let items = menus.list(for: tabBar.currentKey, tabs: tabBar.depotTabs, base: AppConfig.base) else { return }
        tabBar.present(MenuList(items, dot: menus.dot, at: tabBar.menuTab) { [weak self] url in self?.go(url) }, animated: true)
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
        // The login replaced the window's root, the sheet with it: no challenge is left without an answer.
        basicWaiting.forEach { $0(.cancelAuthenticationChallenge, nil) }
        basicWaiting = []
        menus = DepotMenus()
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
        let tabBar = TabBarController(DepotTab.stored(in: .standard), navigatorDelegate: self)
        tabBar.openList = { [weak self] in self?.openList() }
        self.tabBar = tabBar
        window?.rootViewController = tabBar
        // The held target stays until a page has loaded signed in: if Access takes over first, the next tab bar opens it.
        held.routed()
        if let target = held.url ?? landed { show(target) }
        tabBar.startSelected()  // the first tab, unless the target already gave its tab a page
    }

    /// The page script's `depotMenu` message from one tab's web view: the tabs (spec AB-16) and its ☰ (AB-17, AB-18).
    func menuArrived(_ body: Any, from webView: WKWebView?) {
        guard let tabBar, let key = tabBar.navigators.first(where: { $0.value.session.webView === webView })?.key
        else { return }
        if let tabs = DepotTab.list(message: body, base: AppConfig.base), tabs != tabBar.depotTabs {
            DepotTab.store(tabs, in: .standard)
            tabBar.update(tabs)
            tabBar.startSelected()
            guard tabBar.navigators[key] != nil else { return }  // the page's own tab is gone
        }
        menus.take(DepotMenu(message: body, base: AppConfig.base), from: key)
        tabBar.showProblems(menus.problems)
    }

    private func topController() -> UIViewController? {
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    // MARK: NavigatorDelegate

    /// A link to a page of another tab (a web tab's page, or any other page from a web tab) selects that tab instead
    /// (spec AB-17, AB-19). A replace visit on a tab's stack (every Depot link, Depot ADR 0008, and every page the app
    /// opens) shows the page on screen until the next one has rendered (spec AB-15, AM-6).
    func handle(proposal: VisitProposal, from navigator: Navigator) -> ProposalResult {
        // „Fertig“ in a sheet closes it and reloads the page behind. Hotwire screenshots a page only when it is left, and
        // a sheet doesn't leave it, so the page would show blank until the reload has rendered (G-HSHEET-3).
        if proposal.presentation == .refresh {
            (navigator.rootViewController.topViewController as? Visitable)?.visitableView.updateScreenshot()
            return .accept
        }
        // A link out of a sheet (Status, from a refused Vorschau) closes it first, then goes where any link goes: Hotwire
        // would push the page onto the one behind the sheet, and a tab switch would leave the sheet standing (AB-23).
        if proposal.context == .default, let tabBar, tabBar.presentedViewController != nil {
            let url = proposal.url
            DispatchQueue.main.async { [weak self] in tabBar.dismiss(animated: true) { self?.go(url) } }
            return .reject
        }
        // Default context only: a sheet's page (`/exit-orders/…`) is no web tab's page, so it would go under ☰ instead of
        // opening as the sheet the path configuration makes of it.
        if let tabBar, proposal.context == .default, tabBar.key(for: proposal.url) != tabBar.key(of: navigator) {
            let url = proposal.url
            DispatchQueue.main.async { [weak self] in self?.go(url) }
            return .reject
        }
        guard proposal.options.action == .replace, proposal.context == .default,
              let previous = navigator.rootViewController.topViewController else { return .accept }
        return .acceptCustom(DepotWebViewController(url: proposal.url, replacing: previous))
    }

    /// Hotwire reports a cancelled or failed visit as finished too. The cold boot that Access cancelled reports from
    /// the tab bar the login has just replaced, which UIKit lets go a moment later: it must not use up the held target,
    /// which the next tab bar opens (spec AM-3).
    func requestDidFinish(at url: URL) {
        guard tabBar != nil, AppConfig.destination(of: url) == .app else { return }
        if let target = held.pageLoaded(url, sheetUp: !basicWaiting.isEmpty) { show(target) }
    }

    /// A page rendered, `landed` as the web view ended up. Only this proves the sign-in (spec AB-9): a visit that
    /// failed (500, no network) also reaches `requestDidFinish`, with the Depot's URL.
    func pageRendered(landed: URL) {
        guard AppConfig.destination(of: landed) == .app else { return }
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
