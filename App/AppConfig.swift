import DepotKit
import Foundation

/// Where the app points. Release builds always use depot.grekko.de; Debug builds can be pointed at the local stub
/// (`bin/stub-server`) with `xcrun simctl spawn <udid> defaults write de.grekko.depot-ios baseURL http://127.0.0.1:<port>`.
enum AppConfig {
    static let base: URL = debugBase ?? URL(string: "https://depot.grekko.de")!
    static let loginURL = base.appending(path: LinkPolicy.loginPath)
    static let api = NativeAPI(base: base)

    #if DEBUG
    static let environment = NativeAPI.Environment.sandbox
    #else
    static let environment = NativeAPI.Environment.production
    #endif

    static func destination(of url: URL) -> LinkPolicy.Destination {
        LinkPolicy.destination(of: url, base: base)
    }

    static func landing(of url: URL) -> Landing {
        Landing(url, base: base)
    }
}
