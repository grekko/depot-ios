#if DEBUG
import Foundation

// Debug-only (excluded from Release by EXCLUDED_SOURCE_FILE_NAMES "Debug*.swift"). Read from UserDefaults, so
// `defaults write` survives a launch from a notification, which drops launch arguments.
extension AppConfig {
    /// `baseURL http://localhost:<port>`: the stub server instead of depot.grekko.de.
    static var debugBase: URL? { UserDefaults.standard.string(forKey: "baseURL").flatMap(URL.init(string:)) }

    /// The stub plays Cloudflare Access on 127.0.0.1 at the same port (`bin/stub-server`).
    static var debugAccess: URL? {
        guard let base = debugBase, base.host() == "localhost" else { return nil }
        return URL(string: "http://127.0.0.1:\(base.port ?? 80)")
    }
}
#endif
