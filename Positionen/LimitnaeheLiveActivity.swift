import ActivityKit
import DepotKit
import SwiftUI
import WidgetKit

/// The Limitnähe (docs/spec/limitnaehe.md): drawn from what the NAS pushes (Depot ADR 0025); the app never starts,
/// updates or ends one itself outside its Debug hook. Cyan and orange as the Positionen-Widget, never red or green,
/// and the words and the sign always carry the meaning too. A tap opens Portfolio.
struct LimitnaeheLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LimitnaeheAttributes.self) { context in
            LimitnaeheLockScreen(attributes: context.attributes, state: context.state, stale: context.isStale)
                .padding(16)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
                .widgetURL(PushTarget.portfolioLink)
        } dynamicIsland: { context in
            let view = LimitnaeheView(state: context.state, stale: context.isStale)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    LimitnaeheLockScreen(attributes: context.attributes, state: context.state, stale: context.isStale)
                }
            } compactLeading: {
                Text(context.attributes.ticker).font(.system(size: 12, weight: .bold)).lineLimit(1)
            } compactTrailing: {
                Text(view.compact).font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundStyle(view.tone.color).lineLimit(1).minimumScaleFactor(0.85)
            } minimal: {
                Text(context.attributes.ticker).font(.system(size: 10, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .widgetURL(PushTarget.portfolioLink)
            .keylineTint(view.tone.color)
        }
    }
}

/// What a state says, in words: the headline, and the short text of the compact Island.
struct LimitnaeheView {
    let state: LimitnaeheAttributes.ContentState
    let stale: Bool

    /// Stale grey beats everything: a Kurs that old is no longer news. An ended activity is grey too.
    var tone: WidgetSummary.Tone { stale ? .stale : state.tone }

    var headline: String {
        let time = state.checkedTime()
        if stale && state.state != .orderGone {
            return String(localized: "limitnaehe.stale", defaultValue: "Kurs von \(time), veraltet")
        }
        switch state.state {
        case .near: return String(localized: "limitnaehe.near", defaultValue: "\(state.distanceText) bis Limit")
        case .reached: return String(localized: "limitnaehe.reached", defaultValue: "Limit erreicht")
        case .orderGone: return String(localized: "limitnaehe.orderGone", defaultValue: "Verkaufsorder nicht mehr offen")
        }
    }

    /// The compact Island's right side: the distance, or one word where it would say nothing true.
    var compact: String {
        if stale && state.state != .orderGone { return String(localized: "limitnaehe.stale.compact", defaultValue: "veraltet") }
        switch state.state {
        case .near: return state.distanceText
        case .reached: return String(localized: "limitnaehe.reached.compact", defaultValue: "erreicht")
        case .orderGone: return String(localized: "limitnaehe.orderGone.compact", defaultValue: "beendet")
        }
    }
}

/// Lock Screen on iPhone and iPad, and the expanded Island's content: ticker, headline, Kurs and Limit, the bar from
/// −2 % to the limit, the time of the Kurs. No figure under 10 pt (Depot ADR 0015 rule 6).
struct LimitnaeheLockScreen: View {
    let attributes: LimitnaeheAttributes
    let state: LimitnaeheAttributes.ContentState
    let stale: Bool

    var body: some View {
        let view = LimitnaeheView(state: state, stale: stale)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(attributes.ticker).font(.system(size: 17, weight: .bold))
                Spacer(minLength: 8)
                Text(view.headline)
                    .font(.system(size: 15, weight: .bold).monospacedDigit())
                    .foregroundStyle(view.tone.color)
                    .multilineTextAlignment(.trailing)
                    .minimumScaleFactor(0.8)
            }
            HStack {
                figure(String(localized: "limitnaehe.price", defaultValue: "Kurs"), state.priceText)
                Spacer(minLength: 8)
                figure(String(localized: "limitnaehe.limit", defaultValue: "Limit"), state.limitText)
            }
            LimitnaeheBar(fraction: state.barFraction, tone: view.tone)
            HStack {
                Text("\u{2212}2\u{00A0}%")
                Spacer()
                Text(String(localized: "limitnaehe.limit", defaultValue: "Limit"))
                if stale || state.state == .orderGone {
                    Spacer()
                }
                Text(state.checkedTime())
            }
            .font(.system(size: 11).monospacedDigit())
            .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .environment(\.colorScheme, .dark)
    }

    private func figure(_ label: String, _ value: String) -> some View {
        HStack(spacing: 6) {
            Text(label).font(.system(size: 12)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 15, weight: .semibold).monospacedDigit())
        }
    }
}

/// A track from −2 % to the limit, filled to where the Kurs is. A tick marks the limit's end.
struct LimitnaeheBar: View {
    let fraction: Double
    let tone: WidgetSummary.Tone

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.18))
                Capsule().fill(tone.color).frame(width: max(proxy.size.height, proxy.size.width * fraction))
            }
        }
        .frame(height: 8)
        .accessibilityElement()
        .accessibilityValue("\(Int((fraction * 100).rounded())) %")
    }
}
