@preconcurrency import HotwireNative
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
    }

    private static func configureHotwire() {
        Hotwire.config.makeCustomWebView = { configuration in
            let webView = WKWebView(frame: .zero, configuration: configuration)
            #if DEBUG
            webView.isInspectable = true
            #endif
            return webView
        }
        Hotwire.config.showDoneButtonOnModals = true // the Verlierer sheet (spec path-configuration.md)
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
