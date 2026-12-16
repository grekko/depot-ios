import Foundation

/// The Positionen-Widget's request to the Widget-API and how it reads the answer (docs/spec/widget.md). Unlike
/// `/native/*`, this path needs no sign-in (no session cookie): the widget's bearer token alone is what it sends, read
/// from the shared Keychain (`Keychain`), never a widget parameter.
public struct WidgetAPI: Sendable {
    public enum Outcome: Equatable, Sendable {
        case summary(WidgetSummary)
        /// No token, 401 (a wrong one), 403 or a 3xx (the host is still behind Access): "Zugang fehlt" (PW-2).
        case needsAccess
        /// 429, 5xx, offline, HTML or another host answered: keep showing the last good entry (PW-3).
        case keepLast
    }

    public let base: URL

    public init(base: URL) { self.base = base }

    /// Nil when there is no token: nothing to send. Trims what a paste brings along.
    public func request(_ token: String?) -> URLRequest? {
        guard let token = token?.trimmingCharacters(in: .whitespacesAndNewlines), !token.isEmpty else { return nil }
        var request = URLRequest(url: URL(string: "/api/v1/widget", relativeTo: base)!.absoluteURL, timeoutInterval: 15)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    /// Only an answer from the base URL's host counts; the caller doesn't follow redirects (`NoRedirects`), so a 3xx
    /// arrives here. The Content-Type check keeps an HTML page away from the decoder.
    public func outcome(data: Data?, response: URLResponse?) -> Outcome {
        guard let http = response as? HTTPURLResponse, http.url?.host() == base.host() else { return .keepLast }
        if [401, 403].contains(http.statusCode) || (300..<400).contains(http.statusCode) { return .needsAccess }
        let isJSON = http.value(forHTTPHeaderField: "Content-Type")?.contains("json") ?? false
        guard http.statusCode == 200, isJSON, let data, let summary = try? WidgetSummary.decode(data) else { return .keepLast }
        return .summary(summary)
    }
}
