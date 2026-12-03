import Foundation

/// What proves the sign-in (spec AB-9, AM-3): a page that rendered, judged by the URL the web view ended up on, not
/// the one the visit asked for. Access may have redirected it.
public enum SignedIn {
    public static func isShown(by landed: URL, base: URL) -> Bool {
        LinkPolicy.destination(of: landed, base: base) == .app
    }
}
