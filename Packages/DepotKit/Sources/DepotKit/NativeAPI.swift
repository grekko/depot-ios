import Foundation

/// The Depot's `/native/*` endpoints (contract: docs/briefs/handoff-depot-native.md). Builds the requests and
/// reads the answers; sending them with the web view's cookies is the app's job.
public struct NativeAPI: Sendable {
    public enum Environment: String, Sendable { case sandbox, production }

    public enum Result: Equatable, Sendable {
        case ok
        /// The Depot's login answered instead of the endpoint (a redirect to `/session/new`, or 401) (AB-10).
        case needsLogin
        case failed(Int?)
    }

    public let base: URL

    public init(base: URL) { self.base = base }

    /// `startToken`: the Limitnähe's push-to-start token (Depot ADR 0025), sent along when the app has one.
    public func registerDevice(apnsToken: Data, environment: Environment, startToken: Data? = nil) -> URLRequest {
        var request = URLRequest(url: URL(string: "/native/devices", relativeTo: base)!.absoluteURL, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var body = ["apns_token": apnsToken.hex, "environment": environment.rawValue]
        body["start_token"] = startToken?.hex
        request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: .sortedKeys)
        return request
    }

    /// Success only when the Depot itself answered 2xx with JSON or no content. A redirect (to the login page; redirects
    /// are not followed), an answer from another host, HTML, 401 or 403 all mean the sign-in is missing.
    public func classify(_ response: HTTPURLResponse?) -> Result {
        guard let response else { return .failed(nil) }
        if response.url?.host() != base.host() { return .needsLogin }
        let status = response.statusCode
        let isJSON = response.value(forHTTPHeaderField: "Content-Type")?.contains("json") ?? false
        switch status {
        case 204: return .ok
        case 200..<300: return isJSON ? .ok : .needsLogin
        case 300..<400, 401, 403: return isJSON ? .failed(status) : .needsLogin
        default: return .failed(status)
        }
    }

    /// A file (PDF, CSV) counts only as a 200 from the Depot that isn't HTML. Another host, a redirect (to the login
    /// page; redirects are not followed), 401, 403 or an HTML page mean the sign-in is missing (DF-3).
    public func classifyDownload(_ response: HTTPURLResponse?) -> Result {
        guard let response else { return .failed(nil) }
        if response.url?.host() != base.host() { return .needsLogin }
        let isHTML = response.value(forHTTPHeaderField: "Content-Type")?.lowercased().contains("html") ?? false
        switch response.statusCode {
        case 200 where !isHTML: return .ok
        case 200, 300..<400, 401, 403: return .needsLogin
        case let status: return .failed(status)
        }
    }
}

extension Data {
    /// APNs tokens as lowercase hex, the form APNs providers send them in.
    public var hex: String { map { String(format: "%02x", $0) }.joined() }
}
