import Foundation

/// The pure parts of the Anmeldung (ADR 0002): which auth challenge gets the native Basic Auth sheet, and how long
/// the Access cookie lives.
public enum Anmeldung {
    /// Only the Depot's own HTTP Basic challenge gets the sheet; server trust and any other host keep the default.
    public static func isBasicChallenge(host: String, method: String, base: URL) -> Bool {
        method == NSURLAuthenticationMethodHTTPBasic && host == base.host()
    }

    /// A Turbo visit (a fetch, no challenge) that got 401 needs the sheet, then a reload as a cold boot.
    public static func needsBasicLogin(statusCode: Int) -> Bool { statusCode == 401 }

    /// The `exp` of a JWT such as `CF_Authorization`: the end of the Access session.
    public static func jwtExpiry(_ token: String) -> Date? {
        let parts = token.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
        guard let data = Data(base64Encoded: payload),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let exp = json["exp"] as? TimeInterval else { return nil }
        return Date(timeIntervalSince1970: exp)
    }
}
