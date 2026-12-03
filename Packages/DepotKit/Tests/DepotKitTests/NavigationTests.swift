import DepotKit
import Foundation
import Testing

@Suite("Which tab a page opens in (AB-16, AB-19, AM-1)")
struct DepotTabTests {
    func tab(_ s: String) -> DepotTab? { DepotTab(url: URL(string: s)!, base: base) }

    @Test func theThreeMainPagesHaveATab() {
        #expect(tab("https://depot.grekko.de/") == .portfolio)
        #expect(tab("https://depot.grekko.de") == .portfolio)
        #expect(tab("https://depot.grekko.de/charts") == .charts)
        #expect(tab("https://depot.grekko.de/verlierer") == .verlierer)
    }

    /// The query is the page's state (Jahr, Zeitraum), not another page.
    @Test func theQueryDoesNotCount() {
        #expect(tab("https://depot.grekko.de/?jahr=2024") == .portfolio)
        #expect(tab("https://depot.grekko.de/verlierer?zeitraum=woche") == .verlierer)
    }

    /// A page below a main page (one chart, one loser's chart) stays in the current tab, as every other page.
    @Test(arguments: ["/charts/DE0007164600", "/verlierer/DE0007164600/chart", "/trades?jahr=alle", "/status",
                      "/wertpapiere", "/chartsx"])
    func otherPagesHaveNoTab(path: String) {
        #expect(tab("https://depot.grekko.de\(path)") == nil)
    }

    @Test func anotherOriginHasNoTab() {
        #expect(tab("https://example.com/") == nil)
        #expect(tab("http://depot.grekko.de/charts") == nil)
    }

    @Test func eachTabStartsAtItsPath() {
        #expect(DepotTab.allCases == [.portfolio, .charts, .verlierer])
        #expect(DepotTab.portfolio.url(base: base).absoluteString == "https://depot.grekko.de/")
        #expect(DepotTab.charts.url(base: base).absoluteString == "https://depot.grekko.de/charts")
        #expect(DepotTab.verlierer.url(base: base).absoluteString == "https://depot.grekko.de/verlierer")
    }
}

@Suite("The ☰ menu read from the page (AB-17, AB-18)")
struct DepotMenuTests {
    func item(_ title: String, _ href: String, active: Bool = false, dot: Bool = false) -> [String: Any] {
        ["title": title, "href": href, "active": active, "dot": dot]
    }

    /// What the page script posts for the Depot's nav: Trades with the Jahr, Status with its dot.
    var depotMessage: [String: Any] {
        ["items": [
            item("\n  Trades ", "https://depot.grekko.de/trades?jahr=2024", active: true),
            item("Dividenden", "https://depot.grekko.de/dividenden"),
            item("Status", "https://depot.grekko.de/status", dot: true),
            item("Wertpapiere", "https://depot.grekko.de/wertpapiere?jahr=2024"),
            item("Steuern & Gebühren", "https://depot.grekko.de/steuern?jahr=2024"),
        ], "problems": true]
    }

    @Test func readsTheItemsInTheDepotsOrder() throws {
        let menu = try #require(DepotMenu(message: depotMessage, base: base))
        #expect(menu.items.map(\.title) == ["Trades", "Dividenden", "Status", "Wertpapiere", "Steuern & Gebühren"])
        #expect(menu.items[0].url.absoluteString == "https://depot.grekko.de/trades?jahr=2024")
        #expect(menu.items.map(\.active) == [true, false, false, false, false])
        #expect(menu.items.map(\.dot) == [false, false, true, false, false])
        #expect(menu.problems)
    }

    @Test func noProblemsWithoutTheDot() throws {
        var message = depotMessage
        message["problems"] = false
        #expect(try #require(DepotMenu(message: message, base: base)).problems == false)
    }

    /// The tabs have their own bar; a menu item for one of them is left out.
    @Test func leavesOutTheTabsPages() throws {
        let message: [String: Any] = ["items": [
            item("Portfolio", "https://depot.grekko.de/"),
            item("Charts", "https://depot.grekko.de/charts"),
            item("Trades", "https://depot.grekko.de/trades?jahr=alle"),
        ], "problems": false]
        #expect(try #require(DepotMenu(message: message, base: base)).items.map(\.title) == ["Trades"])
    }

    /// Only the Depot's own pages: another host, a relative or broken href, or an empty title is dropped.
    @Test func dropsWhatIsNotADepotPage() throws {
        let message: [String: Any] = ["items": [
            item("Fremd", "https://example.com/trades"),
            item("Relativ", "/trades"),
            item("Kaputt", ""),
            item("   ", "https://depot.grekko.de/status"),
            ["title": "Ohne href"],
            "kein Objekt",
            item("Status", "https://depot.grekko.de/status"),
        ], "problems": false]
        #expect(try #require(DepotMenu(message: message, base: base)).items.map(\.title) == ["Status"])
    }

    /// A page without the Depot's nav (or a broken message) has no menu: no ☰ button.
    @Test func noItemsNoMenu() {
        let bodies: [Any] = [NSNull(), "x", ["items": [Any]()], ["problems": true], ["items": "x"]]
        for body in bodies { #expect(DepotMenu(message: body, base: base) == nil) }
    }
}
