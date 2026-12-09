import DepotKit
import Foundation
import WebKit

/// Sends native requests with the web views' cookies (`CF_Authorization`, `depot_auth`; spec AB-9, AB-10, DF-1).
enum NativeClient {
    /// The request with the Depot's cookies from the web views' data store; `HTTPCookieStorage` may not have them.
    @MainActor
    static func withCookies(_ request: URLRequest) async -> URLRequest {
        var request = request
        guard let host = request.url?.host() else { return request }
        let cookies = await WKWebsiteDataStore.default().httpCookieStore.allCookies().filter {
            let domain = $0.domain.hasPrefix(".") ? String($0.domain.dropFirst()) : $0.domain
            return host == domain || host.hasSuffix("." + domain)
        }
        HTTPCookie.requestHeaderFields(with: cookies).forEach { request.setValue($1, forHTTPHeaderField: $0) }
        request.httpShouldHandleCookies = false
        return request
    }

    /// Redirects are not followed, so an expired Access session shows as a redirect, not as Access's login page.
    @MainActor
    static func send(_ request: URLRequest) async -> NativeAPI.Result {
        let request = await withCookies(request)
        do {
            let (_, response) = try await URLSession.shared.data(for: request, delegate: NoRedirects())
            let result = AppConfig.api.classify(response as? HTTPURLResponse)
            log.info("\(request.httpMethod ?? "", privacy: .public) \(request.url?.path() ?? "", privacy: .public) → \(String(describing: result), privacy: .public)")
            return result
        } catch {
            log.error("\(request.url?.path() ?? "", privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
            return .failed(nil)
        }
    }

    enum Download {
        case ok(URL, HTTPURLResponse)
        case needsLogin
        case failed
    }

    /// A file (PDF, CSV) with the cookies, classified by DepotKit (spec DF-3). Network errors are `.failed`.
    @MainActor
    static func download(_ url: URL) async -> Download {
        let request = await withCookies(URLRequest(url: url, timeoutInterval: 60))
        do {
            let (file, response) = try await URLSession.shared.download(for: request, delegate: NoRedirects())
            guard let http = response as? HTTPURLResponse else {
                try? FileManager.default.removeItem(at: file)
                return .failed
            }
            let result = AppConfig.api.classifyDownload(http)
            log.info("download \(url.path(), privacy: .public) → \(String(describing: result), privacy: .public)")
            switch result {
            case .ok: return .ok(file, http)
            case .needsLogin:
                try? FileManager.default.removeItem(at: file)
                return .needsLogin
            case .failed:
                try? FileManager.default.removeItem(at: file)
                return .failed
            }
        } catch {
            log.error("download \(url.path(), privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
            return .failed
        }
    }

    /// Cloudflare's docs don't say whether `CF_Authorization` is persistent. If it arrives without an expiry, WebKit
    /// would drop it when the app quits; store it again with the `exp` of its JWT (spec AB-4).
    @MainActor
    static func keepAccessCookie() async {
        let store = WKWebsiteDataStore.default().httpCookieStore
        for cookie in await store.allCookies() where cookie.name == "CF_Authorization" && cookie.expiresDate == nil {
            guard let expiry = Anmeldung.jwtExpiry(cookie.value), var properties = cookie.properties else { continue }
            properties[.expires] = expiry
            properties.removeValue(forKey: .discard)
            if let persistent = HTTPCookie(properties: properties) {
                await store.setCookie(persistent)
                log.info("CF_Authorization kept until \(expiry, privacy: .public)")
            }
        }
    }
}

private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? { nil }
}
