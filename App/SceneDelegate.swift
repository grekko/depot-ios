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
        // A tap on the Limitnähe while the app is closed arrives here (spec LN-6).
        openLimitnaehe(connectionOptions.urlContexts)
    }

    func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) { openLimitnaehe(contexts) }

    /// The Limitnähe's tap opens Portfolio the way a Kursalarm's does: held until a page has loaded signed in.
    private func openLimitnaehe(_ contexts: Set<UIOpenURLContext>) {
        for context in contexts {
            if let target = PushTarget(openURL: context.url) { AppRouter.shared.open(target) }
        }
    }

    private static func configureHotwire() {
        // The Depot hides its own nav bar only for this token, so an older build keeps it (ADR 0006).
        Hotwire.config.applicationUserAgentPrefix = "Depot-App native-nav/1;"
        Hotwire.config.makeCustomWebView = { configuration in
            configuration.userContentController.addUserScript(MenuButton.script)
            configuration.userContentController.add(MenuMessages(), name: "depotMenu")
            let webView = WKWebView(frame: .zero, configuration: configuration)
            #if DEBUG
            webView.isInspectable = true
            #endif
            return webView
        }
        Hotwire.config.defaultViewController = { url in MainActor.assumeIsolated { DepotWebViewController(url: url) } }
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

/// The page script's ☰ items (`MenuButton.script`), handed to the router with the web view they came from.
private final class MenuMessages: NSObject, WKScriptMessageHandler {
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated { AppRouter.shared.menuArrived(message.body, from: message.webView) }
    }
}
