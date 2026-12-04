import Foundation
#if canImport(ActivityKit) && os(iOS)
import ActivityKit
#endif

/// The Limitnähe Live Activity's data, exactly as the Depot's push contract (Depot ADR 0025). The type name is part of
/// it (`attributes-type`), and ActivityKit decodes a push with a plain `JSONDecoder`, so a renamed field shows nothing
/// on a build that doesn't know it. Shared by the app (its Debug hook, the Start-Token) and `Positionen` (the views).
public struct LimitnaeheAttributes: Codable, Hashable, Sendable {
    public var isin: String
    public var ticker: String
    public var name: String

    public init(isin: String, ticker: String, name: String) {
        self.isin = isin
        self.ticker = ticker
        self.name = name
    }

    public struct ContentState: Codable, Hashable, Sendable {
        public enum State: String, Codable, Hashable, Sendable {
            case near, reached
            /// Only on an end: the Verkaufsorder is gone or the position earmarked. „Veraltet“ is no state: the system
            /// marks an activity stale.
            case orderGone = "order_gone"
        }

        public var state: State
        /// Plain decimal strings, as the Widget-API's; `distance` is a ratio `(Kurs − Limit) ÷ Limit` the app formats and
        /// never recomputes.
        public var price: String
        public var limit: String
        public var distance: String
        /// Unix seconds: when the NAS read the Kurs (Tradegate's quote carries no time).
        public var checkedAt: Int

        public init(state: State, price: String, limit: String, distance: String, checkedAt: Int) {
            self.state = state
            self.price = price
            self.limit = limit
            self.distance = distance
            self.checkedAt = checkedAt
        }

        enum CodingKeys: String, CodingKey {
            case state, price, limit, distance
            case checkedAt = "checked_at"
        }
    }
}

#if canImport(ActivityKit) && os(iOS)
extension LimitnaeheAttributes: ActivityAttributes {}
#endif

// MARK: Text (Depot ADR 0015, as the Positionen-Widget)

extension LimitnaeheAttributes {
    /// Whether Depot sent the share's name as `ticker` too because it knows no ticker.
    public var usesNameAsTicker: Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTicker = ticker.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmedName.isEmpty && trimmedName == trimmedTicker
    }

    /// The share's name for the Live Activity, truncated to 15 characters with „…“, or `nil` when empty or identical
    /// to `ticker` (Depot sends the name as `ticker` when it knows no ticker).
    public var displayName: String? {
        let maxLength = 15
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !usesNameAsTicker else { return nil }
        guard trimmedName.count > maxLength else { return trimmedName }
        var prefix = trimmedName.prefix(maxLength)
        while prefix.last?.isWhitespace == true { prefix = prefix.dropLast() }
        return "\(prefix)…"
    }
}

extension LimitnaeheAttributes.ContentState {
    /// Where the bar starts: 2 % below the limit, where the NAS ends the activity.
    static let barStart: Decimal = -0.02

    /// "−0,4 %", "+0,4 %", "0,0 %"; the en dash when the figure is not a number (ADR 0015 rule 7).
    public var distanceText: String { Optional(distance).decimal.map(Format.percent) ?? Format.missing }

    /// "324,30 €": a Kurs next to its limit needs the cents, which the summaries' whole euros would hide.
    public var priceText: String { Self.euro(price) }
    public var limitText: String { Self.euro(limit) }

    /// How far the Kurs has come from −2 % to the limit: 0 to 1, clamped. 0 when `distance` is not a number.
    public var barFraction: Double {
        guard let ratio = Optional(distance).decimal else { return 0 }
        let fraction = (ratio - Self.barStart) / -Self.barStart
        return min(max(NSDecimalNumber(decimal: fraction).doubleValue, 0), 1)
    }

    /// What the headline and the compact Island say (spec LN-2 to LN-5); `Positionen` puts it in words.
    public enum Headline: Hashable, Sendable { case distance, reached, stale, orderGone }

    /// Stale beats near and reached: a Kurs that old is no longer news. It never hides that the order is gone.
    public func headline(stale: Bool) -> Headline {
        switch state {
        case .orderGone: .orderGone
        case _ where stale: .stale
        case .near: .distance
        case .reached: .reached
        }
    }

    /// Cyan reached, orange near, grey when stale or the order is gone; the words and the sign say it too.
    public func tone(stale: Bool) -> WidgetSummary.Tone {
        if stale { return .stale }
        switch state {
        case .near: return .loss
        case .reached: return .gain
        case .orderGone: return .stale
        }
    }

    /// "14:32", in `zone`: an activity never lives past one Handelstag.
    public func checkedTime(in zone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Format.de
        formatter.timeZone = zone
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: Date(timeIntervalSince1970: TimeInterval(checkedAt)))
    }

    private static func euro(_ value: String) -> String {
        Optional(value).decimal.map { "\(Format.number($0, digits: 2))\(Format.nbsp)€" } ?? Format.missing
    }
}
