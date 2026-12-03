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
