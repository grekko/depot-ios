import DepotKit
import Foundation

extension Keychain {
    /// The group both targets' entitlements name, read from their Info.plist (`KeychainAccessGroup`), which carries
    /// the team prefix Xcode fills in (spec widget.md, decision 1).
    static let shared = Keychain(accessGroup: Bundle.main.object(forInfoDictionaryKey: "KeychainAccessGroup") as? String ?? "")
}
