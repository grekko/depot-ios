import DepotKit
@preconcurrency import HotwireNative
import SafariServices
import UIKit

/// Owns the window's root: the Hotwire Navigator, or the Access login before it. Answers the Depot's Basic Auth
/// challenge with the native sheet (ADR 0002), opens PDFs and the CSV export natively, and holds an
/// App-Mitteilung's target until a page has loaded signed in (spec AM-3).
@MainActor
final class AppRouter: NSObject, @preconcurrency NavigatorDelegate {
    static let shared = AppRouter()

    private var window: UIWindow?
    private var navigator: Navigator?
    private var pending: PushTarget?
    private var submitting: Visitable?
    private var lastUser = ""
    private var pathConfigurationReloaded = false

    func attach(_ window: UIWindow) {
        self.window = window
        startNavigator()
    }

    func open(_ target: PushTarget) {
        guard let navigator else {
            pending = target
            return
        }
        let url = target.url(base: AppConfig.base)
        let stack = navigator.rootViewController.viewControllers
        func shows(_ controller: UIViewController?) -> Bool {
            (controller as? Visitable).map { target.isShown(at: $0.currentVisitableURL, base: AppConfig.base) } == true
        }
        // The target on top or right below it reloads in place, not stacked or from Turbo's cache (spec AM-6).
        let below = stack.count >= 2 && shows(stack[stack.count - 2])
        if below { navigator.pop(animated: false) }
        let inPlace = below || shows(stack.last)
        log.info("App-Mitteilung opens \(url.path(), privacy: .public), in place: \(inPlace)")
        navigator.route(url, options: VisitOptions(action: inPlace ? .replace : .advance))
    }

    /// A file download met a login answer: reload the page as a cold boot, which meets Access (the route handler
    /// shows its login, which returns to this page) or the Basic challenge (the native sheet) (DF-3). The download's
    /// Access `Location` would return to the file, which the login view never finishes on.
    func reloadForLogin() {
        log.info("login answer: reloading the page as a cold boot")
        navigator?.reload()
    }

    /// The Access login took over (first launch, or the Access session expired mid-use).
    func showLogin(_ url: URL) {
        guard !(window?.rootViewController is AccessLoginViewController) else { return }
        navigator = nil
        window?.rootViewController = AccessLoginViewController(url: url) { [weak self] landed in
            FilePreview.lastLoginAnswer = nil
            self?.startNavigator(landedAt: landed)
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

    private func startNavigator(landedAt landed: URL? = nil) {
        // Portfolio with its "/", as Turbo's links and a Kursalarm name it, so Hotwire's same-page check agrees (spec AM-6).
        let portfolio = PushTarget.page("/").url(base: AppConfig.base)
        let navigator = Navigator(configuration: .init(name: "main", startLocation: portfolio), delegate: self)
        self.navigator = navigator
        window?.rootViewController = navigator.rootViewController
        navigator.start()
        // `pending` stays until a page has loaded signed in: if Access takes over first, the next Navigator opens it.
        let target = pending.map { $0.url(base: AppConfig.base) } ?? landed
        if let target, !PushTarget.page("/").isShown(at: target, base: AppConfig.base) { navigator.route(target) }
    }

    private func topController() -> UIViewController? {
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    // MARK: NavigatorDelegate

    /// A replace visit on the main stack (every Depot link, Depot ADR 0008) shows the page on screen until the next one
    /// has rendered (spec AB-15, AM-6). An advance (an App-Mitteilung's target) opens as before.
    func handle(proposal: VisitProposal, from navigator: Navigator) -> ProposalResult {
        guard proposal.options.action == .replace, proposal.context == .default,
              let previous = navigator.rootViewController.topViewController else { return .accept }
        return .acceptCustom(DepotWebViewController(url: proposal.url, replacing: previous))
    }

    /// A page rendered, `requested` as the visit named it, `landed` as the web view ended up. Only this means signed
    /// in: Hotwire's `requestDidFinish` also fires for a visit Access redirected away, with the Depot's URL.
    func pageRendered(requested: URL, landed: URL) {
        guard SignedIn.isShown(by: landed, base: AppConfig.base) else { return }
        if let pending, requested == pending.url(base: AppConfig.base) { self.pending = nil }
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
        BasicLoginView.present(on: presenter, user: lastUser, failed: challenge.previousFailureCount > 0) { [weak self] user, password in
            self?.lastUser = user
            FilePreview.lastLoginAnswer = nil
            completionHandler(.useCredential, URLCredential(user: user, password: password, persistence: .none))
        }
    }

    /// Turbo's progress bar is the browser adapter's; under Hotwire Native a slow submit (Neu aufbauen) would show
    /// nothing. The spinner is native (spec AB-7).
    func formSubmissionDidStart(to url: URL) {
        submitting = navigator?.activeNavigationController.topViewController as? Visitable
        submitting?.showVisitableActivityIndicator()
    }

    func formSubmissionDidFinish(at url: URL) {
        submitting?.hideVisitableActivityIndicator()
        submitting = nil
    }

    func visitableDidFailRequest(_ visitable: Visitable, error: HotwireNativeError, retryHandler: RetryBlock?) {
        // A Turbo visit (a fetch) that got 401 never sees the challenge: reload as a cold boot, which does (AB-5).
        if let status = error.statusCode, Anmeldung.needsBasicLogin(statusCode: status), navigator != nil {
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
