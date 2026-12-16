import Foundation
import Security

public enum WidgetAccess {
    /// What the clipboard held: exactly one non-empty line is the bearer token; anything else is nothing (WA-2, WA-3).
    public static func parse(_ text: String?) -> String? {
        let lines = (text ?? "").split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.count == 1 ? lines[0] : nil
    }
}

/// The Keychain queries of spec widget.md, decision 1: one generic-password item in the group both targets'
/// entitlements name. The app and the extension pass the group with its team prefix (`KeychainAccessGroup` in their
/// Info.plist).
public struct Keychain: Sendable {
    public static let service = "de.grekko.depot-ios.widget"
    public static let account = "api-token"
    public let accessGroup: String

    public init(accessGroup: String) { self.accessGroup = accessGroup }

    var base: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: Self.service,
         kSecAttrAccount as String: Self.account,
         kSecAttrAccessGroup as String: accessGroup,
         kSecUseDataProtectionKeychain as String: true]
    }

    /// For `SecItemCopyMatching`.
    var readQuery: [String: Any] {
        base.merging([kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]) { $1 }
    }

    /// For `SecItemUpdate`, with `base` as the query: the value and its accessibility. After the first unlock, so a
    /// background refresh while the iPhone is locked still reads it; this device only, so it stays out of backups
    /// and iCloud Keychain (WA-5).
    func updateAttributes(_ value: String) -> [String: Any] {
        [kSecValueData as String: Data(value.utf8),
         kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
    }

    /// For `SecItemAdd`, when the update found no item.
    func addQuery(_ value: String) -> [String: Any] {
        base.merging(updateAttributes(value)) { $1 }
    }

    /// Writes `value` (update, else add). Returns the `OSStatus` of the last call.
    @discardableResult
    public func write(_ value: String) -> OSStatus {
        let status = SecItemUpdate(base as CFDictionary, updateAttributes(value) as CFDictionary)
        guard status == errSecItemNotFound else { return status }
        return SecItemAdd(addQuery(value) as CFDictionary, nil)
    }

    public var apiToken: String? {
        var result: AnyObject?
        guard SecItemCopyMatching(readQuery as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
