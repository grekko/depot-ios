import Foundation

/// Where a link opens (spec AB-1, AB-8, DF-1, DF-2): Depot pages in Hotwire, its own login page in the app's own web
/// view, PDFs and the CSV export in a native preview, every other site in a Safari sheet inside the app.
public enum LinkPolicy {
    public enum Destination: Equatable, Sendable {
        case app
        /// The Depot's own login page (`/session/new`, Depot ADR 0032), shown by the login screen rather than in a tab.
        case login
        /// A file the app downloads with its cookies and previews (`/dokumente/:id`, `*.csv`).
        case file
        /// Another site: http(s) in a Safari sheet over the current page, `mailto:` and `tel:` in their system app.
        case external
    }

    public static let loginPath = "/session/new"

    public static func destination(of url: URL, base: URL) -> Destination {
        guard sameOrigin(url, base) else { return .external }
        let path = url.path()
        if path == loginPath { return .login }
        if path.hasPrefix("/dokumente/") || path.hasSuffix(".csv") { return .file }
        return .app
    }

    static func sameOrigin(_ a: URL, _ b: URL) -> Bool {
        a.scheme == b.scheme && a.host() == b.host() && a.port == b.port
    }
}
