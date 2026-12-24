import Foundation

/// Coordinates notification permission, APNs registration and serialized `POST /native/devices` sends for the
/// Geräte-Token and Limitnähe Start-Token (spec AB-9, AB-10, LN-7).
public struct DeviceRegistration: Equatable, Sendable {
    public enum AuthorizationStatus: Equatable, Sendable {
        case notDetermined
        case authorized
        case other
    }

    public struct Payload: Equatable, Sendable {
        public let apnsToken: Data
        public let startToken: Data?

        public init(apnsToken: Data, startToken: Data? = nil) {
            self.apnsToken = apnsToken
            self.startToken = startToken
        }
    }

    public enum Action: Equatable, Sendable {
        case none
        case askPermission
        case registerForAPNs
        case send(Payload)
    }

    private var apnsToken: Data?
    private var startToken: Data?
    private var signedIn = false
    private var askingPermission = false
    private var inFlight = false
    private var acknowledged: Payload?

    public init() {}

    /// A Depot page rendered with valid cookies. Asks for permission while undecided, registers with APNs on every
    /// load while authorized without a Geräte-Token (iOS may answer neither callback while offline; duplicate tokens
    /// are absorbed), or sends a dirty token pair if no request is in flight, also with notifications off, since the
    /// Start-Token needs no permission.
    public mutating func signedInPageLoaded(authorizationStatus: AuthorizationStatus) -> Action {
        signedIn = true
        switch authorizationStatus {
        case .notDetermined:
            guard !askingPermission else { return .none }
            askingPermission = true
            return .askPermission
        case .authorized where mustRegisterForAPNs(status: authorizationStatus):
            return .registerForAPNs
        case .authorized, .other:
            return beginSendIfNeeded().map(Action.send) ?? .none
        }
    }

    /// The app became active. A permission granted while no page loads (the question outlived the app, then "Allow" on
    /// a preloaded tab; or notifications switched on in Settings, then back to the running app) is only seen here.
    /// Registers with APNs when authorized and no Geräte-Token has arrived; never asks, and leaves the sign-in and the
    /// question's state alone. The token it brings is sent at once if a page has loaded signed in, else with the first
    /// signed-in page. A repeated registration brings the same token, which sends nothing twice.
    public func appBecameActive(authorizationStatus: AuthorizationStatus) -> Action {
        mustRegisterForAPNs(status: authorizationStatus) ? .registerForAPNs : .none
    }

    /// The one decision behind both: authorized and no Geräte-Token yet.
    private func mustRegisterForAPNs(status: AuthorizationStatus) -> Bool {
        status == .authorized && apnsToken == nil
    }

    /// Notification permission prompt completed. Returns true when the caller should register for remote notifications.
    public mutating func permissionFinished(granted: Bool) -> Bool {
        askingPermission = false
        return granted && apnsToken == nil
    }

    /// APNs delivered a Geräte-Token. Returns a payload to send immediately if signed in, idle and dirty.
    public mutating func didReceiveAPNsToken(_ token: Data) -> Payload? {
        apnsToken = token
        return beginSendIfNeeded()
    }

    /// ActivityKit delivered a Start-Token. Ignores an unchanged token; otherwise returns a payload to send
    /// immediately if signed in, idle, holding a Geräte-Token and dirty.
    public mutating func didReceiveStartToken(_ token: Data) -> Payload? {
        guard token != startToken else { return nil }
        startToken = token
        return beginSendIfNeeded()
    }

    /// An in-flight `POST /native/devices` finished. On success, records `payload` as acknowledged and returns a
    /// follow-up payload immediately if either token changed in flight; on failure, waits for the next signed-in load.
    public mutating func sendFinished(_ payload: Payload, ok: Bool) -> Payload? {
        inFlight = false
        guard ok else { return nil }
        acknowledged = payload
        return beginSendIfNeeded()
    }

    private mutating func beginSendIfNeeded() -> Payload? {
        guard signedIn, !inFlight, let apnsToken else { return nil }
        let payload = Payload(apnsToken: apnsToken, startToken: startToken)
        guard payload != acknowledged else { return nil }
        inFlight = true
        return payload
    }
}
