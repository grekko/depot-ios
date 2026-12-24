import DepotKit
import Foundation
import Testing

@Suite("Device registration state machine (AB-9, AB-10, LN-7)")
struct DeviceRegistrationTests {
    let apnsA = Data([0xAA, 0x01])
    let apnsB = Data([0xBB, 0x02])
    let startA = Data([0x11, 0x22])
    let startB = Data([0x33, 0x44])

    /// Offline launch: iOS may call neither APNs callback, so every signed-in load registers again until a token arrives.
    @Test func offlineLaunchRegistersForAPNsOnEverySignedInLoadUntilTokenArrives() {
        var reg = DeviceRegistration()

        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .registerForAPNs)
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .registerForAPNs)

        // APNs succeeds: sends immediately, then stops once acknowledged; a duplicate token from a repeated
        // registration sends nothing.
        let payload = DeviceRegistration.Payload(apnsToken: apnsA)
        #expect(reg.didReceiveAPNsToken(apnsA) == payload)
        #expect(reg.didReceiveAPNsToken(apnsA) == nil)
        #expect(reg.sendFinished(payload, ok: true) == nil)
        #expect(reg.didReceiveAPNsToken(apnsA) == nil)
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .none)
    }

    /// The question outlived the app and "Allow" came on a preloaded tab: no page loads, so activation registers.
    /// After a normal "Allow" both paths run and still end in one send; activation never asks nor signs in.
    @Test func activationRegistersWhenAuthorizedWithoutTokenAndSendsOnce() {
        var reg = DeviceRegistration()

        #expect(reg.appBecameActive(authorizationStatus: .notDetermined) == .none)
        #expect(reg.appBecameActive(authorizationStatus: .other) == .none)
        #expect(reg.appBecameActive(authorizationStatus: .authorized) == .registerForAPNs)

        // Not signed in yet: the token waits, the activation did not mark the sign-in.
        #expect(reg.didReceiveAPNsToken(apnsA) == nil)
        let payload = DeviceRegistration.Payload(apnsToken: apnsA)
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .send(payload))
        #expect(reg.didReceiveAPNsToken(apnsA) == nil)
        #expect(reg.sendFinished(payload, ok: true) == nil)
        #expect(reg.appBecameActive(authorizationStatus: .authorized) == .none)
    }

    /// The fault: the question is answered after all pages have loaded. The request returns false while the status
    /// is still undecided; the app becomes active, reads `.authorized` and registers, and the token is sent with no
    /// further page load.
    @Test func lateAllowRegistersOnActivationWithoutAnotherPageLoad() {
        var reg = DeviceRegistration()

        #expect(reg.signedInPageLoaded(authorizationStatus: .notDetermined) == .askPermission)
        #expect(reg.permissionFinished(granted: false) == false)
        #expect(reg.appBecameActive(authorizationStatus: .authorized) == .registerForAPNs)
        #expect(reg.didReceiveAPNsToken(apnsA) == DeviceRegistration.Payload(apnsToken: apnsA))
    }

    /// Activation leaves the question's state alone: it neither asks nor blocks the page-load ask.
    @Test func activationDoesNotTouchThePermissionQuestion() {
        var reg = DeviceRegistration()

        #expect(reg.signedInPageLoaded(authorizationStatus: .notDetermined) == .askPermission)
        #expect(reg.appBecameActive(authorizationStatus: .notDetermined) == .none)
        #expect(reg.permissionFinished(granted: true) == true)
        #expect(reg.appBecameActive(authorizationStatus: .authorized) == .registerForAPNs)
        #expect(reg.didReceiveAPNsToken(apnsA) == DeviceRegistration.Payload(apnsToken: apnsA))
        #expect(reg.didReceiveAPNsToken(apnsA) == nil)
    }

    /// The permission prompt ends without a decision (requestAuthorization throws or returns false while the status
    /// stays notDetermined): the next signed-in load asks again.
    @Test func undecidedPermissionPromptAsksAgainOnNextSignedInLoad() {
        var reg = DeviceRegistration()

        #expect(reg.signedInPageLoaded(authorizationStatus: .notDetermined) == .askPermission)
        #expect(reg.permissionFinished(granted: false) == false)
        #expect(reg.signedInPageLoaded(authorizationStatus: .notDetermined) == .askPermission)
    }

    /// Notifications turned off after the Geräte-Token arrived: a failed send still retries on the next signed-in
    /// load, since the Start-Token needs no permission.
    @Test func failedSendRetriesWithNotificationsOff() {
        var reg = DeviceRegistration()
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .registerForAPNs)

        let payload = DeviceRegistration.Payload(apnsToken: apnsA)
        #expect(reg.didReceiveAPNsToken(apnsA) == payload)
        let withStart = DeviceRegistration.Payload(apnsToken: apnsA, startToken: startA)
        #expect(reg.didReceiveStartToken(startA) == nil)
        #expect(reg.sendFinished(payload, ok: false) == nil)

        #expect(reg.signedInPageLoaded(authorizationStatus: .other) == .send(withStart))
        #expect(reg.sendFinished(withStart, ok: true) == nil)
        #expect(reg.signedInPageLoaded(authorizationStatus: .other) == .none)
    }

    /// Notifications denied at first, then enabled in iOS Settings: registers with APNs on the next signed-in load.
    @Test func settingsOptInAfterDenialTriggersAPNsRegistration() {
        var reg = DeviceRegistration()

        // Fresh install, user taps Don't Allow.
        #expect(reg.signedInPageLoaded(authorizationStatus: .notDetermined) == .askPermission)
        #expect(reg.permissionFinished(granted: false) == false)

        // While denied, signed-in loads do nothing.
        #expect(reg.signedInPageLoaded(authorizationStatus: .other) == .none)
        #expect(reg.signedInPageLoaded(authorizationStatus: .other) == .none)

        // User enables notifications in iOS Settings: next signed-in load registers with APNs.
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .registerForAPNs)
        let payload = DeviceRegistration.Payload(apnsToken: apnsA)
        #expect(reg.didReceiveAPNsToken(apnsA) == payload)
        #expect(reg.sendFinished(payload, ok: true) == nil)
    }

    /// Tokens arriving before sign-in wait until the first signed-in page load and go out in one request.
    @Test func tokensBeforeSignInCoalesceIntoOneSendAfterSignIn() {
        var reg = DeviceRegistration()

        #expect(reg.didReceiveStartToken(startA) == nil)
        #expect(reg.didReceiveAPNsToken(apnsA) == nil)

        let expected = DeviceRegistration.Payload(apnsToken: apnsA, startToken: startA)
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .send(expected))
        #expect(reg.sendFinished(expected, ok: true) == nil)
    }

    /// A Start-Token arriving at launch before APNs answers waits for the Geräte-Token, then both go in one request.
    @Test func startTokenBeforeAPNsCoalescesWhenAPNsArrives() {
        var reg = DeviceRegistration()

        #expect(reg.didReceiveStartToken(startA) == nil)
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .registerForAPNs)
        #expect(reg.didReceiveStartToken(startA) == nil)

        let expected = DeviceRegistration.Payload(apnsToken: apnsA, startToken: startA)
        #expect(reg.didReceiveAPNsToken(apnsA) == expected)
        #expect(reg.sendFinished(expected, ok: true) == nil)
    }

    /// Overlapping signed-in loads from preloaded tabs or self-reloads send no duplicate while in flight or after ack.
    @Test func overlappingSignedInLoadsSendNoDuplicate() {
        var reg = DeviceRegistration()
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .registerForAPNs)

        let payload = DeviceRegistration.Payload(apnsToken: apnsA)
        #expect(reg.didReceiveAPNsToken(apnsA) == payload)

        // Charts, Losers, Status preload while request is in flight.
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .none)
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .none)
        #expect(reg.didReceiveAPNsToken(apnsA) == nil)

        // Once acknowledged, further reloads and duplicate tokens send nothing.
        #expect(reg.sendFinished(payload, ok: true) == nil)
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .none)
        #expect(reg.didReceiveAPNsToken(apnsA) == nil)
    }

    /// A Start-Token change during an in-flight request triggers one follow-up send after success, never overlapping.
    @Test func startTokenChangeInFlightSendsOneFollowUpAfterSuccess() {
        var reg = DeviceRegistration()
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .registerForAPNs)

        let first = DeviceRegistration.Payload(apnsToken: apnsA)
        #expect(reg.didReceiveAPNsToken(apnsA) == first)

        // Start-Token arrives and even rotates again while the first POST is still in flight.
        #expect(reg.didReceiveStartToken(startA) == nil)
        #expect(reg.didReceiveStartToken(startB) == nil)

        // First POST succeeds: immediately sends one follow-up carrying the newest Start-Token.
        let followUp = DeviceRegistration.Payload(apnsToken: apnsA, startToken: startB)
        #expect(reg.sendFinished(first, ok: true) == followUp)

        // Duplicate Start-Token while follow-up is in flight and after it finishes sends nothing.
        #expect(reg.didReceiveStartToken(startB) == nil)
        #expect(reg.sendFinished(followUp, ok: true) == nil)
        #expect(reg.didReceiveStartToken(startB) == nil)
    }

    /// An APNs token rotation during an in-flight request triggers one follow-up send after success.
    @Test func apnsTokenChangeInFlightSendsOneFollowUpAfterSuccess() {
        var reg = DeviceRegistration()
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .registerForAPNs)

        let first = DeviceRegistration.Payload(apnsToken: apnsA)
        #expect(reg.didReceiveAPNsToken(apnsA) == first)
        #expect(reg.didReceiveAPNsToken(apnsB) == nil)

        let followUp = DeviceRegistration.Payload(apnsToken: apnsB)
        #expect(reg.sendFinished(first, ok: true) == followUp)
        #expect(reg.sendFinished(followUp, ok: true) == nil)
    }

    /// A mid-flight token change followed by a failed send does not spin in a retry loop; it waits for the next load.
    @Test func tokenChangeInFlightWithFailureWaitsForNextSignedInLoad() {
        var reg = DeviceRegistration()
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .registerForAPNs)

        let first = DeviceRegistration.Payload(apnsToken: apnsA)
        #expect(reg.didReceiveAPNsToken(apnsA) == first)
        #expect(reg.didReceiveStartToken(startA) == nil)

        // Failed POST returns nil (no tight loop) and keeps acknowledged empty.
        #expect(reg.sendFinished(first, ok: false) == nil)

        // Unchanged Start-Token does not bypass the retry gate.
        #expect(reg.didReceiveStartToken(startA) == nil)

        // Next signed-in load sends the latest combined payload.
        let retry = DeviceRegistration.Payload(apnsToken: apnsA, startToken: startA)
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .send(retry))
        #expect(reg.sendFinished(retry, ok: true) == nil)
    }

    /// Overlapping signed-in loads while the permission alert is open never ask for permission twice.
    @Test func overlappingSignedInLoadsNeverAskPermissionTwice() {
        var reg = DeviceRegistration()

        #expect(reg.signedInPageLoaded(authorizationStatus: .notDetermined) == .askPermission)
        #expect(reg.signedInPageLoaded(authorizationStatus: .notDetermined) == .none)
        #expect(reg.signedInPageLoaded(authorizationStatus: .notDetermined) == .none)

        // User taps Allow: registers with APNs; a load before the token arrives registers again (duplicates absorbed).
        #expect(reg.permissionFinished(granted: true) == true)
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .registerForAPNs)

        let payload = DeviceRegistration.Payload(apnsToken: apnsA)
        #expect(reg.didReceiveAPNsToken(apnsA) == payload)
        #expect(reg.sendFinished(payload, ok: true) == nil)
    }

    /// A failed send (.needsLogin or network error) retries on the next signed-in page load, also for Start-Token updates.
    @Test func failedSendRetriesOnNextSignedInLoad() {
        var reg = DeviceRegistration()
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .registerForAPNs)

        let initial = DeviceRegistration.Payload(apnsToken: apnsA)
        #expect(reg.didReceiveAPNsToken(apnsA) == initial)
        #expect(reg.sendFinished(initial, ok: false) == nil)

        // Retries on next signed-in load and succeeds.
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .send(initial))
        #expect(reg.sendFinished(initial, ok: true) == nil)

        // Later Start-Token update fails, then retries on the next signed-in load.
        let withStart = DeviceRegistration.Payload(apnsToken: apnsA, startToken: startA)
        #expect(reg.didReceiveStartToken(startA) == withStart)
        #expect(reg.sendFinished(withStart, ok: false) == nil)
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .send(withStart))
        #expect(reg.sendFinished(withStart, ok: true) == nil)
        #expect(reg.signedInPageLoaded(authorizationStatus: .authorized) == .none)
    }
}
