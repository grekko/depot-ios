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
        let tabs = raw.compactMap { entry -> DepotTab? in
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
    static func link(_ entry: Any, base: URL) -> (title: String, url: URL)? {
        guard let entry = entry as? [String: Any],
              let title = (entry["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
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

    /// Whether `top`, the page on the tab's stack, is the tab's own page (any query). Tapping the selected tab brings
    /// the own page back only when it is not (spec AB-20).
    public func isOwnPage(_ top: URL?, base: URL) -> Bool {
        top.flatMap { [self].tab(for: $0, base: base) } != nil
    }

    /// Whether a tab whose page is `top` shows `url` already, query included: a link to it only selects the tab, which
    /// keeps the page as it is (spec AB-19).
    public static func isShown(_ url: URL, top: URL?) -> Bool {
        top?.absoluteString == url.absoluteString
    }
}

extension [DepotTab] {
    /// The tab whose page `url` is: same origin, the exact path (`""` is `/`), any query (Jahr, Zeitraum). A page
    /// below a main page (`/charts/<ISIN>`) has no tab: it opens in the current one.
    public func tab(for url: URL, base: URL) -> DepotTab? {
        guard LinkPolicy.sameOrigin(url, base) else { return nil }
        return first { $0.path == DepotTab.path(of: url) }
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

    /// The script message's body, `{items: [{title, href, active, dot}], problems}`, without the pages of `tabs`. Nil
    /// when no item is left: a page without the Depot's nav has no ☰ button.
    public init?(message: Any, base: URL, tabs: [DepotTab]) {
        guard let body = message as? [String: Any], let raw = body["items"] as? [Any] else { return nil }
        let items = raw.compactMap { entry -> Item? in
            guard let (title, url) = DepotTab.link(entry, base: base), tabs.tab(for: url, base: base) == nil,
                  let entry = entry as? [String: Any] else { return nil }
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
    public private(set) var menus: [String: DepotMenu] = [:]  // by the tab's path
    /// The newest page's `problems`: the dot on every tab's ☰ button.
    public private(set) var problems = false
    /// The items that carried the dot on the newest page that had one (Status).
    private var dotPaths: Set<String> = []

    public init() {}

    /// Takes the menu the page of the tab at `path` reported (nil: a page without the Depot's nav). Returns the paths of
    /// the tabs whose ☰ changed: a page that reloads itself sends the same menu again, and rebuilding its button would
    /// close an open ☰.
    public mutating func take(_ menu: DepotMenu?, from path: String) -> Set<String> {
        let before = self
        menus[path] = menu
        if let menu {
            problems = menu.problems
            let dotted = Set(menu.items.filter(\.dot).map { $0.url.path() })
            if !dotted.isEmpty { dotPaths = dotted }
        }
        let dotChanged = problems != before.problems || dotPaths != before.dotPaths
        return Set(menus.keys).union(before.menus.keys).filter { dotChanged || menus[$0] != before.menus[$0] }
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
