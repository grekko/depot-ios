import DepotKit
@preconcurrency import HotwireNative
import SafariServices
import UIKit
import WebKit

/// Owns the window's root: the tab bar with one Hotwire Navigator per tab, Status included, and the Menü-Sheet over it
/// (ADR 0006, ADR 0007, ADR 0010), or the Access login before it.
/// Sends a page to its tab or the Menü-Sheet, answers the Depot's Basic Auth challenge with the native sheet (ADR 0002), opens PDFs and
/// the CSV export natively, holds an App-Mitteilung's target until a page has loaded signed in (spec AM-3) or the Basic
/// sheet is answered, and keeps the tabs and the ☰ menus as the pages report them.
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
    private var preloader = TabPreloader()
    private var pathConfigurationReloaded = false

    func attach(_ window: UIWindow) {
        self.window = window
        startTabs()
    }

    /// An App-Mitteilung's target replaces the page in its tab, or in the Menü-Sheet when it is no tab's page; the page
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

    /// An App-Mitteilung's page, or one after the Access login: replaces the page of `url`'s tab and selects it, or
    /// for any other page the Menü-Sheet's page, even when it is that page already (AM-6). What closes first:
    /// `PageRoute`. A tab not shown yet starts at `url` instead of its own page.
    func show(_ url: URL) {
        follow(url, keepingShown: false)
    }

    /// A link or a Menü item: as `show`, but the page on screen already stays, scrolled to the row the fragment names
    /// (the share page's "← Portfolio"), and what closes first closes animated (spec AB-17, AB-19).
    private func go(_ url: URL) {
        follow(url, keepingShown: true)
    }

    private func follow(_ url: URL, keepingShown: Bool) {
        guard let tabBar else { return }
        let key = tabBar.key(for: url)
        let tabPage = key != TabBarController.sheetKey
        let sheet = tabBar.shownSheet
        let navigator = tabPage ? tabBar.navigators[key] : sheet
        let top = (navigator?.rootViewController.topViewController as? Visitable)?.currentVisitableURL
        let route = PageRoute(tabPage: tabPage, sheetShown: sheet != nil,
                              overSheet: sheet?.rootViewController.presentedViewController != nil,
                              overTabBar: tabBar.presentedViewController != nil,
                              pageShown: keepingShown && navigator != nil && DepotTab.isShown(url, top: top))
        switch route {
        case .closeAll:
            FilePreview.clear()
            // Animated only for a link or Menü item to a tab's page, as the sheet closes over it.
            tabBar.dismiss(animated: keepingShown && tabPage) { [weak self] in self?.follow(url, keepingShown: keepingShown) }
        case .closeAboveSheet:
            // Hotwire pushes a visit while its stack has something presented: close it, the sheet stays.
            FilePreview.clear()
            (sheet!.rootViewController as! DepotNavigationController).closeAbove { [weak self] in
                self?.follow(url, keepingShown: keepingShown)
            }
        case .keep:
            if tabPage { tabBar.select(key) }
            // Hotwire turns a route to the page on screen into a refresh that keeps the scroll position: scroll here.
            if let row = url.fragment() {
                let id = String(data: try! JSONEncoder().encode(row), encoding: .utf8)!
                navigator!.session.webView.evaluateJavaScript("document.getElementById(\(id))?.scrollIntoView()")
            }
        case .routeInTab:
            navigator!.route(url, options: VisitOptions(action: .replace))
            tabBar.select(key)  // after the route, so the tab's first show finds its page and doesn't load its own first
        case .routeInSheet:
            sheet!.route(url, options: VisitOptions(action: .replace))
        case .newSheet:
            let navigator = tabBar.newSheet()
            navigator.route(url, options: VisitOptions(action: .replace))
            // After the Access login (and at launch) the tab bar has only just become the window's root: UIKit refuses
            // a presentation until its view is in the window, so present on the next turn of the run loop; unless a
            // later route made another sheet meanwhile.
            DispatchQueue.main.async { [weak tabBar] in
                guard let tabBar, tabBar.presentedViewController == nil,
                      tabBar.navigators[TabBarController.sheetKey] === navigator else { return }
                tabBar.present(navigator.rootViewController, animated: true)
            }
        }
    }

    /// A Depot page put into `parent`'s stack: on Status it gets the Menü button (spec AB-20); in the Menü-Sheet ✕ and
    /// no pull to refresh, which fights the swipe down (AB-17, ADR 0010).
    func fit(_ page: DepotWebViewController, into parent: UIViewController) {
        guard let tabBar else { return }
        if parent === tabBar.navigators[TabBarController.statusPath]?.rootViewController {
            let menu = UIMenu(children: [UIDeferredMenuElement.uncached { [weak self] done in
                done(self?.menuActions() ?? [])
            }])
            let item = UIBarButtonItem(image: UIImage(systemName: "line.3.horizontal"), menu: menu)
            item.accessibilityLabel = String(localized: "menu.label", defaultValue: "Menü")
            page.navigationItem.rightBarButtonItem = item
        } else if parent === tabBar.navigators[TabBarController.sheetKey]?.rootViewController {
            page.navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak tabBar] _ in
                tabBar?.dismiss(animated: true)
            })
            page.visitableView.allowsPullToRefresh = false
        }
    }

    /// The Menü: the Status page's ☰ items, else the newest page's, without the tabs' pages (spec AB-17, AB-20).
    private func menuActions() -> [UIMenuElement] {
        guard let tabBar else { return [] }
        let items = menus.list(tabs: tabBar.depotTabs, base: AppConfig.base) ?? []
        return items.map { item in UIAction(title: item.title) { [weak self] _ in self?.go(item.url) } }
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
        FilePreview.clear()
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
        preloader = TabPreloader()
        let tabBar = TabBarController(DepotTab.stored(in: .standard), navigatorDelegate: self)
        self.tabBar = tabBar
        window?.rootViewController = tabBar
        // The held target stays until a page has loaded signed in: if Access takes over first, the next tab bar opens it.
        held.routed()
        if let target = held.url ?? landed { show(target) }
        tabBar.startSelected()  // the first tab, unless the target already gave its tab a page
    }

    /// The page script's `depotMenu` message from one tab's web view or the Menü-Sheet's: the tabs (spec AB-16) and
    /// its ☰ (AB-17, AB-18).
    func menuArrived(_ body: Any, from webView: WKWebView?) {
        guard let tabBar, let key = tabBar.key(of: webView) else { return }
        if let tabs = DepotTab.list(message: body, base: AppConfig.base), !tabBar.shows(tabs) {
            DepotTab.store(tabs, in: .standard)
            tabBar.update(tabs)
            tabBar.startSelected()
            preloadNext()
            guard tabBar.navigators[key] != nil else { return }  // the page's own tab is gone
        }
        menus.take(DepotMenu(message: body, base: AppConfig.base), from: key)
        tabBar.showProblems(menus.problems)
    }

    /// Starts the next unloaded tab in the background, one at a time, once a signed-in page has rendered, the
    /// selected tab's page has rendered or failed, and no App-Mitteilung waits to open (ADR 0009).
    private func preloadNext() {
        guard let tabBar,
              let key = preloader.next(tabs: tabBar.depotTabs, selected: tabBar.currentKey, loaded: tabBar.loadedKeys,
                                       sheetUp: !basicWaiting.isEmpty, holding: held.waiting)
        else { return }
        log.info("Preloading tab \(key, privacy: .public)")
        tabBar.start(key)
    }

    private func topController() -> UIViewController? {
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    // MARK: NavigatorDelegate

    /// A link to a page of another tab selects that tab, and a link from a tab to any other page opens the Menü-Sheet
    /// (spec AB-17, AB-19). A replace visit on a tab's stack (every Depot link, Depot ADR 0008, and every page the app
    /// opens) shows the page on screen until the next one has rendered (spec AB-15, AM-6).
    func handle(proposal: VisitProposal, from navigator: Navigator) -> ProposalResult {
        // Why each route and its order: `ProposalRoute` (DepotKit).
        let url = proposal.url
        switch ProposalRoute(refresh: proposal.presentation == .refresh, modal: proposal.context == .modal,
                             presented: presentedOver(navigator),
                             sameTab: tabBar?.key(for: url) == tabBar?.key(of: navigator)) {
        case .screenshotAndAccept:
            (navigator.rootViewController.topViewController as? Visitable)?.visitableView.updateScreenshot()
            if proposal.context == .default {
                preloader.visitStarted(in: tabBar?.key(of: navigator))
            }
            return .accept
        case .closeThenGo:
            DispatchQueue.main.async { [weak self, tabBar] in tabBar?.dismiss(animated: true) { self?.go(url) } }
            return .reject
        case .go:
            DispatchQueue.main.async { [weak self] in self?.go(url) }
            return .reject
        case .accept: break
        }
        if proposal.context == .default {
            preloader.visitStarted(in: tabBar?.key(of: navigator))  // a failed tab loading again holds back the next preload
        }
        guard proposal.options.action == .replace, proposal.context == .default,
              let previous = navigator.rootViewController.topViewController else { return .accept }
        return .acceptCustom(DepotWebViewController(url: proposal.url, replacing: previous))
    }

    /// Something is presented over the page of `navigator`: `PageRoute.presented`.
    private func presentedOver(_ navigator: Navigator) -> Bool {
        guard let tabBar else { return false }
        let sheet = tabBar.shownSheet
        return PageRoute.presented(proposerIsSheet: navigator === tabBar.navigators[TabBarController.sheetKey],
                                   proposerIsSelectedTab: navigator === tabBar.navigators[tabBar.currentKey],
                                   sheetShown: sheet != nil,
                                   overSheet: sheet?.rootViewController.presentedViewController != nil,
                                   overTabBar: tabBar.presentedViewController != nil)
    }

    /// Hotwire reports a cancelled or failed visit as finished too. The cold boot that Access cancelled reports from
    /// the tab bar the login has just replaced, which UIKit lets go a moment later: it must not use up the held target,
    /// which the next tab bar opens (spec AM-3).
    func requestDidFinish(at url: URL) {
        guard tabBar != nil, AppConfig.destination(of: url) == .app else { return }
        if let target = held.pageLoaded(url, sheetUp: !basicWaiting.isEmpty) {
            show(target)
        } else {
            preloadNext()  // nothing held to open: preloading may go on (it waited while a held target was to be routed)
        }
    }

    /// A page rendered, `landed` as the web view ended up. Only this proves the sign-in (spec AB-9): a visit that
    /// failed (500, no network) also reaches `requestDidFinish`, with the Depot's URL.
    func pageRendered(landed: URL, from webView: WKWebView) {
        guard let tabBar, tabBar.owns(webView), AppConfig.destination(of: landed) == .app else { return }
        // The first load of the Depot's path configuration ran before any login, so it got a redirect; the cookies
        // are in place now (spec path-configuration.md).
        if !pathConfigurationReloaded {
            pathConfigurationReloaded = true
            SceneDelegate.loadPathConfiguration()
        }
        Registrar.shared.signedInPageLoaded()
        preloader.pageRendered(in: tabBar.key(of: webView))
        preloadNext()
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
        let failedKey = tabBar?.key(of: visitable.visitableViewController)
        preloader.visitFailed(in: failedKey)
        // A Turbo visit (a fetch) that got 401 never sees the challenge: reload as a cold boot, which does (AB-5).
        if let status = error.statusCode, Anmeldung.needsBasicLogin(statusCode: status), tabBar != nil {
            reloadForLogin()
            return
        }
        ConnectionErrorView.present(on: visitable.visitableViewController, retry: retryHandler.map { retry in
            { [weak self] in
                self?.preloader.visitStarted(in: failedKey)  // no preload next to the retry
                retry()
            }
        })
        preloadNext()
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
