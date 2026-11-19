import DepotKit
import Foundation
import Testing

let base = URL(string: "https://depot.grekko.de")!
let repo = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()

/// The payload files in docs/spec/payloads, which also feed `xcrun simctl push`.
func payload(_ name: String) throws -> [AnyHashable: Any] {
    let url = repo.appending(path: "docs/spec/payloads/\(name).apns")
    return try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [AnyHashable: Any]
}

func response(_ status: Int, url: URL = base, type: String? = nil, headers: [String: String] = [:]) -> HTTPURLResponse {
    var fields = headers
    fields["Content-Type"] = type
    return HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: fields)!
}

@Suite("Where a link opens (AB-1, AB-8, DF-1, DF-2)")
struct LinkPolicyTests {
    func dest(_ s: String) -> LinkPolicy.Destination { LinkPolicy.destination(of: URL(string: s)!, base: base) }

    @Test func depotPagesStayInTheApp() {
        #expect(dest("https://depot.grekko.de/") == .app)
        #expect(dest("https://depot.grekko.de/trades?jahr=2025") == .app)
        #expect(dest("https://depot.grekko.de/wertpapiere/DE0007164600") == .app)
    }

    @Test func accessLoginInTheAppsOwnWebView() {
        #expect(dest("https://grekko.cloudflareaccess.com/cdn-cgi/access/login/depot.grekko.de?redirect_url=%2F") == .accessLogin)
        #expect(dest("https://depot.grekko.de/cdn-cgi/access/authorized?token=x") == .accessLogin)
    }

    /// depot.grekko.de shares its Access application with portainer.grekko.de; after the PIN, Access sets its
    /// cookie through the application's first domain. That hop must stay in the login web view, not open Safari.
    @Test func accessHopsThroughSiblingDomainsStayInTheLogin() {
        #expect(dest("https://portainer.grekko.de/cdn-cgi/access/authorized?nonce=815865") == .accessLogin)
        #expect(dest("https://portainer.grekko.de/") == .external)
        #expect(dest("https://evilgrekko.de/cdn-cgi/access/authorized") == .external)
        #expect(dest("http://portainer.grekko.de/cdn-cgi/access/authorized") == .external)
    }

    @Test func pdfsAndCSVOpenNatively() {
        #expect(dest("https://depot.grekko.de/dokumente/12") == .file)
        #expect(dest("https://depot.grekko.de/trades.csv?jahr=alle&seite=alle") == .file)
    }

    @Test func otherHostsLeaveTheApp() {
        #expect(dest("https://www.tradegate.de/") == .external)
        #expect(dest("http://depot.grekko.de/") == .external)
        #expect(dest("https://depot.grekko.de.evil.com/dokumente/1") == .external)
    }
}

@Suite("App-Mitteilung target (AM-1, AM-2)")
struct PushTargetTests {
    @Test func pathOpensThePage() throws {
        #expect(PushTarget(userInfo: try payload("status")) == .page("/status"))
        #expect(PushTarget(userInfo: try payload("trades")) == .page("/trades?jahr=alle"))
    }

    @Test func foreignPathOpensStatus() throws {
        #expect(PushTarget(userInfo: try payload("foreign-path")) == .status)
    }

    @Test(arguments: ["//example.com", "https://example.com/", "status", "", "/\\example.com", "javascript:alert(1)", " /x"])
    func invalidPathsOpenStatus(path: String) {
        #expect(PushTarget.validPath(path) == nil)
        #expect(PushTarget(userInfo: ["path": path]) == .status)
    }

    @Test func nothingOpensStatus() {
        #expect(PushTarget(userInfo: [:]) == .status)
        #expect(PushTarget.status.url(base: base).absoluteString == "https://depot.grekko.de/status")
    }

    @Test func kursalarmOpensPortfolio() throws {
        let target = PushTarget(userInfo: try payload("kursalarm"))
        #expect(target == .page("/"))
        #expect(target.url(base: base).absoluteString == "https://depot.grekko.de/")
    }

    @Test func analystenOpensTheWertpapierPage() throws {
        let target = PushTarget(userInfo: try payload("analysten"))
        #expect(target == .page("/wertpapiere/US67066G1040"))
        #expect(!target.isShown(at: URL(string: "https://depot.grekko.de/wertpapiere")!, base: base))
        #expect(target.isShown(at: URL(string: "https://depot.grekko.de/wertpapiere/US67066G1040")!, base: base))
    }

    /// AM-6: a target already on top reloads in place. The Navigator starts at the base (path `""`), Turbo's own
    /// Portfolio URL has `/`: both are Portfolio. The query counts, as in Hotwire's default comparison.
    @Test func samePageAsTheOneOnTop() {
        func shown(_ target: PushTarget, _ top: String) -> Bool { target.isShown(at: URL(string: top)!, base: base) }
        #expect(shown(.page("/"), "https://depot.grekko.de"))
        #expect(shown(.page("/"), "https://depot.grekko.de/"))
        #expect(shown(.status, "https://depot.grekko.de/status"))
        #expect(shown(.page("/trades?jahr=alle"), "https://depot.grekko.de/trades?jahr=alle"))
        #expect(!shown(.page("/"), "https://depot.grekko.de/status"))
        #expect(!shown(.page("/trades?jahr=alle"), "https://depot.grekko.de/trades"))
        #expect(!shown(.page("/"), "http://localhost:3000/"))
    }

    @Test func pageURLKeepsTheQuery() {
        #expect(PushTarget.page("/trades?jahr=alle").url(base: base).absoluteString == "https://depot.grekko.de/trades?jahr=alle")
    }
}

@Suite("Native requests (AB-9, AB-10)")
struct NativeAPITests {
    let api = NativeAPI(base: base)

    @Test func deviceRegistrationIsJSONWithLowercaseHex() throws {
        let request = api.registerDevice(apnsToken: Data([0xAB, 0x01, 0xFF]), environment: .production)
        #expect(request.url?.absoluteString == "https://depot.grekko.de/native/devices")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        let body = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: String]
        #expect(body == ["apns_token": "ab01ff", "environment": "production"])
    }

    @Test func onlyTheDepotsOwnSuccessCounts() {
        #expect(api.classify(response(204)) == .ok)
        #expect(api.classify(response(200, type: "application/json")) == .ok)
        #expect(api.classify(response(200, type: "text/html")) == .needsLogin)
        #expect(api.classify(response(302)) == .needsLogin)
        #expect(api.classify(response(401, headers: ["WWW-Authenticate": "Basic realm=\"Depot\""])) == .needsLogin)
        #expect(api.classify(response(200, url: URL(string: "https://grekko.cloudflareaccess.com/")!, type: "text/html")) == .needsLogin)
        #expect(api.classify(response(422, type: "application/json")) == .failed(422))
        #expect(api.classify(nil) == .failed(nil))
    }

    @Test func aDownloadIsTheDepotsOwnFile() {
        #expect(api.classifyDownload(response(200, type: "application/pdf")) == .ok)
        #expect(api.classifyDownload(response(200, type: "text/csv; charset=utf-8")) == .ok)
        #expect(api.classifyDownload(response(200)) == .ok)
    }

    @Test func aDownloadAnsweredByALoginStepNeedsLogin() {
        let access = URL(string: "http://127.0.0.1:3000/cdn-cgi/access/login/localhost?redirect_url=%2Fdokumente%2F1")!
        #expect(api.classifyDownload(response(302, headers: ["Location": access.absoluteString])) == .needsLogin)
        #expect(api.classifyDownload(response(301)) == .needsLogin)
        #expect(api.classifyDownload(response(401, headers: ["WWW-Authenticate": "Basic realm=\"Depot\""])) == .needsLogin)
        #expect(api.classifyDownload(response(403, type: "text/html")) == .needsLogin)
        #expect(api.classifyDownload(response(200, type: "text/html; charset=utf-8")) == .needsLogin)
        #expect(api.classifyDownload(response(200, type: "Text/HTML; charset=utf-8")) == .needsLogin)
        #expect(api.classifyDownload(response(200, url: access, type: "application/pdf")) == .needsLogin)
    }

    @Test func aBrokenDownloadFails() {
        #expect(api.classifyDownload(response(404, type: "text/html")) == .failed(404))
        #expect(api.classifyDownload(response(500)) == .failed(500))
        #expect(api.classifyDownload(response(204)) == .failed(204))
        #expect(api.classifyDownload(nil) == .failed(nil))
    }
}

@Suite("Anmeldung (AB-2, AB-3, AB-4, AB-5)")
struct AnmeldungTests {
    @Test func basicChallengeOfTheDepotOnly() {
        #expect(Anmeldung.isBasicChallenge(host: "depot.grekko.de", method: NSURLAuthenticationMethodHTTPBasic, base: base))
        #expect(!Anmeldung.isBasicChallenge(host: "depot.grekko.de", method: NSURLAuthenticationMethodServerTrust, base: base))
        #expect(!Anmeldung.isBasicChallenge(host: "evil.com", method: NSURLAuthenticationMethodHTTPBasic, base: base))
    }

    @Test func pageAnswering401NeedsTheSheet() {
        #expect(Anmeldung.needsBasicLogin(statusCode: 401))
        #expect(!Anmeldung.needsBasicLogin(statusCode: 404))
    }

    @Test func jwtExpiry() {
        // {"alg":"none"}.{"exp":1893456000}.sig
        let token = "eyJhbGciOiJub25lIn0.eyJleHAiOjE4OTM0NTYwMDB9.sig"
        #expect(Anmeldung.jwtExpiry(token) == Date(timeIntervalSince1970: 1_893_456_000))
        #expect(Anmeldung.jwtExpiry("not-a-jwt") == nil)
        #expect(Anmeldung.jwtExpiry("a.b.c") == nil)
    }
}

@Suite("Files (DF-1, DF-2)")
struct FileNameTests {
    @Test func fromContentDisposition() {
        let url = URL(string: "https://depot.grekko.de/trades.csv?jahr=alle")!
        #expect(FileName.from(contentDisposition: "attachment; filename=\"ausfuehrungen-alle.csv\"; filename*=UTF-8''ausfuehrungen-alle.csv", url: url) == "ausfuehrungen-alle.csv")
        #expect(FileName.from(contentDisposition: "inline; filename*=UTF-8''Abrechnung%20K%C3%A4ufe.pdf", url: url) == "Abrechnung Käufe.pdf")
        #expect(FileName.from(contentDisposition: "inline; filename=\"Jahressteuer 2025.pdf\"", url: url) == "Jahressteuer 2025.pdf")
    }

    @Test func fallsBackToThePath() {
        #expect(FileName.from(contentDisposition: nil, url: URL(string: "https://depot.grekko.de/dokumente/12")!, mimeType: "application/pdf") == "12.pdf")
        #expect(FileName.from(contentDisposition: nil, url: URL(string: "https://depot.grekko.de/trades.csv")!) == "trades.csv")
    }

    @Test func neverLeavesTheFolder() {
        let url = URL(string: "https://depot.grekko.de/dokumente/1")!
        #expect(FileName.from(contentDisposition: "attachment; filename=\"../../etc/passwd\"", url: url) == "passwd")
        #expect(FileName.from(contentDisposition: "attachment; filename=\"..\"", url: url, mimeType: "application/pdf") == "1.pdf")
    }
}

@Suite("Path configuration (path-configuration.md)")
struct PathConfigurationTests {
    @Test func bundledCopyHasTheAgreedRules() throws {
        let data = try Data(contentsOf: repo.appending(path: "App/path-configuration.json"))
        let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let rules = json["rules"] as! [[String: Any]]
        #expect(rules.map { $0["patterns"] as! [String] } == [[".*"], [#"^/verlierer(\?|$)"#]])
        #expect((rules[0]["properties"] as! [String: Any])["pull_to_refresh_enabled"] as? Bool == true)
        let verlierer = rules[1]["properties"] as! [String: Any]
        #expect(verlierer["context"] as? String == "modal")
        #expect(verlierer["pull_to_refresh_enabled"] as? Bool == false)
    }
}
