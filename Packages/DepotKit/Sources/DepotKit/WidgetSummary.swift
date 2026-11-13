import Foundation

/// The payload of the Depot's Widget-API, `GET /api/v1/widget` (Depot ADR 0003): its top positions by value, money
/// and prices as plain decimal strings, `null` when unknown. Formatting follows the Depot's Portfolio tab
/// (its `Fmt`), so the two show the same text.
public struct WidgetSummary: Decodable, Equatable, Sendable {
    public let generatedAt: Date?
    public let live: Bool?
    public let positions: [Position]

    public struct Position: Decodable, Equatable, Sendable {
        public let isin, ticker, name, depot: String?
        public let buyPrice, price, priceSource, value, cost, unrealized, unrealizedRatio: String?
        /// A Scalable position's open limit sell order: its limit × shares against the Einstand (Depot ADR 0011).
        public let sellOrderRatio: String?
    }

    public static func decode(_ data: Data) throws -> WidgetSummary {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(WidgetSummary.self, from: data)
    }

    /// How a figure is coloured: green, red, grey for a Depotauszug price (not a live quote), or plain.
    public enum Tone: Sendable { case gain, loss, stale, neutral }

    public struct Row: Equatable, Sendable {
        public let label: String
        /// "SC" or "ING", only when the same label shows twice (one security held in both depots).
        public let hint: String?
        public let percent: String
        public let percentTone: Tone
        /// The sell-order lock after the percent, "/ 2 % 🔒" (no-break spaces: it wraps as one piece); nil without one.
        public let order: String?
        public let value: String
        /// Value − cost in whole euros; nil without a price.
        public let result: String?
        public let resultTone: Tone
    }

    public struct Total: Equatable, Sendable {
        public let text: String
        public let tone: Tone
        public init(text: String, tone: Tone) { self.text = text; self.tone = tone }
    }

    /// The first `limit` positions, most valuable first (the server's order).
    public func rows(limit: Int) -> [Row] {
        let shown = shown(limit)
        let labels = shown.map(\.label)
        return shown.map { position in
            let hasPrice = position.price.decimal != nil
            let ratio = hasPrice ? position.unrealizedRatio.decimal : nil
            let result = hasPrice ? position.unrealized.decimal : nil
            return Row(
                label: position.label,
                hint: labels.filter { $0 == position.label }.count > 1 ? position.depotHint : nil,
                percent: ratio.map(Format.percent) ?? Format.missing,
                percentTone: ratio.map { position.tone(of: Format.rounded($0 * 100, digits: 1)) } ?? .neutral,
                order: position.sellOrderRatio.decimal.map { "/\(Format.nbsp)\(Format.orderPercent($0))\(Format.nbsp)🔒" },
                value: position.value.decimal.map { "\(Format.number($0, digits: 0)) €" } ?? Format.missing,
                result: result.map(Format.signedEuro),
                resultTone: result.map { position.tone(of: Format.rounded($0, digits: 0)) } ?? .neutral)
        }
    }

    /// The results of the shown positions that have one, summed; nil when none has.
    public func total(limit: Int) -> Total? {
        let results = shown(limit).compactMap { $0.price.decimal == nil ? nil : $0.unrealized.decimal }
        guard !results.isEmpty else { return nil }
        let sum = results.reduce(0, +)
        return Total(text: Format.signedEuro(sum), tone: Format.tone(of: Format.rounded(sum, digits: 0)))
    }

    /// When the Depot answered, "17:04".
    public func time(in zone: TimeZone = .current) -> String? {
        guard let generatedAt else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Format.de
        formatter.timeZone = zone
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: generatedAt)
    }

    private func shown(_ limit: Int) -> [Position] {
        Array(positions.filter { $0.isin?.isEmpty == false }.prefix(limit))
    }
}

extension WidgetSummary.Position {
    var label: String { [ticker, name, isin].compactMap { $0 }.first { !$0.isEmpty } ?? "" }

    var depotHint: String? {
        switch depot {
        case "ing": "ING"
        case "scalable": "SC"
        default: depot?.uppercased()
        }
    }

    /// The tone of a figure as shown (already rounded): grey for a Depotauszug price.
    func tone(of shown: Decimal) -> WidgetSummary.Tone {
        priceSource == "statement" ? .stale : Format.tone(of: shown)
    }
}

/// German number formatting as the Depot's Portfolio tab (its `Fmt`): rounded once, half away from zero; sign and
/// colour follow the rounded figure, so nothing shows "+0" or "−0"; a real minus sign; "—" for a missing value.
enum Format {
    static let de = Locale(identifier: "de_DE")
    static let missing = "—"
    static let minus = "\u{2212}"
    static let nbsp = "\u{00A0}"

    static func rounded(_ value: Decimal, digits: Int) -> Decimal {
        var value = value, result = Decimal()
        NSDecimalRound(&result, &value, digits, .plain)  // .plain is half away from zero
        return result
    }

    static func number(_ value: Decimal, digits: Int) -> String {
        rounded(value, digits: digits).magnitude.formatted(.number.precision(.fractionLength(digits)).locale(de))
    }

    static func tone(of shown: Decimal) -> WidgetSummary.Tone { shown > 0 ? .gain : shown < 0 ? .loss : .neutral }

    /// "+", "−", or nothing when the shown figure is 0.
    static func sign(of value: Decimal, digits: Int) -> String {
        let shown = rounded(value, digits: digits)
        return shown > 0 ? "+" : shown < 0 ? minus : ""
    }

    /// "+10,3 %", "−8,0 %", "0,0 %".
    static func percent(_ ratio: Decimal) -> String {
        "\(sign(of: ratio * 100, digits: 1))\(number(ratio * 100, digits: 1))\(nbsp)%"
    }

    /// A sell order's ratio: no plus sign, a trailing ",0" dropped: "2 %", "2,3 %", "−3 %".
    static func orderPercent(_ ratio: Decimal) -> String {
        let sign = sign(of: ratio * 100, digits: 1) == minus ? minus : ""
        let digits = number(ratio * 100, digits: 1)
        return "\(sign)\(digits.hasSuffix(",0") ? String(digits.dropLast(2)) : digits)\(nbsp)%"
    }

    /// "+750 €", "−518 €", "0 €".
    static func signedEuro(_ value: Decimal) -> String {
        "\(sign(of: value, digits: 0))\(number(value, digits: 0)) €"
    }
}

extension Optional<String> {
    /// The server's plain decimal string ("182.40", "-0.0801"); nil when null, empty or not a number.
    var decimal: Decimal? {
        guard let self, !self.isEmpty else { return nil }
        return Decimal(string: self, locale: Locale(identifier: "en_US_POSIX"))
    }
}
