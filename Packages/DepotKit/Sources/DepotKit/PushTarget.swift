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

    public func url(base: URL) -> URL {
        let path = if case .page(let path) = self { path } else { "/status" }
        return URL(string: path, relativeTo: base)!.absoluteURL
    }

    /// Whether `url`, the page on top, already is this target (spec AM-6): same origin, path (`""` is `/`, the
    /// Navigator's start location against Turbo's Portfolio URL) and query, as Hotwire compares them by default.
    public func isShown(at url: URL, base: URL) -> Bool {
        let target = self.url(base: base)
        func path(_ u: URL) -> String { u.path().isEmpty ? "/" : u.path() }
        return LinkPolicy.sameOrigin(url, target) && path(url) == path(target) && url.query() == target.query()
    }
}
