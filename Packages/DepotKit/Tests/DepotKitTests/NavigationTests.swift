import DepotKit
import Foundation
import Testing

private let tabs = DepotTab.initial
private let portfolio = tabs[0], charts = tabs[1], losers = tabs[2]

@Suite("Which tab a page opens in (AB-16, AB-19, AM-1)")
struct DepotTabTests {
    func tab(_ s: String) -> DepotTab? { tabs.tab(for: URL(string: s)!, base: base) }

    @Test func theThreeMainPagesHaveATab() {
        #expect(tab("https://depot.grekko.de/") == portfolio)
        #expect(tab("https://depot.grekko.de") == portfolio)
        #expect(tab("https://depot.grekko.de/charts") == charts)
        #expect(tab("https://depot.grekko.de/verlierer") == losers)
    }

    /// The query is the page's state (Jahr, Zeitraum), not another page.
    @Test func theQueryDoesNotCount() {
        #expect(tab("https://depot.grekko.de/?jahr=2024") == portfolio)
        #expect(tab("https://depot.grekko.de/verlierer?zeitraum=woche") == losers)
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

    /// A fresh install, before any page: the Depot's three, with its own titles, so its first page changes nothing.
    @Test func theInitialTabs() {
        #expect(tabs.map(\.title) == ["Portfolio", "Charts", "Losers"])
        #expect(tabs.map { $0.url(base: base).absoluteString }
                == ["https://depot.grekko.de/", "https://depot.grekko.de/charts", "https://depot.grekko.de/verlierer"])
    }
}

@Suite("The tabs read from the page's top navigation (AB-16)")
struct DepotTabListTests {
    func link(_ title: String, _ href: String) -> [String: Any] { ["title": title, "href": href] }
    func list(_ links: [Any]) -> [DepotTab]? { DepotTab.list(message: ["tabs": links], base: base) }

    @Test func readsTheLinksInTheDepotsOrder() {
        let message = [link("\n  Portfolio ", "https://depot.grekko.de/"),
                       link("Dividenden", "https://depot.grekko.de/dividenden?jahr=2024"),
                       link("Charts", "https://depot.grekko.de/charts")]
        #expect(list(message) == [DepotTab(path: "/", title: "Portfolio"),
                                  DepotTab(path: "/dividenden", title: "Dividenden"),
                                  DepotTab(path: "/charts", title: "Charts")])
    }

    /// Only the Depot's own pages, each once: another host, a relative or broken href, a path that would resolve to
    /// another host, an empty title and a second link to the same page are dropped.
    @Test func dropsWhatIsNoTab() {
        let message: [Any] = [link("Fremd", "https://example.com/"), link("Relativ", "/charts"), link("Kaputt", ""),
                              link("Doppelschrägstrich", "https://depot.grekko.de//example.com"),
                              link("  ", "https://depot.grekko.de/status"), ["title": "Ohne href"], "kein Objekt",
                              link("Charts", "https://depot.grekko.de/charts"),
                              link("Charts 2024", "https://depot.grekko.de/charts?jahr=2024")]
        #expect(list(message) == [DepotTab(path: "/charts", title: "Charts")])
    }

    /// A page without `nav.main` (an error page), or a broken message, says nothing about the tabs.
    @Test func noLinksNoList() {
        let bodies: [Any] = [NSNull(), "x", ["tabs": [Any]()], ["items": [Any]()], ["tabs": "x"]]
        for body in bodies { #expect(DepotTab.list(message: body, base: base) == nil) }
    }

    @Test func theStoredListSurvivesARelaunch() throws {
        let defaults = try #require(UserDefaults(suiteName: "DepotTabListTests"))
        defaults.removePersistentDomain(forName: "DepotTabListTests")
        defer { defaults.removePersistentDomain(forName: "DepotTabListTests") }
        #expect(DepotTab.stored(in: defaults) == DepotTab.initial)
        let four = DepotTab.initial + [DepotTab(path: "/dividenden", title: "Dividenden")]
        DepotTab.store(four, in: defaults)
        #expect(DepotTab.stored(in: defaults) == four)
        DepotTab.store([], in: defaults)
        #expect(DepotTab.stored(in: defaults) == DepotTab.initial)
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
        let menu = try #require(DepotMenu(message: depotMessage, base: base, tabs: tabs))
        #expect(menu.items.map(\.title) == ["Trades", "Dividenden", "Status", "Wertpapiere", "Steuern & Gebühren"])
        #expect(menu.items[0].url.absoluteString == "https://depot.grekko.de/trades?jahr=2024")
        #expect(menu.items.map(\.active) == [true, false, false, false, false])
        #expect(menu.items.map(\.dot) == [false, false, true, false, false])
        #expect(menu.problems)
    }

    @Test func noProblemsWithoutTheDot() throws {
        var message = depotMessage
        message["problems"] = false
        #expect(try #require(DepotMenu(message: message, base: base, tabs: tabs)).problems == false)
    }

    /// The tabs have their own bar; a menu item for one of them is left out, also one the Depot has just added.
    @Test func leavesOutTheTabsPages() throws {
        let message: [String: Any] = ["items": [
            item("Portfolio", "https://depot.grekko.de/"),
            item("Charts", "https://depot.grekko.de/charts"),
            item("Trades", "https://depot.grekko.de/trades?jahr=alle"),
        ], "problems": false]
        #expect(try #require(DepotMenu(message: message, base: base, tabs: tabs)).items.map(\.title) == ["Trades"])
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
        #expect(try #require(DepotMenu(message: message, base: base, tabs: tabs)).items.map(\.title) == ["Status"])
    }

    /// A page without the Depot's nav (or a broken message) has no menu: no ☰ button.
    @Test func noItemsNoMenu() {
        let bodies: [Any] = [NSNull(), "x", ["items": [Any]()], ["problems": true], ["items": "x"]]
        for body in bodies { #expect(DepotMenu(message: body, base: base, tabs: tabs) == nil) }
    }
}

extension DepotMenuTests {
    @Test func aNewTabsPageLeavesTheMenu() throws {
        let four = tabs + [DepotTab(path: "/dividenden", title: "Dividenden")]
        let menu = try #require(DepotMenu(message: depotMessage, base: base, tabs: four))
        #expect(menu.items.map(\.title) == ["Trades", "Status", "Wertpapiere", "Steuern & Gebühren"])
    }
}

extension DepotTabTests {
    /// A fragment is no other page; a trailing slash is a path the Depot doesn't link to, so it stays in the current tab.
    @Test func fragmentAndTrailingSlash() {
        #expect(tab("https://depot.grekko.de/#top") == portfolio)
        #expect(tab("https://depot.grekko.de/charts#top") == charts)
        #expect(tab("https://depot.grekko.de/charts/") == nil)
    }

    /// AB-20: tapping the selected tab brings its own page back only when another page replaced it.
    @Test func ownPage() {
        let url = { (s: String) in URL(string: "https://depot.grekko.de\(s)")! }
        #expect(charts.isOwnPage(url("/charts"), base: base))
        #expect(losers.isOwnPage(url("/verlierer?zeitraum=woche"), base: base))
        #expect(!charts.isOwnPage(url("/trades?jahr=2024"), base: base))
        #expect(!charts.isOwnPage(url("/verlierer"), base: base))
        #expect(!charts.isOwnPage(nil, base: base))
    }

    /// AB-19: a link to a tab's page only selects the tab when the tab shows that very page, query included.
    @Test func shownAlready() {
        let url = { (s: String) in URL(string: "https://depot.grekko.de\(s)")! }
        #expect(DepotTab.isShown(url("/"), top: url("/")))
        #expect(DepotTab.isShown(url("/verlierer?zeitraum=woche"), top: url("/verlierer?zeitraum=woche")))
        #expect(!DepotTab.isShown(url("/verlierer?zeitraum=woche"), top: url("/verlierer")))
        #expect(!DepotTab.isShown(url("/"), top: url("/trades")))
        #expect(!DepotTab.isShown(url("/"), top: nil))
    }
}

extension DepotMenuTests {
    /// The page script always sends both; a message without them reads as "no".
    @Test func missingFlagsAreFalse() throws {
        let message: [String: Any] = ["items": [["title": "Status", "href": "https://depot.grekko.de/status"]]]
        let menu = try #require(DepotMenu(message: message, base: base, tabs: tabs))
        #expect(menu.problems == false)
        #expect(menu.items[0].active == false)
        #expect(menu.items[0].dot == false)
    }
}

@Suite("Every tab's ☰ and the shared problem dot (AB-17, AB-18)")
struct DepotMenusTests {
    func menu(active: String = "/trades", dot: Bool) -> DepotMenu {
        let item = { (title: String, path: String) -> [String: Any] in
            ["title": title, "href": "https://depot.grekko.de\(path)", "active": path == active, "dot": dot && path == "/status"]
        }
        return DepotMenu(message: ["items": [item("Trades", "/trades"), item("Status", "/status")], "problems": dot],
                         base: base, tabs: tabs)!
    }

    /// The newest page knows the Prüfungen: its dot shows on every tab's button and on Status in every tab's menu.
    @Test func theNewestPageSetsTheDotForEveryTab() {
        var menus = DepotMenus()
        #expect(menus.take(menu(dot: false), from: "/") == ["/"])
        #expect(menus.take(menu(active: "/status", dot: true), from: "/charts") == ["/", "/charts"])
        #expect(menus.problems)
        let status = menus.menus["/"]!.items[1]
        #expect(menus.dot(status))
        #expect(!menus.dot(menus.menus["/"]!.items[0]))
        #expect(menus.take(menu(dot: false), from: "/verlierer") == ["/", "/charts", "/verlierer"])
        #expect(!menus.problems)
        #expect(!menus.dot(status))
    }

    /// A page that reloads itself (Portfolio every 60 s) sends the same menu again: no button is rebuilt, so an open ☰
    /// stays open.
    @Test func theSameMenuChangesNothing() {
        var menus = DepotMenus()
        _ = menus.take(menu(dot: true), from: "/")
        #expect(menus.take(menu(dot: true), from: "/") == [])
    }

    /// Another page in one tab changes only that tab's ☰ (its ticked item).
    @Test func anotherPageChangesOnlyItsTab() {
        var menus = DepotMenus()
        _ = menus.take(menu(dot: false), from: "/")
        _ = menus.take(menu(dot: false), from: "/charts")
        #expect(menus.take(menu(active: "/status", dot: false), from: "/charts") == ["/charts"])
    }

    /// A page without the Depot's nav takes that tab's ☰ away and leaves the dot as it was.
    @Test func aPageWithoutTheNav() {
        var menus = DepotMenus()
        _ = menus.take(menu(dot: true), from: "/")
        #expect(menus.take(nil, from: "/") == ["/"])
        #expect(menus.menus["/"] == nil)
        #expect(menus.problems)
        #expect(menus.take(nil, from: "/charts") == [])
    }
}

@Suite("An App-Mitteilung's target held until a page has loaded signed in (AM-3)")
struct HeldTargetTests {
    let charts = URL(string: "https://depot.grekko.de/charts")!
    let verlierer = URL(string: "https://depot.grekko.de/verlierer?zeitraum=woche")!
    let status = URL(string: "https://depot.grekko.de/status")!

    /// The target itself loaded: nothing more to open.
    @Test func itsOwnPageClearsIt() {
        var held = HeldTarget()
        held.hold(charts)
        #expect(held.pageLoaded(charts, sheetUp: false) == nil)
        #expect(held.url == nil)
    }

    /// Two App-Mitteilungen around one Anmeldung: the newer one wins, the older one never opens over it.
    @Test func theNewestTargetWins() {
        var held = HeldTarget()
        held.hold(charts)
        held.hold(verlierer)
        #expect(held.pageLoaded(verlierer, sheetUp: false) == nil)
        #expect(held.url == nil)
    }

    /// QA's case: Charts held through Access and routed by the new tab bar, then Verlierer opened before any page
    /// loaded. Charts' page loads first (one Basic answer serves both tabs): Verlierer is on its way, not opened twice.
    @Test func aRoutedTargetWaitsForItsOwnPage() {
        var held = HeldTarget()
        held.hold(charts)
        held.routed()
        held.hold(verlierer)
        held.routed()
        #expect(held.pageLoaded(charts, sheetUp: false) == nil)
        #expect(held.url == verlierer)
        #expect(held.pageLoaded(verlierer, sheetUp: false) == nil)
        #expect(held.url == nil)
    }

    /// Another page loaded (the one the Basic sheet was answered for): the held target opens now, once.
    @Test func anotherPageOpensIt() {
        var held = HeldTarget()
        held.hold(charts)
        #expect(held.pageLoaded(status, sheetUp: false) == charts)
        #expect(held.pageLoaded(status, sheetUp: false) == nil)
    }

    /// While the Basic sheet is up, opening would take it away unanswered: the target waits for the next page.
    @Test func waitsWhileTheSheetIsUp() {
        var held = HeldTarget()
        held.hold(charts)
        #expect(held.pageLoaded(status, sheetUp: true) == nil)
        #expect(held.url == charts)
        #expect(held.pageLoaded(status, sheetUp: false) == charts)
    }

    /// The target loaded in one tab while another tab's sheet is up: done, not opened again later.
    @Test func itsOwnPageClearsItWhileTheSheetIsUp() {
        var held = HeldTarget()
        held.hold(charts)
        #expect(held.pageLoaded(charts, sheetUp: true) == nil)
        #expect(held.url == nil)
    }

    @Test func nothingHeldOpensNothing() {
        var held = HeldTarget()
        #expect(held.pageLoaded(status, sheetUp: false) == nil)
    }
}
