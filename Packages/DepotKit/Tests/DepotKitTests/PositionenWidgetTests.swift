@testable import DepotKit
import Foundation
import Security
import Testing

/// docs/spec/payloads/widget.json, the same file bin/stub-server serves at /api/v1/widget.
func widgetFixture() throws -> Data {
    try Data(contentsOf: repo.appending(path: "docs/spec/payloads/widget.json"))
}

let nbsp = "\u{00A0}"
let minus = "\u{2212}"

@Suite("Positionen-Widget: payload and German formatting (PW-1, PW-4, PW-5)")
struct WidgetSummaryTests {
    let summary: WidgetSummary
    let berlin = TimeZone(identifier: "Europe/Berlin")!

    init() throws { summary = try WidgetSummary.decode(widgetFixture()) }

    @Test func decodesThePayloadWithNulls() throws {
        #expect(summary.live == true)
        #expect(summary.positions.count == 5)
        #expect(summary.positions[3].ticker == nil)
        #expect(summary.positions[3].price == nil)
        #expect(summary.positions[2].priceSource == "statement")
    }

    @Test func rowsShowValueResultAndPercentLikeThePortfolioTab() {
        let rows = summary.rows(limit: 3)
        #expect(rows.map(\.label) == ["SAP", "AAPL", "SAP"])

        #expect(rows[0].percent == "+10,3\(nbsp)%")
        #expect(rows[0].percentTone == .gain)
        #expect(rows[0].order == "2,0\(nbsp)%")
        #expect(rows[0].value == "8.046 €")
        #expect(rows[0].result == "+750 €")
        #expect(rows[0].resultTone == .gain)

        #expect(rows[1].percent == "\(minus)8,0\(nbsp)%")
        #expect(rows[1].percentTone == .loss)
        #expect(rows[1].order == nil)
        #expect(rows[1].value == "5.942 €")  // .50 rounds away from zero, as the Portfolio tab's Fmt does
        #expect(rows[1].result == "\(minus)518 €")
        #expect(rows[1].resultTone == .loss)
    }

    @Test func aDepotauszugPriceIsGreyNotGreen() {
        let row = summary.rows(limit: 3)[2]
        #expect(row.percent == "+33,2\(nbsp)%")
        #expect(row.percentTone == .stale)
        #expect(row.resultTone == .stale)
    }

    @Test func aMissingPriceShowsADashNeverZeroOrRed() {
        let row = summary.rows(limit: 5)[3]
        #expect(row.label == "iShares Core MSCI World")
        #expect(row.percent == "–")
        #expect(row.percentTone == .neutral)
        #expect(row.value == "–")
        #expect(row.result == nil)
    }

    @Test func zeroIsPlainWithoutASign() {
        let row = summary.rows(limit: 5)[4]
        #expect(row.percent == "0,0\(nbsp)%")
        #expect(row.percentTone == .neutral)
        #expect(row.result == "0 €")
        #expect(row.resultTone == .neutral)
        #expect(row.order == nil)
    }

    @Test func totalSumsTheShownResults() {
        #expect(summary.total(limit: 3) == .init(text: "+1.228 €", tone: .gain))
        #expect(summary.total(limit: 5) == .init(text: "+1.228 €", tone: .gain))  // no price: left out
    }

    @Test func noResultsMeansNoTotal() throws {
        let empty = try WidgetSummary.decode(Data(#"{"generated_at":null,"live":false,"positions":[]}"#.utf8))
        #expect(empty.rows(limit: 3).isEmpty)
        #expect(empty.total(limit: 3) == nil)
        #expect(empty.time(now: .now, in: berlin) == nil)
    }

    @Test func positionsWithoutAnISINAreDroppedAndTheLabelFallsBack() throws {
        let json = #"{"live":true,"positions":[{"isin":null,"ticker":"X"},{"isin":"DE1","ticker":null,"name":null,"depot":"comdirect"},{"isin":"DE1","depot":"comdirect"}]}"#
        let rows = try WidgetSummary.decode(Data(json.utf8)).rows(limit: 3)
        #expect(rows.map(\.label) == ["DE1", "DE1"])
    }

    /// The fixture's `generated_at` is 2026-11-10 17:04 in Berlin (PW-10).
    func at(_ iso: String) -> Date { try! Date(iso, strategy: .iso8601) }

    @Test func footerShowsOnlyTheTimeWhenTheAnswerIsFromToday() {
        #expect(summary.time(now: at("2026-11-10T21:00:00+01:00"), in: berlin) == "17:04")
    }

    @Test func footerAddsTheDateWhenTheAnswerIsFromAnEarlierDay() {
        #expect(summary.time(now: at("2026-11-11T08:00:00+01:00"), in: berlin) == "10.11. 17:04")
    }

    @Test func midnightStartsANewDay() throws {
        let late = try WidgetSummary.decode(Data(#"{"generated_at":"2026-11-10T23:59:00+01:00","live":true,"positions":[]}"#.utf8))
        #expect(late.time(now: at("2026-11-10T23:59:30+01:00"), in: berlin) == "23:59")
        #expect(late.time(now: at("2026-11-11T00:01:00+01:00"), in: berlin) == "10.11. 23:59")
    }

    @Test func theNextEntryIsAtTheNextLocalMidnight() {
        #expect(WidgetSummary.nextMidnight(after: at("2026-11-10T17:04:00+01:00"), in: berlin)
            == at("2026-11-11T00:00:00+01:00"))
        #expect(WidgetSummary.nextMidnight(after: at("2026-11-10T00:00:00+01:00"), in: berlin)
            == at("2026-11-11T00:00:00+01:00"))
    }

    @Test func theNextLocalMidnightKeepsTheDSTDaysTwentyFiveHours() {
        // 2026-10-25 in Berlin starts at 00:00 +02:00 and has 25 hours: +86 400 s would land at 23:00 +01:00.
        #expect(WidgetSummary.nextMidnight(after: at("2026-10-25T01:00:00+02:00"), in: berlin)
            == at("2026-10-26T00:00:00+01:00"))
    }

    @Test func theDayIsTheZonesDay() {
        // 17:04 Berlin is 16:04 UTC; 2026-11-11 00:30 Berlin is still 2026-11-10 in UTC.
        let now = at("2026-11-11T00:30:00+01:00")
        #expect(summary.time(now: now, in: berlin) == "10.11. 17:04")
        #expect(summary.time(now: now, in: TimeZone(identifier: "UTC")!) == "16:04")
    }
}

/// One Scalable position with a price, its figures as the server sends them.
func row(value: String = "1000.00", unrealized: String = "10.00", ratio: String = "0.0100", order: String? = nil) throws
    -> WidgetSummary.Row {
    let order = order.map { "\"\($0)\"" } ?? "null"
    let json = """
        {"positions":[{"isin":"X","ticker":"X","depot":"scalable","price":"1.00","price_source":"live",\
        "value":"\(value)","unrealized":"\(unrealized)","unrealized_ratio":"\(ratio)","sell_order_ratio":\(order)}]}
        """
    return try #require(WidgetSummary.decode(Data(json.utf8)).rows(limit: 1).first)
}

/// A payload with these positions (JSON objects).
func summary(_ positions: String...) throws -> WidgetSummary {
    try WidgetSummary.decode(Data(#"{"positions":["#.utf8) + Data(positions.joined(separator: ",").utf8) + Data("]}".utf8))
}

@Suite("Positionen-Widget: whole euros, percentages and the sell-order lock (PW-8, PW-9)")
struct WidgetFormatTests {
    @Test func eurosRoundOnceHalfAwayFromZero() throws {
        #expect(try row(value: "289.50").value == "290 €")
        #expect(try row(value: "197343.49").value == "197.343 €")
        #expect(try row(unrealized: "289.50").result == "+290 €")
        #expect(try row(unrealized: "-289.50").result == "\(minus)290 €")
    }

    @Test func eurosThatRoundToZeroArePlain() throws {
        for unrealized in ["-0.40", "0.49", "-0.49", "0.00"] {
            let shown = try row(unrealized: unrealized)
            #expect(shown.result == "0 €")
            #expect(shown.resultTone == .neutral)
        }
        #expect(try row(unrealized: "0.50").resultTone == .gain)
        #expect(try row(unrealized: "-0.50").resultTone == .loss)
    }

    @Test func unrealizedPercentKeepsOneDecimal() throws {
        #expect(try row(ratio: "0.0130").percent == "+1,3\(nbsp)%")
        #expect(try row(ratio: "0.01949").percent == "+1,9\(nbsp)%")  // rounded once, not 1,95 → 2,0
        #expect(try row(ratio: "0.00049").percent == "0,0\(nbsp)%")
        #expect(try row(ratio: "0.0005").percent == "+0,1\(nbsp)%")
        let zero = try row(ratio: "-0.0004")
        #expect(zero.percent == "0,0\(nbsp)%")
        #expect(zero.percentTone == .neutral)
        #expect(try row(ratio: "-0.0005").percent == "\(minus)0,1\(nbsp)%")
    }

    @Test func orderPercentAlwaysHasOneDecimalAndNeverAPlus() throws {
        let cases = [("0.0201", "2,0"), ("0.0230", "2,3"), ("0.0196", "2,0"), ("0.01949", "1,9"), ("-0.0300", "\(minus)3,0"),
                     ("-0.0004", "0,0"), ("0.0000", "0,0"), ("-0.1530", "\(minus)15,3"), ("0.1250", "12,5"),
                     ("12.3456", "1.234,6")]
        for (ratio, shown) in cases {
            #expect(try row(order: ratio).order == "\(shown)\(nbsp)%", "\(ratio)")
        }
    }

    @Test func aPercentThatRoundsToZeroIsPlain() throws {
        #expect(try row(ratio: "0.00049").percentTone == .neutral)
    }

    @Test func totalAtZeroIsPlainAndBelowZeroALoss() throws {
        #expect(try summary(#"{"isin":"X","price":"1.00","unrealized":"-0.40","unrealized_ratio":"-0.0004"}"#).total(limit: 3)
                == .init(text: "0 €", tone: .neutral))
        #expect(try summary(#"{"isin":"X","price":"1.00","unrealized":"-10.00"}"#, #"{"isin":"Y","price":"1.00","unrealized":"4.00"}"#)
                .total(limit: 3) == .init(text: "\(minus)6 €", tone: .loss))
    }

    @Test func aPayloadWithoutTheOrderKeyHasNoLock() throws {
        let shown = try #require(summary(#"{"isin":"X","price":"1.00","unrealized_ratio":"0.0130"}"#).rows(limit: 1).first)
        #expect(shown.percent == "+1,3\(nbsp)%")
        #expect(shown.order == nil)
    }

    @Test func aDepotauszugRowKeepsItsLock() throws {
        let shown = try #require(summary(
            #"{"isin":"X","price":"1.00","price_source":"statement","unrealized_ratio":"1.2234","sell_order_ratio":"1.0201"}"#)
            .rows(limit: 1).first)
        #expect(shown.percentTone == .stale)
        #expect(shown.order == "102,0\(nbsp)%")
    }

    @Test func aRowWithoutAPriceStillShowsItsLock() throws {
        let shown = try #require(summary(#"{"isin":"X","price":null,"sell_order_ratio":"0.0230"}"#).rows(limit: 1).first)
        #expect(shown.percent == "–")
        #expect(shown.order == "2,3\(nbsp)%")
    }

    @Test func theLockHasNoSlash() throws {
        let shown = try row(ratio: "0.0130", order: "0.0200")
        #expect(shown.percent == "+1,3\(nbsp)%")
        #expect(shown.order == "2,0\(nbsp)%")
        #expect(try row(ratio: "0.0130").order == nil)
    }
}

@Suite("Positionen-Widget: request and answer (PW-2, PW-3)")
struct WidgetAPITests {
    let api = WidgetAPI(base: base)
    let json = "application/json; charset=utf-8"
    let widget = URL(string: "https://depot.grekko.de/api/v1/widget")!

    @Test func sendsTheWidgetTokenAsBearerToken() throws {
        let request = try #require(api.request(" stub\n"))
        #expect(request.url?.absoluteString == "https://depot.grekko.de/api/v1/widget")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer stub")
        #expect(request.value(forHTTPHeaderField: "CF-Access-Client-Id") == nil)
        #expect(request.timeoutInterval <= 15)
    }

    @Test func noTokenNoRequest() {
        #expect(api.request(nil) == nil)
        #expect(api.request(" \n") == nil)
    }

    @Test func aJSONAnswerIsNewData() throws {
        guard case .summary(let summary) = api.outcome(data: try widgetFixture(), response: response(200, url: widget, type: json)) else {
            Issue.record("200 should decode"); return
        }
        #expect(summary.positions.count == 5)
    }

    /// 401 is the wrong or unset token; 403 and 3xx the host still behind Access (WA-7).
    @Test(arguments: [401, 403, 301, 302, 307])
    func accessIsMissing(status: Int) {
        #expect(api.outcome(data: Data(), response: response(status, url: widget)) == .needsAccess)
    }

    @Test func everythingElseKeepsTheLastAnswer() throws {
        #expect(api.outcome(data: Data(), response: response(429, url: widget)) == .keepLast)
        #expect(api.outcome(data: Data(), response: response(502, url: widget)) == .keepLast)
        #expect(api.outcome(data: nil, response: nil) == .keepLast)
        // The fixture under a 200 that isn't JSON (an error page in front of the Depot): the Content-Type check alone.
        let fixture = try widgetFixture()
        #expect(api.outcome(data: fixture, response: response(200, url: widget, type: "text/html")) == .keepLast)
        #expect(api.outcome(data: fixture, response: response(200, url: widget, type: nil)) == .keepLast)
        // Another host answering.
        let other = URL(string: "https://grekko.cloudflareaccess.com/")!
        #expect(api.outcome(data: fixture, response: response(200, url: other, type: json)) == .keepLast)
        #expect(api.outcome(data: Data("{}".utf8), response: response(200, url: widget, type: json)) == .keepLast)
    }
}

@Suite("Widget access: the pasted token and its Keychain item (WA-2, WA-3, WA-5)")
struct WidgetAccessTests {
    @Test func oneLineIsTheToken() {
        #expect(WidgetAccess.parse("  abc \n") == "abc")
        #expect(WidgetAccess.parse("\n abc\r\n\n") == "abc")
    }

    @Test(arguments: [nil, "", " \n ", "a\nb", "a\n\nb\n"] as [String?])
    func anythingElseIsNothing(text: String?) {
        #expect(WidgetAccess.parse(text) == nil)
    }

    @Test func theItemIsOneGenericPasswordInTheSharedGroup() {
        let keychain = Keychain(accessGroup: "G42DG8HWAK.de.grekko.depot-ios.shared")
        let add = keychain.addQuery(.apiToken, "s")
        #expect(add[kSecClass as String] as? String == kSecClassGenericPassword as String)
        #expect(add[kSecAttrService as String] as? String == "de.grekko.depot-ios.widget")
        #expect(add[kSecAttrAccount as String] as? String == "api-token")
        #expect(add[kSecAttrAccessGroup as String] as? String == "G42DG8HWAK.de.grekko.depot-ios.shared")
        #expect(add[kSecAttrAccessible as String] as? String == kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String)
        #expect(add[kSecValueData as String] as? Data == Data("s".utf8))
        #expect(keychain.readQuery(.apiToken)[kSecReturnData as String] as? Bool == true)
        #expect(keychain.readQuery(.apiToken)[kSecValueData as String] == nil)
    }
}

@Suite("Widget access: the app's link (WA-1)")
struct AppLinkTests {
    @Test func theWidgetsAccessLink() {
        #expect(AppLink.widgetAccess.absoluteString == "depot-ios://widget-access")
        #expect(AppLink.isWidgetAccess(AppLink.widgetAccess))
        #expect(AppLink.isWidgetAccess(URL(string: "depot-ios://widget-access/")!))
    }

    @Test(arguments: ["depot-ios://portfolio", "depot-ios://widget-access/x", "depot-ios://widget-access?a=1", "https://depot.grekko.de/widget-access", "other://widget-access"])
    func anyOtherLinkIsNotIt(link: String) {
        #expect(!AppLink.isWidgetAccess(URL(string: link)!))
    }
}
