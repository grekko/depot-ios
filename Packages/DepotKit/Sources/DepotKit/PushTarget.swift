import Foundation

/// What tapping an App-Mitteilung opens (spec AM-1, AM-2): its `path` if it can only be a Depot page, else Status.
public enum PushTarget: Equatable, Sendable {
    case page(String)
    case status

    public init(userInfo: [AnyHashable: Any]) {
        self = Self.validPath(userInfo["path"] as? String).map { .page($0) } ?? .status
    }

    /// A path that can only resolve to the Depot itself: starts with one "/", no backslash, no whitespace.
    public static func validPath(_ path: String?) -> String? {
        guard let path, path.hasPrefix("/"), !path.hasPrefix("//"),
              !path.contains("\\"), !path.contains(where: \.isWhitespace),
              URLComponents(string: path)?.host == nil else { return nil }
        return path
    }

    /// What a tap on the Limitnähe Live Activity opens: Portfolio, the Kursalarm's target (spec LN-6). Besides
    /// `AppLink.widgetAccess` the only link the app takes from outside; anything else is nothing.
    public static let portfolioLink = URL(string: "depot-ios://portfolio")!

    public init?(openURL url: URL) {
        guard url == Self.portfolioLink else { return nil }
        self = .page("/")
    }

    public func url(base: URL) -> URL {
        let path = if case .page(let path) = self { path } else { DepotTab.statusPath }
        return URL(string: path, relativeTo: base)!.absoluteURL
    }
}

/// The widget's one link into the app (spec WA-1): `depot-ios://widget-access` opens the Widget access screen.
public enum AppLink {
    public static let widgetAccess = URL(string: "depot-ios://widget-access")!

    public static func isWidgetAccess(_ url: URL) -> Bool {
        url.scheme == widgetAccess.scheme && url.host() == widgetAccess.host() && (url.path().isEmpty || url.path() == "/")
            && url.query() == nil && url.fragment() == nil
    }
}
