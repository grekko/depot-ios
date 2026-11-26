import Foundation

/// Where a link opens (spec AB-1, AB-8, DF-1, DF-2): Depot pages in Hotwire, its Cloudflare Access login in the
/// app's own web view, PDFs and the CSV export in a native preview, every other site in a Safari sheet inside the app.
public enum LinkPolicy {
    public enum Destination: Equatable, Sendable {
        case app
        /// The Access login, shown in the app's own login web view rather than a Hotwire screen.
        case accessLogin
        /// A file the app downloads with its cookies and previews (`/dokumente/:id`, `*.csv`).
        case file
        /// Another site: http(s) in a Safari sheet over the current page, `mailto:` and `tel:` in their system app.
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
        if isAccessHop(url, base: base) { return .accessLogin }
        return .external
    }

    /// Access's own steps (`/cdn-cgi/access/…`) on a sibling host of the Depot (another domain of the same Access
    /// application, e.g. portainer.grekko.de), over https: they set the Access cookie and redirect onward.
    static func isAccessHop(_ url: URL, base: URL) -> Bool {
        guard url.scheme == "https", let host = url.host(), let baseHost = base.host(),
              url.path().hasPrefix("/cdn-cgi/access/") else { return false }
        let parent = baseHost.split(separator: ".").suffix(2).joined(separator: ".")
        return host == parent || host.hasSuffix("." + parent)
    }

    static func sameOrigin(_ a: URL, _ b: URL) -> Bool {
        a.scheme == b.scheme && a.host() == b.host() && a.port == b.port
    }
}
