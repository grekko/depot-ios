import DepotKit
import UIKit
import UserNotifications

/// Asks for notification permission after the Anmeldung and keeps the Depot's copy of this device's Geräte-Token
/// current (spec AB-9). A registration that couldn't be sent waits for the next signed-in page load.
@MainActor
final class Registrar {
    static let shared = Registrar()

    private var apnsToken: Data?
    private var sent = false

    /// From launch: re-register when permission was given before (APNs hands a token on every launch).
    func start() {
        Task {
            if await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized {
                UIApplication.shared.registerForRemoteNotifications()
            }
        }
    }

    /// A Depot page loaded, so the cookies are fresh: ask for permission the first time, resend what failed.
    func signedInPageLoaded() {
        Task {
            await NativeClient.keepAccessCookie()
            let center = UNUserNotificationCenter.current()
            if await center.notificationSettings().authorizationStatus == .notDetermined {
                let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
                if granted { UIApplication.shared.registerForRemoteNotifications() }
                return
            }
            if apnsToken != nil, !sent { await send() }
        }
    }

    func didRegister(apnsToken token: Data) {
        apnsToken = token
        Task { await send() }
    }

    private func send() async {
        guard let apnsToken else { return }
        sent = await NativeClient.send(AppConfig.api.registerDevice(apnsToken: apnsToken, environment: AppConfig.environment)) == .ok
    }
}
