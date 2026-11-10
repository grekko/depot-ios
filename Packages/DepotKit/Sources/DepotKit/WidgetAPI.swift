import Foundation

/// The Positionen-Widget's request to the Widget-API and how it reads the answer. Unlike `/native/*`, this path sits
/// outside Cloudflare Access and Basic Auth: the Schlüssel (the Depot's Widget-Token) is all it sends.
public struct WidgetAPI: Sendable {
    public enum Outcome: Equatable, Sendable {
        case summary(WidgetSummary)
        /// 401, or no Schlüssel set: "Schlüssel fehlt oder falsch".
        case needsKey
        /// 429, 5xx, offline, or something other than the Depot answered: keep showing the last good entry.
        case keepLast
    }

    public let base: URL

    public init(base: URL) { self.base = base }

    /// Nil when the Schlüssel is empty: nothing to send. Trims what a paste brings along.
    public func request(key: String?) -> URLRequest? {
        guard let key = key?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty else { return nil }
        var request = URLRequest(url: URL(string: "/api/v1/widget", relativeTo: base)!.absoluteURL, timeoutInterval: 15)
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    public func outcome(data: Data?, response: URLResponse?) -> Outcome {
        guard let http = response as? HTTPURLResponse, http.url?.host() == base.host() else { return .keepLast }
        if http.statusCode == 401 { return .needsKey }
        guard http.statusCode == 200, let data, let summary = try? WidgetSummary.decode(data) else { return .keepLast }
        return .summary(summary)
    }
}
