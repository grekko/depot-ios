import Foundation
import Testing
@testable import DepotKit

@Suite("Signed in (AB-9, AM-3)")
struct SignedInTests {
    let base = URL(string: "https://depot.grekko.de")!

    @Test(arguments: [
        ("https://depot.grekko.de/", true),
        ("https://depot.grekko.de/trades?jahr=2024", true),
        ("https://grekko.cloudflareaccess.com/cdn-cgi/access/login/depot.grekko.de", false),
        ("https://depot.grekko.de/cdn-cgi/access/authorized?token=x", false),
        ("https://www.onvista.de/", false),
        ("about:blank", false),
    ])
    func onlyARenderedDepotPageMeansSignedIn(landed: String, signedIn: Bool) {
        #expect(SignedIn.isShown(by: URL(string: landed)!, base: base) == signedIn)
    }
}
