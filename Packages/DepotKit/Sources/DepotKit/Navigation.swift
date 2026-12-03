import Foundation

/// The tab bar's three tabs, each a main page of the Depot with its own Navigator (spec AB-16, ADR 0006). Fixed in
/// the app: a new main page needs an app update to get a tab.
public enum DepotTab: String, CaseIterable, Sendable {
    case portfolio, charts, verlierer

    public var path: String {
        switch self {
        case .portfolio: "/"
        case .charts: "/charts"
        case .verlierer: "/verlierer"
        }
    }

    /// The tab whose page `url` is: same origin, the exact path (`""` is `/`), any query (Jahr, Zeitraum). A page
    /// below a main page (`/charts/<ISIN>`) has no tab: it opens in the current one.
    public init?(url: URL, base: URL) {
        guard LinkPolicy.sameOrigin(url, base) else { return nil }
        let path = url.path().isEmpty ? "/" : url.path()
        guard let tab = Self.allCases.first(where: { $0.path == path }) else { return nil }
        self = tab
    }

    public func url(base: URL) -> URL {
        URL(string: path, relativeTo: base)!.absoluteURL
    }

    /// Whether `top`, the page on the tab's stack, is the tab's own page (any query). Tapping the selected tab brings
    /// the own page back only when it is not (spec AB-20).
    public func isOwnPage(_ top: URL?, base: URL) -> Bool {
        top.flatMap { DepotTab(url: $0, base: base) } == self
    }

    /// Whether a tab whose page is `top` shows `url` already, query included: a link to it only selects the tab, which
    /// keeps the page as it is (spec AB-19).
    public static func isShown(_ url: URL, top: URL?) -> Bool {
        top?.absoluteString == url.absoluteString
    }
}

/// The ☰ menu as the page script reads it from the Depot's `nav.main` (spec AB-17, AB-18): the `.menu-items` links
/// in the Depot's order, minus the tabs' pages, and whether any Prüfung has a problem.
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
    /// `nav.main` has an `.alert-dot`: the ☰ button shows it too.
    public let problems: Bool

    /// The script message's body, `{items: [{title, href, active, dot}], problems}`. Nil when no item is left: a page
    /// without the Depot's nav has no ☰ button.
    public init?(message: Any, base: URL) {
        guard let body = message as? [String: Any], let raw = body["items"] as? [Any] else { return nil }
        let items = raw.compactMap { entry -> Item? in
            guard let entry = entry as? [String: Any],
                  let title = (entry["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
                  let url = (entry["href"] as? String).flatMap(URL.init(string:)),
                  LinkPolicy.sameOrigin(url, base), DepotTab(url: url, base: base) == nil else { return nil }
            return Item(title: title, url: url, active: entry["active"] as? Bool == true, dot: entry["dot"] as? Bool == true)
        }
        guard !items.isEmpty else { return nil }
        self.items = items
        problems = body["problems"] as? Bool == true
    }
}

/// Every tab's ☰ menu, as that tab's own page last reported it (the ticked item belongs to that page), and the problem
/// dot, which the newest page decides for every tab (spec AB-17, AB-18).
public struct DepotMenus: Equatable, Sendable {
    public private(set) var menus: [DepotTab: DepotMenu] = [:]
    /// The newest page's `problems`: the dot on every tab's ☰ button.
    public private(set) var problems = false
    /// The items that carried the dot on the newest page that had one (Status).
    private var dotPaths: Set<String> = []

    public init() {}

    /// Takes the menu `tab`'s page reported (nil: a page without the Depot's nav). Returns the tabs whose ☰ changed:
    /// a page that reloads itself sends the same menu again, and rebuilding its button would close an open ☰.
    public mutating func take(_ menu: DepotMenu?, from tab: DepotTab) -> [DepotTab] {
        let before = self
        menus[tab] = menu
        if let menu {
            problems = menu.problems
            let dotted = Set(menu.items.filter(\.dot).map { $0.url.path() })
            if !dotted.isEmpty { dotPaths = dotted }
        }
        let dotChanged = problems != before.problems || dotPaths != before.dotPaths
        return DepotTab.allCases.filter { dotChanged || menus[$0] != before.menus[$0] }
    }

    /// Whether `item` shows the orange dot in the menu.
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
