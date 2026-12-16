import DepotKit
import Foundation
import Testing

private let tabs = DepotTab.initial
private let portfolio = tabs[0], charts = tabs[1], losers = tabs[2]

@Suite("Which tab a page opens in: its tab, else the Menü-Sheet (AB-16, AB-19, AM-1)")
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

    /// A page below a main page (one chart, one share) is no tab's: it opens in the Menü-Sheet, as every other page.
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

@Suite("Status is the last tab, never twice (AB-16, ADR 0010)")
struct StatusTabTests {
    let status = DepotTab(path: "/status", title: "Status")

    @Test func statusComesLast() {
        #expect(tabs.withStatus(title: "Status") == tabs + [status])
    }

    /// A `/status` link in `nav.main > a` folds into the fixed tab, wherever the Depot puts it.
    @Test func aStatusTopLinkFoldsIntoIt() {
        let read = [portfolio, DepotTab(path: "/status", title: "Prüfungen"), charts]
        #expect(read.withStatus(title: "Status") == [portfolio, charts, status])
    }

    /// The path is written once (`DepotTab.statusPath`): the fixed tab, the menu key and the push target share it.
    @Test func theStatusPathIsOne() throws {
        #expect(DepotTab.statusPath == "/status")
        #expect([].withStatus(title: "Status").last?.path == DepotTab.statusPath)
        #expect(PushTarget.status.url(base: base).path() == DepotTab.statusPath)
        var menus = DepotMenus()
        let items: [String: Any] = ["items": [["title": "Dividenden", "href": "https://depot.grekko.de/dividenden"]]]
        menus.take(DepotMenu(message: items, base: base), from: DepotTab.statusPath)
        #expect(menus.list(tabs: [], base: base)?.map(\.title) == ["Dividenden"])
    }

    @Test func statusOpensInItsTab() {
        let all = tabs.withStatus(title: "Status")
        #expect(all.tab(for: URL(string: "https://depot.grekko.de/status?jahr=2024")!, base: base) == status)
        #expect(all.tab(for: URL(string: "https://depot.grekko.de/status/rebuild")!, base: base) == nil)
    }
}

@Suite("The ☰ menu read from the page (AB-17, AB-18)")
struct DepotMenuTests {
    func item(_ title: String, _ href: String) -> [String: Any] {
        ["title": title, "href": href]
    }

    /// What the page script posts for the Depot's nav: Trades with the Jahr.
    var depotMessage: [String: Any] {
        ["items": [
            item("\n  Trades ", "https://depot.grekko.de/trades?jahr=2024"),
            item("Dividenden", "https://depot.grekko.de/dividenden"),
            item("Status", "https://depot.grekko.de/status"),
            item("Wertpapiere", "https://depot.grekko.de/wertpapiere?jahr=2024"),
            item("Steuern & Gebühren", "https://depot.grekko.de/steuern?jahr=2024"),
        ], "problems": true]
    }

    @Test func readsTheItemsInTheDepotsOrder() throws {
        let menu = try #require(DepotMenu(message: depotMessage, base: base))
        #expect(menu.items.map(\.title) == ["Trades", "Dividenden", "Status", "Wertpapiere", "Steuern & Gebühren"])
        #expect(menu.items[0].url.absoluteString == "https://depot.grekko.de/trades?jahr=2024")
        #expect(menu.problems)
    }

    @Test func noProblemsWithoutTheDot() throws {
        var message = depotMessage
        message["problems"] = false
        #expect(try #require(DepotMenu(message: message, base: base)).problems == false)
    }

    /// The tabs have their own bar; a menu item for one of them is left out when the list shows.
    @Test func leavesOutTheTabsPages() throws {
        let message: [String: Any] = ["items": [
            item("Portfolio", "https://depot.grekko.de/"),
            item("Charts", "https://depot.grekko.de/charts"),
            item("Trades", "https://depot.grekko.de/trades?jahr=alle"),
        ], "problems": false]
        let menu = try #require(DepotMenu(message: message, base: base))
        #expect(menu.items.count == 3)  // stored whole: the tabs may change before it shows
        #expect(menu.items(without: tabs, base: base).map(\.title) == ["Trades"])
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

    /// A page without the Depot's nav (or a broken message) has no menu.
    @Test func noItemsNoMenu() {
        let bodies: [Any] = [NSNull(), "x", ["items": [Any]()], ["problems": true], ["items": "x"]]
        for body in bodies { #expect(DepotMenu(message: body, base: base) == nil) }
    }
}

extension DepotMenuTests {
    /// QA: the tabs are left out when the list shows, not when the menu is stored. A menu stored under three tabs and
    /// shown under four leaves the new tab's item out; shown under two, it brings the dropped tab's item back.
    @Test func theTabsAreLeftOutWhenTheListShows() throws {
        var message = depotMessage
        message["items"] = [item("Charts", "https://depot.grekko.de/charts")] + (depotMessage["items"] as! [Any])
        let menu = try #require(DepotMenu(message: message, base: base))
        #expect(menu.items(without: tabs, base: base).map(\.title)
                == ["Trades", "Dividenden", "Status", "Wertpapiere", "Steuern & Gebühren"])
        let four = tabs + [DepotTab(path: "/dividenden", title: "Dividenden")]
        #expect(menu.items(without: four, base: base).map(\.title) == ["Trades", "Status", "Wertpapiere", "Steuern & Gebühren"])
        let two = [tabs[0], tabs[2]]
        #expect(menu.items(without: two, base: base).map(\.title)
                == ["Charts", "Trades", "Dividenden", "Status", "Wertpapiere", "Steuern & Gebühren"])
    }
}

extension DepotTabTests {
    /// A fragment is no other page; a trailing slash is a path the Depot doesn't link to, so it opens in the Menü-Sheet.
    @Test func fragmentAndTrailingSlash() {
        #expect(tab("https://depot.grekko.de/#top") == portfolio)
        #expect(tab("https://depot.grekko.de/charts#top") == charts)
        #expect(tab("https://depot.grekko.de/charts/") == nil)
    }

    /// QA: the title is part of a tab, so a renamed link is another list and rebuilds the tab bar.
    @Test func anotherTitleIsAnotherList() {
        let renamed = [DepotTab(path: "/", title: "Depot")] + tabs.dropFirst()
        #expect(renamed.map(\.path) == tabs.map(\.path))
        #expect(renamed != DepotTab.initial)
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

    /// The share page's "← Portfolio" carries the row (`#ISIN`): the tab's page is shown already, the app only scrolls.
    @Test func theFragmentIsNoOtherPage() {
        let url = { (s: String) in URL(string: "https://depot.grekko.de\(s)")! }
        #expect(DepotTab.isShown(url("/#DE0007164600"), top: url("/")))
        #expect(DepotTab.isShown(url("/charts?jahr=2024#US0378331005"), top: url("/charts?jahr=2024#DE0007164600")))
        #expect(!DepotTab.isShown(url("/?jahr=2024#DE0007164600"), top: url("/")))
    }
}

extension DepotMenuTests {
    /// The page script always sends it; a message without it reads as "no".
    @Test func missingFlagsAreFalse() throws {
        let message: [String: Any] = ["items": [["title": "Status", "href": "https://depot.grekko.de/status"]]]
        let menu = try #require(DepotMenu(message: message, base: base))
        #expect(menu.problems == false)
    }
}

@Suite("The Menü from the Status page, and the problem dot (AB-17, AB-18, AB-20)")
struct DepotMenusTests {
    let all = tabs.withStatus(title: "Status")

    func menu(_ jahr: String, problems: Bool = false) -> DepotMenu {
        let item = { (title: String, path: String) -> [String: Any] in ["title": title, "href": "https://depot.grekko.de\(path)"] }
        return DepotMenu(message: ["items": [item("Charts", "/charts"), item("Trades", "/trades?jahr=\(jahr)"),
                                             item("Status", "/status")], "problems": problems], base: base)!
    }

    func list(_ menus: DepotMenus) -> [String]? {
        menus.list(tabs: all, base: base)?.map { $0.url.query() ?? $0.title }
    }

    /// The newest page knows the Prüfungen: its dot shows on the Status tab.
    @Test func theNewestPageSetsTheDot() {
        var menus = DepotMenus()
        menus.take(menu("alle"), from: "/")
        menus.take(menu("alle", problems: true), from: "sheet")
        #expect(menus.problems)
        menus.take(menu("alle"), from: "/verlierer")
        #expect(!menus.problems)
    }

    /// The Menü is the Status page's (its Jahr), without the tabs' pages, Status included. Before Status reported
    /// one, the newest page's; before any page, none.
    @Test func theMenuIsTheStatusPages() {
        var menus = DepotMenus()
        #expect(list(menus) == nil)
        menus.take(menu("2023"), from: "/")
        #expect(list(menus) == ["jahr=2023"])
        menus.take(menu("2025"), from: "/status")
        menus.take(menu("2024"), from: "sheet")
        #expect(list(menus) == ["jahr=2025"])
    }

    /// A Status page that reported no menu (an error page) gets the newest one.
    @Test func anErrorPageOnStatusGetsTheNewest() {
        var menus = DepotMenus()
        menus.take(menu("2025"), from: "/status")
        menus.take(nil, from: "/status")
        menus.take(menu("2024"), from: "sheet")
        #expect(list(menus) == ["jahr=2024"])
    }

    /// A menu whose every item is a tab's page leaves nothing: no items, as before any menu.
    @Test func noListWhenEveryItemIsATab() {
        var menus = DepotMenus()
        let onlyTabs = DepotMenu(message: ["items": [["title": "Charts", "href": "https://depot.grekko.de/charts"],
                                                     ["title": "Status", "href": "https://depot.grekko.de/status"]]],
                                 base: base)
        menus.take(onlyTabs, from: "/status")
        #expect(menus.list(tabs: all, base: base) == nil)
    }

    /// A page without the Depot's nav leaves the dot as it was.
    @Test func aPageWithoutTheNav() {
        var menus = DepotMenus()
        menus.take(menu("alle", problems: true), from: "/")
        menus.take(nil, from: "/")
        #expect(menus.problems)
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
        #expect(held.pageLoaded(charts) == nil)
        #expect(held.url == nil)
    }

    /// Held and not yet routed, it waits (tab preloading waits with it); routed, or opened, it no longer does.
    @Test func waitsUntilRoutedOrOpened() {
        var held = HeldTarget()
        #expect(!held.waiting)
        held.hold(charts)
        #expect(held.waiting)
        held.routed()
        #expect(!held.waiting)
        held.hold(status)
        #expect(held.pageLoaded(charts) == status)
        #expect(!held.waiting)
    }

    /// Two App-Mitteilungen around one Anmeldung: the newer one wins, the older one never opens over it.
    @Test func theNewestTargetWins() {
        var held = HeldTarget()
        held.hold(charts)
        held.hold(verlierer)
        #expect(held.pageLoaded(verlierer) == nil)
        #expect(held.url == nil)
    }

    /// QA's case: Charts held through the login screen and routed by the new tab bar, then Verlierer opened before any page
    /// loaded. Charts' page loads first (both tabs' first pages): Verlierer is on its way, not opened twice.
    @Test func aRoutedTargetWaitsForItsOwnPage() {
        var held = HeldTarget()
        held.hold(charts)
        held.routed()
        held.hold(verlierer)
        held.routed()
        #expect(held.pageLoaded(charts) == nil)
        #expect(held.url == verlierer)
        #expect(held.pageLoaded(verlierer) == nil)
        #expect(held.url == nil)
    }

    /// Another page loaded (not the target's own): the held target opens now, once.
    @Test func anotherPageOpensIt() {
        var held = HeldTarget()
        held.hold(charts)
        #expect(held.pageLoaded(status) == charts)
        #expect(held.pageLoaded(status) == nil)
    }

    @Test func nothingHeldOpensNothing() {
        var held = HeldTarget()
        #expect(held.pageLoaded(status) == nil)
    }
}

@Suite("Where a visit proposal goes: the sheets, the tabs and „Fertig“ (AB-17, AB-19, AB-23)")
struct ProposalRouteTests {
    func route(refresh: Bool = false, modal: Bool = false, presented: Bool = false, sameTab: Bool = true)
        -> ProposalRoute {
        ProposalRoute(refresh: refresh, modal: modal, presented: presented, sameTab: sameTab)
    }

    /// „Fertig“ in the sheet: `/refresh_historical_location`.
    @Test func aRefreshTakesTheScreenshotFirst() {
        #expect(route(refresh: true) == .screenshotAndAccept)
    }

    /// A link out of the sheet (Status from a refused Vorschau).
    @Test func aLinkOutOfTheSheetClosesItFirst() {
        #expect(route(presented: true) == .closeThenGo)
        #expect(route(presented: true, sameTab: false) == .closeThenGo)
    }

    /// A tab's page from another tab or the Menü-Sheet, a sheet page from a tab (ADR 0010).
    @Test func aPageOfAnotherTabGoesThere() {
        #expect(route(sameTab: false) == .go)
    }

    @Test func aPageOfThisTabIsAccepted() {
        #expect(route() == .accept)
    }

    @Test func aRefreshWhileTheSheetIsUpStaysAScreenshot() {
        #expect(route(refresh: true, presented: true) == .screenshotAndAccept)
        #expect(route(refresh: true, presented: true, sameTab: false) == .screenshotAndAccept)
    }

    /// `/exit-orders/…` is no web tab's page, but opens as the sheet, also from inside it.
    @Test func aModalProposalForANonTabPathIsAccepted() {
        #expect(route(modal: true, sameTab: false) == .accept)
        #expect(route(modal: true, presented: true, sameTab: false) == .accept)
    }
}

@Suite("Where a page the app opens goes, and what closes first (AB-17, AB-19, AM-1, ADR 0010)")
struct PageRouteTests {
    func route(tabPage: Bool, sheetShown: Bool = false, overSheet: Bool = false, overTabBar: Bool = false,
               pageShown: Bool = false) -> PageRoute {
        PageRoute(tabPage: tabPage, sheetShown: sheetShown, overSheet: overSheet, overTabBar: overTabBar,
                  pageShown: pageShown)
    }

    /// A tab's page replaces its tab's page; one already on screen stays (a link, a Menü item).
    @Test func aTabsPage() {
        #expect(route(tabPage: true) == .routeInTab)
        #expect(route(tabPage: true, pageShown: true) == .keep)
    }

    /// A tab's page closes the Menü-Sheet, Safari or a preview over the tab bar first, also when it is shown already.
    @Test func aTabsPageClosesEverythingFirst() {
        #expect(route(tabPage: true, overTabBar: true) == .closeAll)
        #expect(route(tabPage: true, sheetShown: true, overTabBar: true) == .closeAll)
        #expect(route(tabPage: true, sheetShown: true, overSheet: true, overTabBar: true, pageShown: true) == .closeAll)
    }

    /// No Menü-Sheet up: a new one, after closing Safari or a preview over the tab bar.
    @Test func anyOtherPageWithoutTheSheet() {
        #expect(route(tabPage: false) == .newSheet)
        #expect(route(tabPage: false, overTabBar: true) == .closeAll)
    }

    /// The Menü-Sheet up: its page is replaced, after closing what is over the sheet only (an Exit Order, Safari, a
    /// preview); the page it shows already stays.
    @Test func anyOtherPageWithTheSheetUp() {
        #expect(route(tabPage: false, sheetShown: true, overTabBar: true) == .routeInSheet)
        #expect(route(tabPage: false, sheetShown: true, overSheet: true, overTabBar: true) == .closeAboveSheet)
        #expect(route(tabPage: false, sheetShown: true, overTabBar: true, pageShown: true) == .keep)
        #expect(route(tabPage: false, sheetShown: true, overSheet: true, overTabBar: true, pageShown: true) == .keep)
    }

    /// Something is over the proposing navigator's page: the shown Menü-Sheet's, or the selected tab's while no
    /// sheet is up. A tab behind the sheet, a background tab (a preload) and a closed sheet never count (ADR 0009).
    @Test func presentedOverTheProposer() {
        #expect(PageRoute.presented(proposerIsSheet: true, proposerIsSelectedTab: false, sheetShown: true,
                                    overSheet: true, overTabBar: true))
        #expect(!PageRoute.presented(proposerIsSheet: true, proposerIsSelectedTab: false, sheetShown: true,
                                     overSheet: false, overTabBar: true))
        #expect(!PageRoute.presented(proposerIsSheet: true, proposerIsSelectedTab: false, sheetShown: false,
                                     overSheet: false, overTabBar: true))
        #expect(PageRoute.presented(proposerIsSheet: false, proposerIsSelectedTab: true, sheetShown: false,
                                    overSheet: false, overTabBar: true))
        #expect(!PageRoute.presented(proposerIsSheet: false, proposerIsSelectedTab: true, sheetShown: true,
                                     overSheet: false, overTabBar: true))
        #expect(!PageRoute.presented(proposerIsSheet: false, proposerIsSelectedTab: false, sheetShown: false,
                                     overSheet: false, overTabBar: true))
    }
}

@Suite("Preloading the other web tabs one at a time after sign-in (AB-16, ADR 0009)")
struct TabPreloaderTests {
    /// Before any signed-in page has rendered, nothing preloads (the first one may be the login page).
    @Test func waitsUntilASignedInPageHasRendered() {
        var preloader = TabPreloader()
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == nil)
        preloader.visitFailed(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == nil)
    }

    /// After the first signed-in page renders, the remaining web tabs preload in order, one at a time.
    @Test func preloadsRemainingWebTabsOneAtATime() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == "/charts")
        // Still in flight: nothing else starts yet.
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/charts"]) == nil)
        // Another tab rendering (e.g. Portfolio's self-reload) does not clear /charts.
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/charts"]) == nil)
        // /charts finishes -> /verlierer starts next.
        preloader.pageRendered(in: "/charts")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/charts"]) == "/verlierer")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/charts", "/verlierer"]) == nil)
        // /verlierer finishes -> all done; re-renders never preload any tab twice.
        preloader.pageRendered(in: "/verlierer")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/charts", "/verlierer"]) == nil)
    }

    /// A tab that already has a page (selected, routed by an App-Mitteilung, or tapped by the user) keeps it and is skipped.
    @Test func skipsTabsThatAlreadyHaveAPage() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/verlierer")
        #expect(preloader.next(tabs: tabs, selected: "/verlierer", loaded: ["/verlierer"]) == "/")
        // User taps /charts before / finishes: /charts is now loaded too.
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/verlierer", loaded: ["/", "/charts", "/verlierer"]) == nil)
    }

    /// A launch from an App-Mitteilung to a sheet page (Wertpapiere): the sheet's page proves the sign-in, but the
    /// selected tab, loading under it, goes first; the sheet itself is never returned.
    @Test func aSheetPageFirstWaitsForTheSelectedTab() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "sheet")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == nil)
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == "/charts")
        preloader.pageRendered(in: "/charts")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/charts"]) == "/verlierer")
        preloader.pageRendered(in: "/verlierer")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/charts", "/verlierer"]) == nil)
    }

    /// A failed preload doesn't stall the rest or retry the failed tab in a loop.
    @Test func failedPreloadAdvancesToNextTab() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == "/charts")
        preloader.visitFailed(in: "/charts")
        // Even if /charts had no controller on its stack, it isn't retried; /verlierer goes next.
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == "/verlierer")
    }

    /// Tab list changes after turbo:load: new tabs preload, renamed tabs aren't reloaded, and dropping the in-flight tab unblocks the rest.
    @Test func handlesTabListChanges() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == "/charts")

        // Dropping /charts while it's in flight unblocks /verlierer.
        let withoutCharts = [portfolio, losers]
        #expect(preloader.next(tabs: withoutCharts, selected: "/", loaded: ["/"]) == "/verlierer")
        preloader.pageRendered(in: "/verlierer")
        #expect(preloader.next(tabs: withoutCharts, selected: "/", loaded: ["/", "/verlierer"]) == nil)

        // Renaming Losers -> Verlierer keeps the same path, so nothing reloads.
        let renamed = [portfolio, DepotTab(path: "/verlierer", title: "Verlierer")]
        #expect(preloader.next(tabs: renamed, selected: "/", loaded: ["/", "/verlierer"]) == nil)

        // Adding a new tab preloads only the new tab (and re-adding /charts preloads it too).
        let added = [portfolio, charts, losers, DepotTab(path: "/dividenden", title: "Dividenden")]
        #expect(preloader.next(tabs: added, selected: "/", loaded: ["/", "/verlierer"]) == "/charts")
        preloader.pageRendered(in: "/charts")
        #expect(preloader.next(tabs: added, selected: "/", loaded: ["/", "/charts", "/verlierer"]) == "/dividenden")
    }

    /// Only the selected tab's page enables preloading: Portfolio rendering behind a tab the Main Operator tapped, or
    /// one an App-Mitteilung opened, still loading, starts nothing next to it (QA, one request at a time).
    @Test func waitsForTheSelectedTabToRender() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/charts", loaded: ["/", "/charts"]) == nil)
        preloader.pageRendered(in: "/charts")
        #expect(preloader.next(tabs: tabs, selected: "/charts", loaded: ["/", "/charts"]) == "/verlierer")
    }

    /// An App-Mitteilung held through the login screen, not routed yet: nothing preloads, so its tab isn't preloaded
    /// and then routed again (a second request), and nothing loads next to it. Its own tab rendering then starts.
    @Test func waitsWhileAHeldTargetIsToBeRouted() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"], holding: true) == nil)
        // The held /charts routes: its tab is selected and loading.
        #expect(preloader.next(tabs: tabs, selected: "/charts", loaded: ["/", "/charts"]) == nil)
        preloader.pageRendered(in: "/charts")
        #expect(preloader.next(tabs: tabs, selected: "/charts", loaded: ["/", "/charts"]) == "/verlierer")
    }

    /// The held target was the page that loaded (`/` from the Limitnähe Live Activity): once it no longer holds,
    /// preloading starts even though that page rendered while it still held.
    @Test func startsOnceTheHeldTargetWasThePageThatRendered() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"], holding: true) == nil)
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == "/charts")
    }

    /// A sheet's page rendering (no tab) doesn't clear the in-flight preload.
    @Test func aSheetRenderingKeepsThePreloadInFlight() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == "/charts")
        preloader.pageRendered(in: nil)
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/charts"]) == nil)
    }

    /// A failure in another tab (or a sheet) doesn't start a second preload next to the one in flight.
    @Test func aFailureElsewhereKeepsThePreloadInFlight() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == "/charts")
        preloader.visitFailed(in: "/")
        preloader.visitFailed(in: nil)
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/charts"]) == nil)
    }

    /// Reordered tabs preload in their new order; loaded ones aren't loaded again.
    @Test func reorderedTabsPreloadInTheNewOrder() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        let reordered = [portfolio, losers, charts]
        #expect(preloader.next(tabs: reordered, selected: "/", loaded: ["/"]) == "/verlierer")
        preloader.pageRendered(in: "/verlierer")
        #expect(preloader.next(tabs: reordered, selected: "/", loaded: ["/", "/verlierer"]) == "/charts")
        preloader.pageRendered(in: "/charts")
        #expect(preloader.next(tabs: reordered, selected: "/", loaded: ["/", "/charts", "/verlierer"]) == nil)
    }

    /// A tab whose preload failed, dropped from the tabs and added again, preloads again.
    @Test func aFailedTabDroppedAndReAddedPreloadsAgain() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == "/charts")
        preloader.visitFailed(in: "/charts")
        #expect(preloader.next(tabs: [portfolio, losers], selected: "/", loaded: ["/"]) == "/verlierer")
        preloader.pageRendered(in: "/verlierer")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/verlierer"]) == "/charts")
    }

    /// No tabs at all: nothing to preload.
    @Test func noTabsPreloadNothing() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: [], selected: "/", loaded: []) == nil)
    }

    /// The selected tab's page failed after Portfolio rendered: it isn't loading any more, so the rest still preload
    /// (QA Finding 1), whether the Main Operator stays on the error page or goes back to Portfolio.
    @Test(arguments: ["menu", "/charts"])
    func aFailedSelectedTabStillLetsTheRestPreload(selected: String) {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        let loaded: Set<String> = selected == "menu" ? ["/"] : ["/", "/charts"]
        #expect(preloader.next(tabs: tabs, selected: selected, loaded: loaded) == nil)
        preloader.visitFailed(in: selected)
        let first = preloader.next(tabs: tabs, selected: selected, loaded: loaded)
        #expect(first == (selected == "menu" ? "/charts" : "/verlierer"))
        // Back on Portfolio: still going.
        preloader.pageRendered(in: first)
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: loaded.union([first!]))
                == (selected == "menu" ? "/verlierer" : nil))
    }

    /// A failed first page alone is no sign-in: nothing preloads while no page has rendered.
    @Test func aFailedSelectedTabAloneEnablesNothing() {
        var preloader = TabPreloader()
        preloader.visitFailed(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == nil)
    }

    /// "Erneut versuchen" on the failed selected tab loads it again: nothing preloads next to that retry until it
    /// renders or fails.
    @Test func aRetryOnTheFailedTabHoldsBackTheNextPreload() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        preloader.visitFailed(in: "menu")
        preloader.visitStarted(in: "menu")
        #expect(preloader.next(tabs: tabs, selected: "menu", loaded: ["/"]) == nil)
        preloader.visitFailed(in: "menu")
        #expect(preloader.next(tabs: tabs, selected: "menu", loaded: ["/"]) == "/charts")
        preloader.pageRendered(in: "/charts")
        preloader.visitStarted(in: "menu")
        #expect(preloader.next(tabs: tabs, selected: "menu", loaded: ["/", "/charts"]) == nil)
        preloader.pageRendered(in: "menu")
        #expect(preloader.next(tabs: tabs, selected: "menu", loaded: ["/", "/charts"]) == "/verlierer")
    }
}

@Suite("A landed page and the sign-in (AB-1, AB-9)")
struct LandingTests {
    func landing(_ s: String) -> Landing { Landing(URL(string: s)!, base: base) }

    /// The Depot redirects a visit without its session to `/session/new`; that page renders, but proves nothing.
    @Test func theLoginPageIsNotSignedIn() {
        #expect(landing("https://depot.grekko.de/") == .signedIn)
        #expect(landing("https://depot.grekko.de/status?jahr=2025") == .signedIn)
        #expect(landing("https://depot.grekko.de/session/new") == .login)
        #expect(landing("https://depot.grekko.de/session/new?x=1") == .login)
    }

    @Test func aFileOrAnotherSiteSaysNothing() {
        #expect(landing("https://depot.grekko.de/dokumente/1") == .other)
        #expect(landing("https://www.onvista.de/session/new") == .other)
    }
}
