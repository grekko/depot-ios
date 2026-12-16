import Foundation

/// A URLSession delegate that never follows a redirect, so the caller sees the 3xx itself (the app's native calls, a
/// widget on a host still behind Access) and no header, the bearer token included, travels to a redirect target
/// (spec widget.md, decision 6).
final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? { nil }
}
