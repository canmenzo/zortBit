import Foundation
import WidgetModel

enum Fetched {
    case ok(WidgetSummary)
    case signedOut
    case unreachable
}

enum SummaryClient {
    static let path = "api/widget/summary"
    static let timeout: TimeInterval = 15
    /// Tests stub the network here.
    static var protocolClasses: [AnyClass]?

    static func fetch(_ link: WidgetLink) async -> Fetched {
        guard let raw = link.server, let server = URL(string: raw), let url = URL(string: path, relativeTo: server) else { return .signedOut }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout
        if let protocolClasses { config.protocolClasses = protocolClasses }
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        let session = URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        var request = URLRequest(url: url.absoluteURL)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        for (field, value) in HTTPCookie.requestHeaderFields(with: cookies(link.cookies, for: request.url!, now: Date())) {
            request.setValue(value, forHTTPHeaderField: field)
        }
        guard let result = try? await session.data(for: request), let http = result.1 as? HTTPURLResponse else { return .unreachable }
        return classify(status: http.statusCode, location: http.value(forHTTPHeaderField: "Location"), body: result.0, server: server)
    }

    /// A cookie goes only where the WebView would send it: its own host, its path, HTTPS when secure, unexpired.
    static func cookies(_ stored: [StoredCookie], for url: URL, now: Date) -> [HTTPCookie] {
        guard let host = url.host?.lowercased() else { return [] }
        return stored.compactMap(\.cookie).filter {
            WidgetLinkStore.sends($0, to: host) && url.path.hasPrefix($0.path) && (!$0.isSecure || url.scheme == "https") && ($0.expiresDate.map { $0 > now } ?? true)
        }
    }

    /// Section 2.3 of the widget plan: signed out only when the server or Cloudflare Access says so; anything else keeps the last data.
    static func classify(status: Int, location: String?, body: Data, server: URL) -> Fetched {
        switch status {
        case 200:
            guard let summary = try? JSONDecoder().decode(WidgetSummary.self, from: body) else { return .unreachable }
            return .ok(summary)
        case 401, 409:
            return .signedOut
        case 300..<400:
            guard let location, let to = URL(string: location, relativeTo: server)?.absoluteURL, let host = to.host?.lowercased() else { return .unreachable }
            if host.hasSuffix(".cloudflareaccess.com") { return .signedOut }
            return host == server.host?.lowercased() && to.path == "/login" ? .signedOut : .unreachable
        default:
            return .unreachable
        }
    }
}

private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest) async -> URLRequest? {
        nil
    }
}

public enum SummaryLoader {
    /// The widgets' one entry point. A snapshot fetched under `maxAge` ago is answered from the cache with no request, and
    /// concurrent callers (every widget kind on a reload) share one fetch.
    public static func load(now: Date = Date(), maxAge: TimeInterval) async -> WidgetSnapshot {
        await gate.run { await loadUncoalesced(now: now, maxAge: maxAge) }
    }

    private static let gate = Gate()

    static func loadUncoalesced(now: Date, maxAge: TimeInterval) async -> WidgetSnapshot {
        guard let link = WidgetLinkStore.load(), link.server != nil, !link.cookies.isEmpty else {
            return save(WidgetSnapshot(link: .signedOut, summary: nil, fetchedAt: nil), now: now)
        }
        let cached = cache()
        if let cached, cached.link == .ok, let at = cached.fetchedAt, now.timeIntervalSince(at) < maxAge, at <= now {
            return TimelinePlan.at(cached, now)
        }
        switch await SummaryClient.fetch(link) {
        case .ok(let summary): return save(WidgetSnapshot(link: .ok, summary: summary, fetchedAt: now), now: now)
        case .signedOut: return save(WidgetSnapshot(link: .signedOut, summary: nil, fetchedAt: nil), now: now)
        case .unreachable: return save(WidgetSnapshot(link: .unreachable, summary: cached?.summary, fetchedAt: cached?.fetchedAt), now: now)
        }
    }

    /// The last stored result as fetched (ok, signed out or unreachable); staleness is derived when it is read.
    static func cache() -> WidgetSnapshot? {
        Files.read(Files.snapshot).flatMap { try? JSONDecoder().decode(WidgetSnapshot.self, from: $0) }
    }

    private static func save(_ s: WidgetSnapshot, now: Date) -> WidgetSnapshot {
        if let data = try? JSONEncoder().encode(s) { Files.write(data, Files.snapshot) }
        return TimelinePlan.at(s, now)
    }
}

private actor Gate {
    private var running: Task<WidgetSnapshot, Never>?

    func run(_ work: @escaping @Sendable () async -> WidgetSnapshot) async -> WidgetSnapshot {
        if let running { return await running.value }
        let task = Task { await work() }
        running = task
        defer { running = nil }
        return await task.value
    }
}
