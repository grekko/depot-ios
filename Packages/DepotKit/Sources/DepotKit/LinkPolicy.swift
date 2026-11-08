import Foundation

/// Where a link opens (spec AB-1, AB-8, DF-1, DF-2): Depot pages in Hotwire, its Cloudflare Access login in the
/// app's own web view, PDFs and the CSV export in a native preview, every other site outside the app.
public enum LinkPolicy {
    public enum Destination: Equatable, Sendable {
        case app
        /// The Access login, shown in the app's own login web view rather than a Hotwire screen.
        case accessLogin
        /// A file the app downloads with its cookies and previews (`/dokumente/:id`, `*.csv`).
        case file
        case external
    }

    /// The Cloudflare Access team domain that serves the login of depot.grekko.de.
    public static let access = URL(string: "https://grekko.cloudflareaccess.com")!

    public static func destination(of url: URL, base: URL, access: URL = access) -> Destination {
        if sameOrigin(url, base) {
            let path = url.path()
            if path.hasPrefix("/cdn-cgi/access/") { return .accessLogin }
            if path.hasPrefix("/dokumente/") || path.hasSuffix(".csv") { return .file }
            return .app
        }
        if sameOrigin(url, access) { return .accessLogin }
        return .external
    }

    static func sameOrigin(_ a: URL, _ b: URL) -> Bool {
        a.scheme == b.scheme && a.host() == b.host() && a.port == b.port
    }
}
