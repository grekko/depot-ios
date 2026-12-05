#if DEBUG
import ActivityKit
import DepotKit
import Foundation

// Debug-only (excluded from Release by EXCLUDED_SOURCE_FILE_NAMES "Debug*.swift"). Read from UserDefaults, so
// `defaults write` survives a launch from a notification, which drops launch arguments.
extension AppConfig {
    /// `baseURL http://localhost:<port>`: the stub server instead of depot.grekko.de.
    static var debugBase: URL? { UserDefaults.standard.string(forKey: "baseURL").flatMap(URL.init(string:)) }

    /// The stub plays Cloudflare Access on 127.0.0.1 at the same port (`bin/stub-server`).
    static var debugAccess: URL? {
        guard let base = debugBase, base.host() == "localhost" else { return nil }
        return URL(string: "http://127.0.0.1:\(base.port ?? 80)")
    }
}

/// The simulator can't be relied on to tap a banner in time, so a check opens an App-Mitteilung's target the way a tap
/// does: `xcrun simctl spawn <udid> defaults write de.grekko.depot-ios debugOpenPath /`, then
/// `xcrun simctl spawn <udid> notifyutil -p de.grekko.depot-ios.debug-open`.
enum DebugOpen {
    static func observe() {
        // The Release gate's sentinel (bin/release-gate-list.txt): an archive is stripped, so this text guards it.
        log.notice("Debug hooks active: baseURL and debug-open")
        DebugLimitnaehe.observe()
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), nil, { _, _, _, _, _ in
            Task { @MainActor in
                let path = UserDefaults.standard.string(forKey: "debugOpenPath")
                AppRouter.shared.open(PushTarget(userInfo: ["path": path as Any]))
            }
        }, "de.grekko.depot-ios.debug-open" as CFString, nil, .deliverImmediately)
    }
}

/// The only place the app starts a Limitnähe itself (spec LN-8): the simulator can't receive a Live Activity push
/// (G-PUSH-1), so a check starts one locally, as the NAS's would arrive. `xcrun simctl spawn <udid> defaults write
/// de.grekko.depot-ios debugLimitnaehe near` (`near`, `reached`, `stale`, `order_gone`, `order_gone_live`), then
/// `xcrun simctl spawn <udid> notifyutil -p de.grekko.depot-ios.debug-limitnaehe` with the app in the foreground.
/// It replaces any Limitnähe already running. `order_gone` is an end, so the Island drops it and the Lock Screen keeps it.
enum DebugLimitnaehe {
    static func observe() {
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), nil, { _, _, _, _, _ in
            Task { @MainActor in await DebugLimitnaehe.start(UserDefaults.standard.string(forKey: "debugLimitnaehe") ?? "near") }
        }, "de.grekko.depot-ios.debug-limitnaehe" as CFString, nil, .deliverImmediately)
    }

    @MainActor
    static func start(_ kind: String) async {
        log.notice("Limitnähe hook: \(kind, privacy: .public)")
        for old in Activity<LimitnaeheAttributes>.activities { await old.end(nil, dismissalPolicy: .immediate) }
        let now = Int(Date.now.timeIntervalSince1970)
        func state(_ state: LimitnaeheAttributes.ContentState.State, _ price: String, _ distance: String) -> LimitnaeheAttributes.ContentState {
            .init(state: state, price: price, limit: "325.50", distance: distance, checkedAt: now - 120)
        }
        let near = state(.near, "322.90", "-0.0080")
        let first: LimitnaeheAttributes.ContentState = switch kind {
        case "reached": state(.reached, "325.60", "0.0003")
        // Production never shows `order_gone` in the Island (an end leaves it at once): this draws it live, to see the layout.
        case "order_gone_live": state(.orderGone, "322.90", "-0.0080")
        default: near
        }
        let staleDate = Date.now.addingTimeInterval(300)
        do {
            let ticker = UserDefaults.standard.string(forKey: "debugLimitnaeheTicker") ?? "AAPL"
            let name = UserDefaults.standard.string(forKey: "debugLimitnaeheName") ?? "Apple"
            let attributes = LimitnaeheAttributes(isin: "US0378331005", ticker: ticker, name: name)
            let activity = try Activity.request(attributes: attributes, content: .init(state: first, staleDate: staleDate), pushType: nil)
            log.notice("Limitnähe started locally: \(kind, privacy: .public)")
            if kind == "stale" {
                // As when the NAS stopped sending more than 5 minutes ago: an update whose stale date is already past.
                try? await Task.sleep(for: .seconds(1))
                await activity.update(.init(state: first, staleDate: .now.addingTimeInterval(-60)))
            }
            if kind == "order_gone" {
                await activity.end(.init(state: state(.orderGone, "322.90", "-0.0080"), staleDate: nil), dismissalPolicy: .default)
            }
        } catch {
            log.error("Limitnähe not started: \(error.localizedDescription, privacy: .public)")
        }
    }
}
#endif
