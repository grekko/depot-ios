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
        #expect(dest("about:blank") == .external)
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

    @Test func theStartTokenGoesAlongWhenThereIsOne() throws {
        let request = api.registerDevice(apnsToken: Data([0xAB]), environment: .sandbox, startToken: Data([0x0F, 0xC0]))
        let body = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: String]
        #expect(body == ["apns_token": "ab", "environment": "sandbox", "start_token": "0fc0"])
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

@Suite("Preview file store (DF-4)")
struct PreviewFileStoreTests {
    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appending(path: "PreviewFileStoreTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test func stagesDownloadedFileIntoDedicatedFolder() throws {
        let scratch = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: scratch) }

        let root = scratch.appending(path: "FilePreview")
        let store = PreviewFileStore(root: root)
        let downloaded = scratch.appending(path: "CFNetworkDownload_1.tmp")
        try Data("%PDF-1.4".utf8).write(to: downloaded)

        let staged = try store.stage(downloaded: downloaded, name: "Abrechnung 2025-07-27.pdf")
        #expect(!FileManager.default.fileExists(atPath: downloaded.path))
        #expect(FileManager.default.fileExists(atPath: staged.path))
        #expect(staged.lastPathComponent == "Abrechnung 2025-07-27.pdf")
        #expect(staged.deletingLastPathComponent().deletingLastPathComponent().standardizedFileURL.path == root.standardizedFileURL.path)
        #expect(try Data(contentsOf: staged) == Data("%PDF-1.4".utf8))
    }

    @Test func removesSourceFileWhenStagingFails() throws {
        let scratch = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: scratch) }

        // A file where the root directory should be forces staging to fail.
        let blockedRoot = scratch.appending(path: "FilePreview")
        try Data("not a directory".utf8).write(to: blockedRoot)
        let store = PreviewFileStore(root: blockedRoot)

        let downloaded = scratch.appending(path: "CFNetworkDownload_2.tmp")
        try Data("secret".utf8).write(to: downloaded)

        #expect(throws: Error.self) {
            _ = try store.stage(downloaded: downloaded, name: "report.pdf")
        }
        #expect(!FileManager.default.fileExists(atPath: downloaded.path))
    }

    @Test func removesSourceAndEmptySubfolderWhenMoveFails() throws {
        let scratch = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: scratch) }

        let root = scratch.appending(path: "FilePreview")
        let store = PreviewFileStore(root: root)
        let downloaded = scratch.appending(path: "CFNetworkDownload_3.tmp")
        try Data("secret".utf8).write(to: downloaded)

        #expect(throws: Error.self) {
            _ = try store.stage(downloaded: downloaded, name: "missing-dir/report.pdf")
        }
        #expect(!FileManager.default.fileExists(atPath: downloaded.path))
        let leftover = (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []
        #expect(leftover.isEmpty)
    }

    @Test func removesStagedFolderIdempotently() throws {
        let scratch = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: scratch) }

        let root = scratch.appending(path: "FilePreview")
        let store = PreviewFileStore(root: root)
        let firstSource = scratch.appending(path: "first.tmp")
        let secondSource = scratch.appending(path: "second.tmp")
        try Data("one".utf8).write(to: firstSource)
        try Data("two".utf8).write(to: secondSource)

        let first = try store.stage(downloaded: firstSource, name: "first.pdf")
        let second = try store.stage(downloaded: secondSource, name: "second.pdf")

        store.remove(first)
        store.remove(first)  // idempotent: second call does nothing

        #expect(!FileManager.default.fileExists(atPath: first.deletingLastPathComponent().path))
        #expect(FileManager.default.fileExists(atPath: second.path))
    }

    @Test func cleanAllWipesLeftoverFolders() throws {
        let scratch = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: scratch) }

        let root = scratch.appending(path: "FilePreview")
        let store = PreviewFileStore(root: root)
        let source = scratch.appending(path: "stale.tmp")
        try Data("stale".utf8).write(to: source)
        let staged = try store.stage(downloaded: source, name: "stale.pdf")
        #expect(FileManager.default.fileExists(atPath: staged.path))

        store.cleanAll()
        #expect(!FileManager.default.fileExists(atPath: root.path))

        // Idempotent when the folder is already absent.
        store.cleanAll()
        #expect(!FileManager.default.fileExists(atPath: root.path))
    }

    @Test func refusesToRemoveOutsideRoot() throws {
        let scratch = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: scratch) }

        let root = scratch.appending(path: "FilePreview")
        let store = PreviewFileStore(root: root)

        let siblingFolder = scratch.appending(path: "Other")
        try FileManager.default.createDirectory(at: siblingFolder, withIntermediateDirectories: true)
        let siblingFile = siblingFolder.appending(path: "keep.pdf")
        try Data("keep".utf8).write(to: siblingFile)

        let parentFile = scratch.appending(path: "keep-parent.pdf")
        try Data("keep".utf8).write(to: parentFile)

        store.remove(siblingFile)
        store.remove(parentFile)

        #expect(FileManager.default.fileExists(atPath: siblingFolder.path))
        #expect(FileManager.default.fileExists(atPath: siblingFile.path))
        #expect(FileManager.default.fileExists(atPath: scratch.path))
        #expect(FileManager.default.fileExists(atPath: parentFile.path))
    }
}

@Suite("Entitlements (App/Depot.entitlements)")
struct EntitlementsTests {
    @Test func keepsWebcredentialsAndPush() throws {
        let data = try Data(contentsOf: repo.appending(path: "App/Depot.entitlements"))
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as! [String: Any]
        let domains = plist["com.apple.developer.associated-domains"] as? [String]
        #expect(domains?.contains("webcredentials:depot.grekko.de") == true)
        #expect(plist["aps-environment"] != nil)
    }
}

@Suite("Path configuration (path-configuration.md)")
struct PathConfigurationTests {
    @Test func bundledCopyHasTheAgreedRules() throws {
        let data = try Data(contentsOf: repo.appending(path: "App/path-configuration.json"))
        let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let rules = json["rules"] as! [[String: Any]]
        #expect(rules.map { $0["patterns"] as! [String] } == [[".*"], ["/exit-orders/.*"]])
        let properties = rules[0]["properties"] as! [String: Any]
        #expect(properties["context"] as? String == "default")
        #expect(properties["pull_to_refresh_enabled"] as? Bool == true)
        let exitOrders = rules[1]["properties"] as! [String: Any]
        #expect(exitOrders["context"] as? String == "modal")
        #expect(exitOrders["pull_to_refresh_enabled"] as? Bool == false)
    }
}
