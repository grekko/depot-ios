import ActivityKit
import DepotKit
import UIKit
import UserNotifications

/// Asks for notification permission after the Anmeldung and keeps the Depot's copy of this device's Geräte-Token and
/// Start-Token current (spec AB-9, LN-7). A registration that couldn't be sent waits for the next signed-in page load.
@MainActor
final class Registrar {
    static let shared = Registrar()

    private var apnsToken: Data?
    private var startToken: Data?
    private var sent = false
    /// Counts sends: only the newest may set `sent`, so an older success can't hide a failed send of a new Start-Token.
    private var sends = 0

    /// From launch: re-register when permission was given before (APNs hands a token on every launch).
    func start() {
        // The Start-Token lets the NAS start a Limitnähe while the app is closed (Depot ADR 0025). It changes now and
        // then, and needs no notification permission to be observed; the registration waits for the Geräte-Token.
        Task {
            for await token in Activity<LimitnaeheAttributes>.pushToStartTokenUpdates { didRegister(startToken: token) }
        }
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

    /// A new Start-Token is a registration that changed: the Depot gets it on the next send, which fails and retries
    /// like the Geräte-Token's.
    func didRegister(startToken token: Data) {
        guard token != startToken else { return }
        startToken = token
        sent = false
        Task { await send() }
    }

    private func send() async {
        guard let apnsToken else { return }
        sends += 1
        let this = sends
        let ok = await NativeClient.send(AppConfig.api.registerDevice(apnsToken: apnsToken, environment: AppConfig.environment,
                                                                      startToken: startToken)) == .ok
        if this == sends { sent = ok }
    }
}
