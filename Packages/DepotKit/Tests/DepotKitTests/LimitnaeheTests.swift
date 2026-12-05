import DepotKit
import Foundation
import Testing

/// docs/spec/payloads/limitnaehe-*.json: the push bodies of Depot ADR 0025, verbatim.
func limitnaehePush(_ name: String) throws -> [String: Any] {
    let url = repo.appending(path: "docs/spec/payloads/limitnaehe-\(name).json")
    let body = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
    return body["aps"] as! [String: Any]
}

/// ActivityKit decodes a push's `attributes` and `content-state` with a plain JSONDecoder: no snake_case conversion.
func decode<T: Decodable>(_ type: T.Type, _ value: Any) throws -> T {
    try JSONDecoder().decode(T.self, from: JSONSerialization.data(withJSONObject: value))
}

@Suite("Limitnähe: the contract of Depot ADR 0025 (LN-1)")
struct LimitnaeheContractTests {
    @Test func theStartPushDecodes() throws {
        let aps = try limitnaehePush("start")
        #expect(aps["attributes-type"] as? String == "LimitnaeheAttributes")
        let attributes = try decode(LimitnaeheAttributes.self, aps["attributes"]!)
        #expect(attributes == LimitnaeheAttributes(isin: "US0378331005", ticker: "AAPL", name: "Apple"))
        let state = try decode(LimitnaeheAttributes.ContentState.self, aps["content-state"]!)
        #expect(state == .init(state: .near, price: "324.30", limit: "325.50", distance: "-0.0037", checkedAt: 1796300000))
    }

    @Test func theUpdateAndTheEndDecode() throws {
        let update = try decode(LimitnaeheAttributes.ContentState.self, try limitnaehePush("update")["content-state"]!)
        #expect(update.state == .reached)
        let end = try decode(LimitnaeheAttributes.ContentState.self, try limitnaehePush("end")["content-state"]!)
        #expect(end.state == .orderGone)
        #expect(end.checkedAt == 1796303600)
    }

    @Test func aStateEncodesAsTheNASSendsIt() throws {
        let state = LimitnaeheAttributes.ContentState(state: .orderGone, price: "1", limit: "2", distance: "0", checkedAt: 5)
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as! [String: Any]
        #expect(json["state"] as? String == "order_gone")
        #expect(json["checked_at"] as? Int == 5)
    }
}

@Suite("Limitnähe: what the Lock Screen and the Island show (LN-2, LN-3, LN-4)")
struct LimitnaeheTextTests {
    let berlin = TimeZone(identifier: "Europe/Berlin")!
    func state(_ state: LimitnaeheAttributes.ContentState.State = .near, price: String = "324.30", limit: String = "325.50",
               distance: String = "-0.0037", checkedAt: Int = 1796300000) -> LimitnaeheAttributes.ContentState {
        .init(state: state, price: price, limit: limit, distance: distance, checkedAt: checkedAt)
    }

    @Test func figuresReadLikeTheStartPushsAlert() {
        let s = state()
        #expect(s.distanceText == "\(minus)0,4\(nbsp)%")  // the alert: „AAPL −0,4 % bis Limit (325,50 €)“
        #expect(s.priceText == "324,30\(nbsp)€")
        #expect(s.limitText == "325,50\(nbsp)€")
    }

    @Test func aDistancePastTheLimitKeepsItsPlus() {
        #expect(state(.reached, distance: "0.0003").distanceText == "0,0\(nbsp)%")  // rounded once: nothing shows "+0"
        #expect(state(.reached, distance: "0.0042").distanceText == "+0,4\(nbsp)%")
    }

    @Test func aFigureThatIsNotANumberShowsTheDash() {
        let s = state(price: "", limit: "x", distance: "")
        #expect(s.priceText == "–")
        #expect(s.limitText == "–")
        #expect(s.distanceText == "–")
        #expect(s.barFraction == 0)
    }

    @Test func theBarRunsFromMinusTwoPercentToTheLimit() {
        #expect(state(distance: "-0.02").barFraction == 0)
        #expect(state(distance: "-0.03").barFraction == 0)
        #expect(abs(state(distance: "-0.01").barFraction - 0.5) < 1e-9)
        #expect(abs(state(distance: "-0.005").barFraction - 0.75) < 1e-9)
        #expect(state(.reached, distance: "0").barFraction == 1)
        #expect(state(.reached, distance: "0.004").barFraction == 1)
    }

    @Test func theToneIsCyanOrangeOrGreyNeverByColourAlone() {
        #expect(state(.near).tone(stale: false) == .loss)  // orange, below the limit; the sign and the words say it too
        #expect(state(.reached, distance: "0.0003").tone(stale: false) == .gain)  // cyan
        #expect(state(.orderGone).tone(stale: false) == .stale)  // grey
    }

    @Test func staleBeatsNearAndReachedButNotOrderGone() {
        #expect(state(.near).headline(stale: false) == .distance)
        #expect(state(.near).headline(stale: true) == .stale)
        #expect(state(.reached).headline(stale: false) == .reached)
        #expect(state(.reached).headline(stale: true) == .stale)
        #expect(state(.orderGone).headline(stale: false) == .orderGone)
        #expect(state(.orderGone).headline(stale: true) == .orderGone)  // „Verkaufsorder nicht mehr offen“ stays
    }

    @Test func staleIsGreyWhateverTheState() {
        #expect(state(.near).tone(stale: true) == .stale)
        #expect(state(.reached).tone(stale: true) == .stale)
        #expect(state(.orderGone).tone(stale: true) == .stale)
    }

    @Test func theTimeIsTheCheckedAtInTheDevicesZone() {
        // 1796300000 = 2026-12-03 12:13:20 UTC = 13:13 Berlin
        #expect(state().checkedTime(in: berlin) == "13:13")
        #expect(state(checkedAt: 1796300000 + 3600 * 9).checkedTime(in: berlin) == "22:13")
        #expect(state().checkedTime(in: TimeZone(identifier: "UTC")!) == "12:13")
    }

    @Test func displayNameTruncatesPastFifteenCharactersAndHidesDuplicateTicker() {
        func attrs(ticker: String, name: String) -> LimitnaeheAttributes {
            LimitnaeheAttributes(isin: "NO0013191015", ticker: ticker, name: name)
        }

        // Shorter than 15 characters: unchanged (surrounding whitespace trimmed).
        #expect(attrs(ticker: "AAPL", name: "Apple").displayName == "Apple")
        #expect(attrs(ticker: "ASML", name: "ASML Holding").displayName == "ASML Holding")
        #expect(attrs(ticker: "SOMA", name: " Solstad ").displayName == "Solstad")

        // Exactly 15 characters: unchanged.
        #expect(attrs(ticker: "ASML", name: "ASML Holding NV").displayName == "ASML Holding NV")

        // Longer than 15 characters: 15 characters + „…“.
        #expect(attrs(ticker: "SOMA", name: "Solstad Maritime ASA").displayName == "Solstad Maritim…")
        #expect(attrs(ticker: "ASML", name: "ASML Holding N.V").displayName == "ASML Holding N.…")

        // Trailing space at the 15-character cut is trimmed before „…“.
        #expect(attrs(ticker: "ENR", name: "Siemens Energy AG").displayName == "Siemens Energy…")

        // Missing ticker (Depot sends name as ticker too): nothing shown so it is not repeated.
        #expect(attrs(ticker: "Solstad Maritime ASA", name: "Solstad Maritime ASA").displayName == nil)
        #expect(attrs(ticker: "Apple", name: "Apple").displayName == nil)
        #expect(attrs(ticker: "SOMA ", name: "SOMA").displayName == nil)
        #expect(attrs(ticker: "Solstad Maritime ASA", name: "Solstad Maritime ASA").usesNameAsTicker)
        #expect(attrs(ticker: "SOMA ", name: "SOMA").usesNameAsTicker)
        #expect(!attrs(ticker: "SOMA", name: "Solstad Maritime ASA").usesNameAsTicker)
        #expect(!attrs(ticker: "AAPL", name: "").usesNameAsTicker)

        // Empty or whitespace-only name: nothing shown.
        #expect(attrs(ticker: "AAPL", name: "").displayName == nil)
        #expect(attrs(ticker: "AAPL", name: "   ").displayName == nil)
    }
}

@Suite("Limitnähe: a tap opens Portfolio (LN-6)")
struct LimitnaeheLinkTests {
    @Test func theActivitysLinkOpensPortfolio() {
        #expect(PushTarget(openURL: PushTarget.portfolioLink) == .page("/"))
        #expect(PushTarget.portfolioLink.absoluteString == "depot-ios://portfolio")
    }

    @Test(arguments: ["depot-ios://status", "depot-ios://portfolio/x", "depot-ios://portfolio?path=//evil", "https://depot.grekko.de/", "other://portfolio", "depot-ios:portfolio"])
    func anyOtherLinkOpensNothing(link: String) {
        #expect(PushTarget(openURL: URL(string: link)!) == nil)
    }
}
