import Foundation

/// A tab of the app's tab bar, one link of the Depot's top navigation (`nav.main > a`), each with its own Navigator
/// (spec AB-16, ADR 0007). Its path is its identity; the title is the web's text.
public struct DepotTab: Hashable, Codable, Sendable {
    public let path: String
    public let title: String

    public init(path: String, title: String) {
        self.path = path
        self.title = title
    }

    /// The tabs before any page has been read: the Depot's three.
    public static let initial = [DepotTab(path: "/", title: "Portfolio"), DepotTab(path: "/charts", title: "Charts"),
                                 DepotTab(path: "/verlierer", title: "Losers")]

    /// The page script's `tabs: [{title, href}]` in the Depot's order, one per path. Nil when none is left: a page
    /// without the Depot's nav leaves the tabs as they are.
    public static func list(message: Any, base: URL) -> [DepotTab]? {
        guard let raw = (message as? [String: Any])?["tabs"] as? [Any] else { return nil }
        var seen: Set<String> = []
        let tabs = raw.compactMap { $0 as? [String: Any] }.compactMap { entry -> DepotTab? in
            // `//…` would resolve to another host.
            guard let (title, url) = link(entry, base: base), case let path = path(of: url), !path.hasPrefix("//"),
                  seen.insert(path).inserted else { return nil }
            return DepotTab(path: path, title: title)
        }
        return tabs.isEmpty ? nil : tabs
    }

    /// The list the last page had, so the tab bar is complete before the first page loads.
    public static func stored(in defaults: UserDefaults) -> [DepotTab] {
        let tabs = defaults.data(forKey: "tabs").flatMap { try? JSONDecoder().decode([DepotTab].self, from: $0) }
        return tabs.flatMap { $0.isEmpty ? nil : $0 } ?? initial
    }

    public static func store(_ tabs: [DepotTab], in defaults: UserDefaults) {
        defaults.set(try? JSONEncoder().encode(tabs), forKey: "tabs")
    }

    /// A message's link: a title that isn't blank, and an absolute URL of the Depot.
    static func link(_ entry: [String: Any], base: URL) -> (title: String, url: URL)? {
        guard let title = (entry["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
              let url = (entry["href"] as? String).flatMap(URL.init(string:)),
              LinkPolicy.sameOrigin(url, base) else { return nil }
        return (title, url)
    }

    static func path(of url: URL) -> String {
        url.path().isEmpty ? "/" : url.path()
    }

    public func url(base: URL) -> URL {
        URL(string: path, relativeTo: base)!.absoluteURL
    }

    /// Whether a tab whose page is `top` shows `url` already, query included, the fragment not: a link to it only
    /// selects the tab, which keeps the page as it is, scrolled to the fragment's row if it has one (spec AB-19).
    public static func isShown(_ url: URL, top: URL?) -> Bool {
        top.map(withoutFragment) == withoutFragment(url)
    }

    private static func withoutFragment(_ url: URL) -> String {
        url.absoluteString.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0].description
    }
}

extension [DepotTab] {
    /// The web tab whose page `url` is: same origin, the exact path (`""` is `/`), any query (Jahr, Zeitraum). Nil: the
    /// page opens under ☰, also one below a main page (`/charts/<ISIN>`) (spec AB-17, ADR 0008).
    public func tab(for url: URL, base: URL) -> DepotTab? {
        guard LinkPolicy.sameOrigin(url, base) else { return nil }
        return first { $0.path == DepotTab.path(of: url) }
    }
}

/// The ☰ menu as the page script reads it from the Depot's `nav.main` (spec AB-17, AB-18): the `.menu-items` links
/// in the Depot's order and whether any Prüfung has a problem. Stored whole; the tabs' pages are left out when the list
/// shows, since the tabs may change in between.
public struct DepotMenu: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public let title: String
        public let url: URL
        /// The page on screen (`.active`).
        public let active: Bool
        /// The link carries the Depot's problem dot (Status).
        public let dot: Bool
    }

    public let items: [Item]
    /// `nav.main` has an `.alert-dot`: the ☰ tab shows it too.
    public let problems: Bool

    /// The script message's body, `{items: [{title, href, active, dot}], problems}`. Nil when no item is left: a page
    /// without the Depot's nav.
    public init?(message: Any, base: URL) {
        guard let body = message as? [String: Any], let raw = body["items"] as? [Any] else { return nil }
        let items = raw.compactMap { $0 as? [String: Any] }.compactMap { entry -> Item? in
            guard let (title, url) = DepotTab.link(entry, base: base) else { return nil }
            return Item(title: title, url: url, active: entry["active"] as? Bool == true, dot: entry["dot"] as? Bool == true)
        }
        guard !items.isEmpty else { return nil }
        self.items = items
        problems = body["problems"] as? Bool == true
    }

    /// The items the list shows: a link to a tab's page is left out of the ☰ (ADR 0008).
    public func items(without tabs: [DepotTab], base: URL) -> [Item] {
        items.filter { tabs.tab(for: $0.url, base: base) == nil }
    }
}

/// The ☰ menu each Navigator's page last reported (the ticked item and the Jahr belong to that page), and the problem
/// dot, which the newest page decides (spec AB-17, AB-18).
public struct DepotMenus: Equatable, Sendable {
    private var menus: [String: DepotMenu] = [:]  // by the Navigator's tab identifier
    /// The newest menu any page reported: the list for a page that reported none (an error page).
    private var newest: DepotMenu?
    /// The newest page's `problems`: the dot on the ☰ tab.
    public private(set) var problems = false
    /// The items that carried the dot on the newest page that had one (Status).
    private var dotPaths: Set<String> = []

    public init() {}

    /// Takes the menu the page in the tab `key` reported (nil: a page without the Depot's nav).
    public mutating func take(_ menu: DepotMenu?, from key: String) {
        menus[key] = menu
        guard let menu else { return }
        newest = menu
        problems = menu.problems
        let dotted = Set(menu.items.filter(\.dot).map { $0.url.path() })
        if !dotted.isEmpty { dotPaths = dotted }
    }

    /// The list the ☰ tab opens over the tab `key`: that page's items, else the newest; nil before any page reported one.
    public func list(for key: String, tabs: [DepotTab], base: URL) -> [DepotMenu.Item]? {
        (menus[key] ?? newest).map { $0.items(without: tabs, base: base) }.flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Whether `item` shows the orange dot in the list.
    public func dot(_ item: DepotMenu.Item) -> Bool {
        problems && dotPaths.contains(item.url.path())
    }
}

/// An App-Mitteilung's target, held until a page has loaded signed in (spec AM-3): through the Access login, and while
/// the Basic sheet is up. The newest App-Mitteilung wins.
public struct HeldTarget: Equatable, Sendable {
    public private(set) var url: URL?
    /// The app has routed it (the tab bar is up): it is loading, so another page's load doesn't open it again.
    private var isRouted = false

    public init() {}

    /// Held and not routed yet: it opens once the Basic sheet is answered and a page has loaded.
    public var waiting: Bool { url != nil && !isRouted }

    public mutating func hold(_ url: URL) {
        self.url = url
        isRouted = false
    }

    /// The app routed the held target, from the App-Mitteilung itself or from a new tab bar after the Access login.
    public mutating func routed() {
        isRouted = url != nil
    }

    /// A page finished loading signed in. Returns the held target when it must open now: not when that page was it,
    /// not while it is loading already, and not while the Basic sheet is up, since opening would take the sheet away
    /// unanswered.
    public mutating func pageLoaded(_ loaded: URL, sheetUp: Bool) -> URL? {
        guard let url else { return nil }
        if url == loaded {
            self.url = nil
            return nil
        }
        guard !sheetUp, !isRouted else { return nil }
        self.url = nil
        return url
    }
}

/// What the app does with a visit Hotwire proposes (`handle(proposal:)`), in this order (spec AB-17, AB-19, AB-23).
public enum ProposalRoute: Equatable, Sendable {
    /// Hotwire opens it: a page of this tab, or a sheet's page (modal context) as the sheet.
    case accept
    /// „Fertig“ in a sheet closes it and reloads the page behind. Hotwire screenshots a page only when it is left, and a
    /// sheet doesn't leave it, so the page would show blank until the reload has rendered (G-HSHEET-3).
    case screenshotAndAccept
    /// A link out of a sheet (Status, from a refused Vorschau) closes it first, then goes where any link goes: Hotwire
    /// would push the page onto the one behind the sheet, and a tab switch would leave the sheet standing.
    case closeThenGo
    /// A page of another tab, or one that shows under ☰, goes there (ADR 0008).
    case go

    /// - Parameters:
    ///   - refresh: the proposal's presentation is refresh (`/refresh_historical_location`, from „Fertig“).
    ///   - modal: its context is modal (`/exit-orders/…`). Only the default context is routed: a sheet's page is no
    ///     web tab's, so it would go under ☰ instead of opening as the sheet the path configuration makes of it.
    ///   - presented: something is presented over the tab bar (the sheet).
    ///   - sameTab: the page shows in the proposing navigator's tab.
    public init(refresh: Bool, modal: Bool, presented: Bool, sameTab: Bool) {
        if refresh { self = .screenshotAndAccept }
        else if modal { self = .accept }
        else if presented { self = .closeThenGo }
        else if !sameTab { self = .go }
        else { self = .accept }
    }
}

/// Preloads the other web tabs' pages one at a time once a signed-in page has rendered and the selected tab's page has
/// rendered or failed (spec AB-16, ADR 0009). A tab that already has a page (the selected one, one a route or tap started, or one already preloaded) is
/// skipped; the ☰ tab is never in `tabs` and is never preloaded.
public struct TabPreloader: Equatable, Sendable {
    /// Tabs (☰ included) whose page has rendered signed in.
    private var rendered: Set<String> = []
    /// Tabs whose last visit failed: not loading any more, but no proof of sign-in either.
    private var settled: Set<String> = []
    private var inFlight: String?
    private var attempted: Set<String> = []

    public init() {}

    /// A signed-in page rendered in `key` (nil for a modal sheet). If `key` was the in-flight preload, clears it so the
    /// next tab can start.
    public mutating func pageRendered(in key: String?) {
        guard let key else { return }
        rendered.insert(key)
        settled.remove(key)
        if key == inFlight { inFlight = nil }
    }

    /// A visit in `key` failed. Never enables preloading (a failed first page hasn't proved sign-in), but the tab no
    /// longer counts as loading for the selected-tab gate; if `key` was the in-flight preload, clears it so the
    /// remaining tabs can still preload.
    public mutating func visitFailed(in key: String?) {
        guard let key else { return }
        settled.insert(key)
        if key == inFlight { inFlight = nil }
    }

    /// A failed tab loads again ("Erneut versuchen"): it counts as loading until it renders or fails, so no preload
    /// starts next to it.
    public mutating func visitStarted(in key: String?) {
        guard let key else { return }
        settled.remove(key)
    }

    /// Returns the next web tab path to preload, in `tabs` order, or nil while no page has rendered, the `selected`
    /// tab's page is still loading (a tab tapped, routed or retried: one request at a time; one that failed isn't), an App-Mitteilung is `holding` to be
    /// routed (its tab would be preloaded, then routed again), the Basic sheet is up, a preload is already running, or
    /// every tab in `tabs` already has a page or was attempted.
    public mutating func next(tabs: [DepotTab], selected: String, loaded: Set<String>, sheetUp: Bool = false,
                              holding: Bool = false) -> String? {
        let paths = Set(tabs.map(\.path))
        attempted.formIntersection(paths)
        if let current = inFlight, !paths.contains(current) { inFlight = nil }
        guard !rendered.isEmpty, rendered.contains(selected) || settled.contains(selected), !holding, !sheetUp, inFlight == nil else { return nil }
        guard let tab = tabs.first(where: { !loaded.contains($0.path) && !attempted.contains($0.path) }) else {
            return nil
        }
        inFlight = tab.path
        attempted.insert(tab.path)
        return tab.path
    }
}
