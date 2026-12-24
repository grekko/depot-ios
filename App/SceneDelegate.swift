@preconcurrency import HotwireNative
import DepotKit
import UIKit
import WebKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        Self.configureHotwire()
        let window = UIWindow(windowScene: windowScene)
        self.window = window
        AppRouter.shared.attach(window)
        window.makeKeyAndVisible()
        // A tap on the Limitnähe or on the widget's "Zugang fehlt" while the app is closed arrives here (LN-6, WA-1).
        openLinks(connectionOptions.urlContexts)
    }

    func sceneDidBecomeActive(_ scene: UIScene) { Registrar.shared.appBecameActive() }

    func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) { openLinks(contexts) }

    /// The Limitnähe's tap opens Portfolio the way a Kursalarm's does: held until a page has loaded signed in. The
    /// widget's "Zugang fehlt" opens Widget-Zugang over whatever is on screen.
    private func openLinks(_ contexts: Set<UIOpenURLContext>) {
        for context in contexts {
            if let target = PushTarget(openURL: context.url) { AppRouter.shared.open(target) }
            if AppLink.isWidgetAccess(context.url) { AppRouter.shared.showWidgetAccess() }
        }
    }

    private static func configureHotwire() {
        // The Depot hides its own nav bar only for this token, so an older build keeps it (ADR 0006).
        Hotwire.config.applicationUserAgentPrefix = "Depot-App native-nav/1;"
        Hotwire.config.makeCustomWebView = { configuration in
            configuration.userContentController.addUserScript(MenuScript.script)
            configuration.userContentController.add(MenuMessages(), name: "depotMenu")
            let webView = WKWebView(frame: .zero, configuration: configuration)
            #if DEBUG
            webView.isInspectable = true
            #endif
            return webView
        }
        Hotwire.config.defaultViewController = { url in MainActor.assumeIsolated { DepotWebViewController(url: url) } }
        Hotwire.config.defaultNavigationController = { MainActor.assumeIsolated { DepotNavigationController() } }
        Hotwire.registerRouteDecisionHandlers([LinkPolicyRouteHandler()])
        loadPathConfiguration()
    }

    /// The bundled copy first, then the Depot's own (spec path-configuration.md).
    static func loadPathConfiguration() {
        Hotwire.loadPathConfiguration(from: [
            .file(Bundle.main.url(forResource: "path-configuration", withExtension: "json")!),
            .server(AppConfig.base.appending(path: "native/path_configuration/ios.json")),
        ])
    }
}

/// The page script's ☰ items (`MenuScript.script`), handed to the router with the web view they came from.
private final class MenuMessages: NSObject, WKScriptMessageHandler {
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame else { return }
        MainActor.assumeIsolated { AppRouter.shared.menuArrived(message.body, from: message.webView) }
    }
}

/// Every Navigator's stack. Hotwire calls `dismiss` on a stack at every visit to close the modal it may have
/// presented (the Exit Order sheet). UIKit hands that to whoever presents: the Menü-Sheet's own stack closed the sheet
/// at its second page, and a tab's stack, which sees what the tab bar presents, closed the sheet opened after the
/// login screen (both seen on the simulator, ADR 0010). So a stack closes only its own modal.
final class DepotNavigationController: HotwireNavigationController {
    /// The Navigator's modal stack (`modalRootViewController`).
    weak var modal: UIViewController?

    override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
        guard let modal, presentedViewController === modal else {
            completion?()
            return
        }
        super.dismiss(animated: flag, completion: completion)
    }

    /// Closes whatever is presented over this stack (Safari, a preview): the app's own call, not Hotwire's.
    func closeAbove(completion: @escaping () -> Void) {
        super.dismiss(animated: false, completion: completion)
    }
}

extension Navigator {
    /// A Navigator whose stack closes only its own modal (`DepotNavigationController`).
    @MainActor
    static func depot(_ configuration: Navigator.Configuration, delegate: NavigatorDelegate) -> Navigator {
        let navigator = Navigator(configuration: configuration, delegate: delegate)
        (navigator.rootViewController as? DepotNavigationController)?.modal = navigator.modalRootViewController
        return navigator
    }
}
