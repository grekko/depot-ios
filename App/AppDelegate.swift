@preconcurrency import HotwireNative
import DepotKit
import OSLog
import UIKit
import UserNotifications

let log = Logger(subsystem: "de.grekko.depot-ios", category: "app")

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        #if DEBUG
        Hotwire.config.debugLoggingEnabled = true
        DebugOpen.observe()
        #endif
        FilePreview.cleanUpStaleFiles()
        // Set before launch finishes, so the tap that launched the app reaches it (spec AM-3).
        UNUserNotificationCenter.current().delegate = self
        Registrar.shared.start()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Registrar.shared.didRegister(apnsToken: deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        log.error("APNs registration failed: \(error.localizedDescription, privacy: .public)")
        Registrar.shared.didFailToRegisterAPNs()
    }
}

// Completion-handler variants: the async ones can't take UNNotification across into the main actor.
extension AppDelegate: @preconcurrency UNUserNotificationCenterDelegate {
    /// App-Mitteilungen show while the app is open, too (spec AM-4).
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
            AppRouter.shared.open(PushTarget(userInfo: response.notification.request.content.userInfo))
        }
        completionHandler()
    }
}
