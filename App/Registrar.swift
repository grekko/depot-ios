import ActivityKit
import DepotKit
import UIKit
import UserNotifications

/// Asks for notification permission after the Anmeldung and keeps the Depot's copy of this device's Geräte-Token and
/// Start-Token current (spec AB-9, LN-7). A registration that couldn't be sent waits for the next signed-in page load.
@MainActor
final class Registrar {
    static let shared = Registrar()

    private var state = DeviceRegistration()

    /// From launch: observe Start-Token updates; sending waits for a signed-in page load and a Geräte-Token.
    func start() {
        // The Start-Token lets the NAS start a Limitnähe while the app is closed (Depot ADR 0025). It changes now and
        // then, and needs no notification permission to be observed; the registration waits for the Geräte-Token.
        Task {
            for await token in Activity<LimitnaeheAttributes>.pushToStartTokenUpdates { didRegister(startToken: token) }
        }
    }

    /// A Depot page loaded, so the cookies are fresh: ask for permission the first time, register with APNs or resend
    /// what failed.
    func signedInPageLoaded() {
        Task {
            await NativeClient.keepAccessCookie()
            let center = UNUserNotificationCenter.current()
            let status = await center.notificationSettings().authorizationStatus.registrationStatus
            switch state.signedInPageLoaded(authorizationStatus: status) {
            case .none:
                break
            case .askPermission:
                let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
                if state.permissionFinished(granted: granted) {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            case .registerForAPNs:
                UIApplication.shared.registerForRemoteNotifications()
            case .send(let payload):
                await send(payload)
            }
        }
    }

    func didRegister(apnsToken token: Data) {
        guard let payload = state.didReceiveAPNsToken(token) else { return }
        Task { await send(payload) }
    }

    func didFailToRegisterAPNs() {
        state.didFailToRegisterAPNs()
    }

    /// A new Start-Token is a registration that changed: the Depot gets it on the next send, which fails and retries
    /// like the Geräte-Token's.
    func didRegister(startToken token: Data) {
        guard let payload = state.didReceiveStartToken(token) else { return }
        Task { await send(payload) }
    }

    private func send(_ initial: DeviceRegistration.Payload) async {
        var next: DeviceRegistration.Payload? = initial
        while let payload = next {
            let ok = await NativeClient.send(
                AppConfig.api.registerDevice(apnsToken: payload.apnsToken, environment: AppConfig.environment,
                                             startToken: payload.startToken)
            ) == .ok
            next = state.sendFinished(payload, ok: ok)
        }
    }
}

private extension UNAuthorizationStatus {
    var registrationStatus: DeviceRegistration.AuthorizationStatus {
        switch self {
        case .notDetermined: .notDetermined
        case .authorized: .authorized
        default: .other
        }
    }
}
