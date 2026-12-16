import XCTest
import WidgetModel
@testable import WidgetData

/// Answers every request from `reply`; nil fails it like a dropped connection.
final class Stub: URLProtocol {
    static var reply: ((URLRequest) -> (status: Int, headers: [String: String], body: Data)?)?
    static var requests: [URLRequest] = []

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        Stub.requests.append(request)
        guard let url = request.url, let r = Stub.reply?(request),
              let response = HTTPURLResponse(url: url, statusCode: r.status, httpVersion: "HTTP/1.1", headerFields: r.headers) else {
            client?.urlProtocol(self, didFailWithError: URLError(.timedOut))
            return
        }
        if let location = r.headers["Location"], let to = URL(string: location, relativeTo: url) {
            client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: to.absoluteURL), redirectResponse: response)
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: r.body)
        client?.urlProtocolDidFinishLoading(self)
    }
}

final class WidgetDataTests: XCTestCase {
    let server = "https://fit.menzo.dev/"
    /// 2026-12-15 14:35 in New York, the canonical summary's day and zone.
    let now = Date(timeIntervalSince1970: 1_797_363_300)
    let summary = Data(Samples.canonicalJSON.utf8)
    var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        Files.root = dir
        SummaryClient.protocolClasses = [Stub.self]
        Stub.requests = []
        Stub.reply = { _ in (200, ["Content-Type": "application/json"], self.summary) }
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func cookie(_ name: String, _ domain: String, secure: Bool = true) -> HTTPCookie {
        var p: [HTTPCookiePropertyKey: Any] = [.name: name, .value: "v-\(name)", .domain: domain, .path: "/"]
        if secure { p[.secure] = "TRUE" }
        return HTTPCookie(properties: p)!
    }

    private func signIn() {
        XCTAssertTrue(WidgetLinkStore.save(server: server, cookies: [cookie("CF_Authorization", "fit.menzo.dev"), cookie("__Secure-better-auth.session_token", "fit.menzo.dev")]))
    }

    private func classify(_ status: Int, _ location: String? = nil, _ body: Data = Data()) -> String {
        switch SummaryClient.classify(status: status, location: location, body: body, server: URL(string: server)!) {
        case .ok: "ok"
        case .signedOut: "signedOut"
        case .unreachable: "unreachable"
        }
    }

    // MARK: classification (plan 2.3)

    func testClassifiesEveryRow() {
        XCTAssertEqual(classify(200, nil, summary), "ok")
        XCTAssertEqual(classify(200, nil, Data("<html>".utf8)), "unreachable")
        XCTAssertEqual(classify(401), "signedOut")
        XCTAssertEqual(classify(409), "signedOut")
        XCTAssertEqual(classify(307, "/login"), "signedOut")
        XCTAssertEqual(classify(302, "https://fit.menzo.dev/login"), "signedOut")
        XCTAssertEqual(classify(302, "https://menzodev.cloudflareaccess.com/cdn-cgi/access/login/fit.menzo.dev"), "signedOut")
        XCTAssertEqual(classify(302, "https://elsewhere.example/login"), "unreachable")
        XCTAssertEqual(classify(302, "/recovery"), "unreachable")
        XCTAssertEqual(classify(302), "unreachable")
        XCTAssertEqual(classify(500), "unreachable")
        XCTAssertEqual(classify(502), "unreachable")
    }

    // MARK: loader

    func testNoLinkIsSignedOutWithoutARequest() async {
        let s = await SummaryLoader.load(now: now, maxAge: 600)
        XCTAssertEqual(s.link, .signedOut)
        XCTAssertNil(s.summary)
        XCTAssertTrue(Stub.requests.isEmpty)
    }

    func testFetchesWithTheStoredCookiesAndCaches() async throws {
        signIn()
        let s = await SummaryLoader.load(now: now, maxAge: 600)
        XCTAssertEqual(s.link, .ok)
        XCTAssertEqual(s.summary?.day, "2026-12-15")
        XCTAssertEqual(s.fetchedAt, now)
        XCTAssertEqual(Stub.requests.count, 1)
        let r = try XCTUnwrap(Stub.requests.first)
        XCTAssertEqual(r.url?.absoluteString, "https://fit.menzo.dev/api/widget/summary")
        let header = r.value(forHTTPHeaderField: "Cookie") ?? ""
        XCTAssertTrue(header.contains("CF_Authorization="), "Cookie header carries CF_Authorization")
        XCTAssertTrue(header.contains("__Secure-better-auth.session_token="), "Cookie header carries the session")
        XCTAssertEqual(SummaryLoader.cache()?.link, .ok)
    }

    func testACacheUnderMaxAgeMakesNoRequest() async {
        signIn()
        _ = await SummaryLoader.load(now: now, maxAge: 600)
        let again = await SummaryLoader.load(now: now.addingTimeInterval(9 * 60), maxAge: 600)
        XCTAssertEqual(again.link, .ok)
        XCTAssertEqual(Stub.requests.count, 1)
        _ = await SummaryLoader.load(now: now.addingTimeInterval(11 * 60), maxAge: 600)
        XCTAssertEqual(Stub.requests.count, 2)
    }

    func testConcurrentLoadsShareOneRequest() async {
        signIn()
        async let a = SummaryLoader.load(now: now, maxAge: 0)
        async let b = SummaryLoader.load(now: now, maxAge: 0)
        async let c = SummaryLoader.load(now: now, maxAge: 0)
        let links = await [a.link, b.link, c.link]
        XCTAssertEqual(links, [.ok, .ok, .ok])
        XCTAssertEqual(Stub.requests.count, 1)
    }

    func testARedirectIsNotFollowed() async {
        signIn()
        Stub.reply = { r in r.url?.path == "/login" ? (200, [:], Data("<html>".utf8)) : (307, ["Location": "/login"], Data()) }
        let s = await SummaryLoader.load(now: now, maxAge: 0)
        XCTAssertEqual(s.link, .signedOut)
        XCTAssertEqual(Stub.requests.map { $0.url?.path }, ["/api/widget/summary"])
    }

    func testAccessExpiryIsSignedOut() async {
        signIn()
        Stub.reply = { _ in (302, ["Location": "https://menzodev.cloudflareaccess.com/cdn-cgi/access/login/fit.menzo.dev"], Data()) }
        let s = await SummaryLoader.load(now: now, maxAge: 0)
        XCTAssertEqual(s.link, .signedOut)
        XCTAssertNil(s.summary)
        XCTAssertEqual(Stub.requests.count, 1)
    }

    func testUnreachableKeepsTheLastSummary() async {
        signIn()
        _ = await SummaryLoader.load(now: now, maxAge: 600)
        for reply in [nil, (500, [String: String](), Data()), (200, [:], Data("{}".utf8))] as [(Int, [String: String], Data)?] {
            Stub.reply = { _ in reply }
            let s = await SummaryLoader.load(now: now.addingTimeInterval(20 * 60), maxAge: 600)
            XCTAssertEqual(s.link, .unreachable)
            XCTAssertEqual(s.summary?.recovery.value, 72)
            XCTAssertEqual(s.fetchedAt, now)
        }
    }

    func testUnreachableWithNoCacheHasNoSummary() async {
        signIn()
        Stub.reply = { _ in nil }
        let s = await SummaryLoader.load(now: now, maxAge: 600)
        XCTAssertEqual(s.link, .unreachable)
        XCTAssertNil(s.summary)
    }

    func testOldOrYesterdaysSummaryIsStale() async {
        signIn()
        _ = await SummaryLoader.load(now: now, maxAge: 600)
        let ok = TimelinePlan.at(SummaryLoader.cache()!, now.addingTimeInterval(2 * 3600 - 1))
        XCTAssertEqual(ok.link, .ok)
        XCTAssertEqual(TimelinePlan.at(ok, now.addingTimeInterval(2 * 3600)).link, .stale)
        // 23:59 to 00:01 in New York: under two hours, but a new day.
        let late = WidgetSnapshot(link: .ok, summary: ok.summary, fetchedAt: Date(timeIntervalSince1970: 1_797_397_140))
        XCTAssertEqual(TimelinePlan.at(late, late.fetchedAt!).link, .ok)
        XCTAssertEqual(TimelinePlan.at(late, late.fetchedAt!.addingTimeInterval(120)).link, .stale)
    }

    // MARK: timeline

    private func snapshot(_ link: LinkState, awaiting: Bool = false) throws -> WidgetSnapshot {
        var json = Samples.canonicalJSON
        if awaiting { json = json.replacingOccurrences(of: #""dialsReason": null"#, with: #""dialsReason": { "reason": "awaiting_sleep_sync" }"#) }
        let s = try JSONDecoder().decode(WidgetSummary.self, from: Data(json.utf8))
        XCTAssertEqual(s.dialsReason?.reason, awaiting ? .awaiting_sleep_sync : nil)
        return WidgetSnapshot(link: link, summary: s, fetchedAt: now)
    }

    /// `hh:mm` on 2026-12-15 in New York.
    private func local(_ h: Int, _ m: Int = 0) -> Date { Date(timeIntervalSince1970: 1_797_310_800 + Double(h * 3600 + m * 60)) }

    func testEntriesTurnStaleAtTwoHoursAndMidnight() throws {
        let plan = TimelinePlan.make(try snapshot(.ok), now: now)
        XCTAssertEqual(plan.entries.map(\.0), [now, now.addingTimeInterval(7200), local(24)])
        XCTAssertEqual(plan.entries.map(\.1.link), [.ok, .stale, .stale])
        XCTAssertEqual(plan.entries.map { $0.1.summary?.recovery.value }, [72, 72, 72])
    }

    func testReloadDates() throws {
        let minutes = { (s: WidgetSnapshot, d: Date) in TimelinePlan.make(s, now: d).reloadAfter.timeIntervalSince(d) / 60 }
        XCTAssertEqual(minutes(try snapshot(.ok), local(14)), 30, "day")
        XCTAssertEqual(minutes(try snapshot(.ok, awaiting: true), local(7, 30)), 15, "awaiting the night, in the morning")
        XCTAssertEqual(minutes(try snapshot(.ok, awaiting: true), local(12)), 30, "awaiting the night, after 11:00")
        XCTAssertEqual(minutes(try snapshot(.ok), local(2)), 60, "night")
        XCTAssertEqual(minutes(try snapshot(.unreachable), local(2)), 15, "unreachable")
    }

    // MARK: app group and link

    func testAppGroupFromAProvisioningProfile() {
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict><key>Name</key><string>iloader</string><key>Entitlements</key><dict>
        <key>com.apple.security.application-groups</key><array><string>group.dev.menzo.zortbit.386ASV9HH9</string></array>
        <key>keychain-access-groups</key><array><string>386ASV9HH9.*</string></array></dict></dict></plist>
        """
        let profile = Data([0x30, 0x82, 0x3c, 0x00, 0xff]) + Data(plist.utf8) + Data([0xa0, 0x82, 0x00])
        XCTAssertEqual(AppGroup.groupID(provision: profile), "group.dev.menzo.zortbit.386ASV9HH9")
        XCTAssertNil(AppGroup.groupID(provision: nil))
        XCTAssertNil(AppGroup.groupID(provision: Data("no plist here".utf8)))
        XCTAssertEqual(AppGroup.id, "group.dev.menzo.zortbit", "no profile in a simulator test run: the entitlements' group")
    }

    func testLinkKeepsOnlyTheServersCookies() throws {
        let changed = WidgetLinkStore.save(server: server, cookies: [
            cookie("session", "fit.menzo.dev"),
            cookie("wide", ".menzo.dev"),
            cookie("other", "evil.example"),
            cookie("CF_Authorization", "menzodev.cloudflareaccess.com"),
            cookie("sibling", "api.menzo.dev"),
        ])
        XCTAssertTrue(changed)
        let link = try XCTUnwrap(WidgetLinkStore.load())
        XCTAssertEqual(link.server, server)
        XCTAssertEqual(Set(link.cookies.map(\.name)), ["session", "wide"])
        XCTAssertEqual(link.cookies.first { $0.name == "session" }?.secure, true)
    }

    func testRequestCookiesFollowHostPathSecureAndExpiry() {
        let stored = [
            cookie("session", "fit.menzo.dev"),
            cookie("plain", "fit.menzo.dev", secure: false),
            cookie("other", "evil.example"),
        ].map(StoredCookie.init) + [
            StoredCookie(HTTPCookie(properties: [.name: "old", .value: "v", .domain: "fit.menzo.dev", .path: "/", .expires: now.addingTimeInterval(-1)])!),
            StoredCookie(HTTPCookie(properties: [.name: "admin", .value: "v", .domain: "fit.menzo.dev", .path: "/admin"])!),
        ]
        let names = { (url: String) in Set(SummaryClient.cookies(stored, for: URL(string: url)!, now: self.now).map(\.name)) }
        XCTAssertEqual(names("https://fit.menzo.dev/api/widget/summary"), ["session", "plain"])
        XCTAssertEqual(names("http://fit.menzo.dev/api/widget/summary"), ["plain"])
        XCTAssertEqual(names("https://evil.example/api/widget/summary"), ["other"])
    }

    func testSaveReportsChangeOnlyWhenTheLinkChanges() throws {
        signIn()
        XCTAssertFalse(WidgetLinkStore.save(server: server, cookies: [cookie("__Secure-better-auth.session_token", "fit.menzo.dev"), cookie("CF_Authorization", "fit.menzo.dev")]), "same cookies, other order")
        XCTAssertTrue(WidgetLinkStore.save(server: nil, cookies: []), "a server change clears it")
        XCTAssertEqual(WidgetLinkStore.load(), WidgetLink(server: nil, cookies: []))
        XCTAssertFalse(WidgetLinkStore.save(server: server, cookies: [cookie("x", "evil.example")]), "no cookie for the host is the same empty link")
    }
}
