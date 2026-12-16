import ActivityKit
import DepotKit
import SwiftUI
import WidgetKit

/// The Limitnähe (docs/spec/limitnaehe.md): drawn from what the NAS pushes (Depot ADR 0025); the app never starts,
/// updates or ends one itself outside its Debug hook. Cyan and orange as the Positionen-Widget, never red or green,
/// and the words and the sign always carry the meaning too. A tap opens Portfolio. Every ticker, name and figure is
/// `.privacySensitive()` (Main Operator, 2026-12-14; provisional until the device test, docs/spec/limitnaehe.md).
struct LimitnaeheLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LimitnaeheAttributes.self) { context in
            LimitnaeheLockScreen(attributes: context.attributes, state: context.state, stale: context.isStale)
                .padding(16)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
                .widgetURL(PushTarget.portfolioLink)
        } dynamicIsland: { context in
            let tone = context.state.tone(stale: context.isStale)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Group {
                        if context.attributes.usesNameAsTicker {
                            // Missing ticker: leave only the time beside the cutout so the full name fits below.
                            Text(context.state.checkedTime())
                                .font(.system(size: 12).monospacedDigit())
                                .foregroundStyle(.secondary)
                                .privacySensitive()
                        } else {
                            LimitnaeheTicker(attributes: context.attributes, state: context.state)
                        }
                    }
                    .padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    // Short on purpose: the Island's top corners clip a long line (the full headline is below).
                    Text(context.state.distanceText).font(.system(size: 17, weight: .bold).monospacedDigit())
                        .foregroundStyle(tone.color).lineLimit(1).minimumScaleFactor(0.7)
                        .privacySensitive()
                        .padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        if context.attributes.usesNameAsTicker {
                            Text(context.attributes.ticker.trimmingCharacters(in: .whitespacesAndNewlines))
                                .font(.system(size: 17, weight: .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .fixedSize(horizontal: false, vertical: true)
                                .privacySensitive()
                        } else if let name = context.attributes.displayName {
                            LimitnaeheName(displayName: name, fullName: context.attributes.name)
                        }
                        LimitnaeheHeadline(state: context.state, stale: context.isStale)
                        LimitnaeheGauge(state: context.state, tone: tone)
                    }
                    .padding(.horizontal, 6)  // the Island's mask cuts glyphs at its rounded edges
                }
            } compactLeading: {
                Text(context.attributes.ticker).font(.system(size: 12, weight: .bold)).lineLimit(1).privacySensitive()
            } compactTrailing: {
                Text(context.state.compactText(stale: context.isStale)).font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundStyle(tone.color).lineLimit(1).minimumScaleFactor(0.85).privacySensitive()
            } minimal: {
                Text(context.attributes.ticker).font(.system(size: 10, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).privacySensitive()
            }
            .widgetURL(PushTarget.portfolioLink)
            .keylineTint(tone.color)
        }
    }
}

/// What a state says, in words: the headline, and the short text of the compact Island. Which one wins is the Kit's
/// `headline(stale:)`.
extension LimitnaeheAttributes.ContentState {
    func headlineText(stale: Bool) -> String {
        switch headline(stale: stale) {
        case .distance: String(localized: "limitnaehe.near", defaultValue: "\(distanceText) bis Limit")
        case .reached: String(localized: "limitnaehe.reached", defaultValue: "Limit erreicht")
        case .stale: String(localized: "limitnaehe.stale", defaultValue: "Kurs von \(checkedTime()), veraltet")
        case .orderGone: String(localized: "limitnaehe.orderGone", defaultValue: "Verkaufsorder nicht mehr offen")
        }
    }

    /// The compact Island's right side: the distance, or one word where it would say nothing true.
    func compactText(stale: Bool) -> String {
        switch headline(stale: stale) {
        case .distance: distanceText
        case .reached: String(localized: "limitnaehe.reached.compact", defaultValue: "erreicht")
        case .stale: String(localized: "limitnaehe.stale.compact", defaultValue: "veraltet")
        case .orderGone: String(localized: "limitnaehe.orderGone.compact", defaultValue: "beendet")
        }
    }
}

/// Lock Screen on iPhone and iPad: ticker, share name and time, the headline, Kurs and Limit, the bar from −2 % to the
/// limit. The expanded Island shows the same parts in its regions. No figure under 10 pt (Depot ADR 0015 rule 6).
struct LimitnaeheLockScreen: View {
    let attributes: LimitnaeheAttributes
    let state: LimitnaeheAttributes.ContentState
    let stale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    LimitnaeheTicker(attributes: attributes, state: state)
                    Spacer(minLength: 8)
                    LimitnaeheHeadline(state: state, stale: stale)
                }
                if let name = attributes.displayName {
                    LimitnaeheName(displayName: name, fullName: attributes.name)
                }
            }
            LimitnaeheGauge(state: state, tone: state.tone(stale: stale))
        }
        .environment(\.colorScheme, .dark)
    }
}

/// "AAPL 13:13": the ticker and when the NAS read the Kurs.
struct LimitnaeheTicker: View {
    let attributes: LimitnaeheAttributes
    let state: LimitnaeheAttributes.ContentState

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(attributes.ticker)
                .font(.system(size: 17, weight: .bold))
                .minimumScaleFactor(0.8)
            Text(state.checkedTime())
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(.secondary)
                .fixedSize()
        }
        .lineLimit(1)
        .privacySensitive()
    }
}

/// The share's name (truncated to 15 characters in DepotKit), lighter than the bold ticker.
struct LimitnaeheName: View {
    let displayName: String
    let fullName: String

    var body: some View {
        Text(displayName)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityLabel(fullName.trimmingCharacters(in: .whitespacesAndNewlines))
            .privacySensitive()
    }
}

/// „−0,4 % bis Limit“, „Limit erreicht“, „Kurs von 14:32, veraltet“ or „Verkaufsorder nicht mehr offen“, in the tone.
struct LimitnaeheHeadline: View {
    let state: LimitnaeheAttributes.ContentState
    let stale: Bool

    var body: some View {
        Text(state.headlineText(stale: stale))
            .font(.system(size: 15, weight: .bold).monospacedDigit())
            .foregroundStyle(state.tone(stale: stale).color)
            .multilineTextAlignment(.trailing)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .fixedSize(horizontal: false, vertical: true)
            .privacySensitive()
    }
}

/// Kurs and Limit, and the bar under them with its two ends named.
struct LimitnaeheGauge: View {
    let state: LimitnaeheAttributes.ContentState
    let tone: WidgetSummary.Tone

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                figure(String(localized: "limitnaehe.price", defaultValue: "Kurs"), state.priceText)
                Spacer(minLength: 8)
                figure(String(localized: "limitnaehe.limit", defaultValue: "Limit"), state.limitText)
            }
            LimitnaeheBar(fraction: state.barFraction, tone: tone)
            HStack {
                Text("\u{2212}2\u{00A0}%")
                Spacer()
                Text(String(localized: "limitnaehe.limit", defaultValue: "Limit"))
            }
            .font(.system(size: 11).monospacedDigit())
            .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .privacySensitive()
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
