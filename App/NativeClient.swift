import DepotKit
import Foundation
import WebKit

/// Sends native requests with the web views' cookies (the Depot's session cookie; spec AB-9, AB-10, DF-1).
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

    /// Redirects are not followed, so a missing session shows as a redirect, not as the login page's HTML.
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
            var keep = false
            defer { if !keep { try? FileManager.default.removeItem(at: file) } }
            guard let http = response as? HTTPURLResponse else { return .failed }
            let result = AppConfig.api.classifyDownload(http)
            log.info("download \(url.path(), privacy: .public) → \(String(describing: result), privacy: .public)")
            switch result {
            case .ok:
                keep = true
                return .ok(file, http)
            case .needsLogin: return .needsLogin
            case .failed: return .failed
            }
        } catch {
            log.error("download \(url.path(), privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
            return .failed
        }
    }
}

private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? { nil }
}
