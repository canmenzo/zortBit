import Foundation

public enum LinkState: String, Codable, Sendable { case ok, stale, unreachable, signedOut }

public struct WidgetSnapshot: Codable, Sendable {
    public var link: LinkState
    public var summary: WidgetSummary?   // last good payload, nil if there never was one
    public var fetchedAt: Date?          // when `summary` was fetched

    public init(link: LinkState, summary: WidgetSummary?, fetchedAt: Date?) {
        self.link = link
        self.summary = summary
        self.fetchedAt = fetchedAt
    }
}

public enum WidgetKind: String, CaseIterable, Sendable { case recovery, strain, energy, sleep, stress, planner, today, pulseAge }

public enum DeepLink {
    public static let scheme = "zortbit"
    public static let paths = ["/", "/recovery", "/strain", "/sleep", "/health/stress", "/health/monitor", "/health/healthspan"]

    /// zortbit://open?path=<path>
    public static func url(_ path: String) -> URL {
        var c = URLComponents()
        c.scheme = scheme
        c.host = "open"
        c.queryItems = [URLQueryItem(name: "path", value: path)]
        return c.url!
    }

    /// nil unless the scheme matches and the path is in `paths`.
    public static func path(from url: URL) -> String? {
        guard url.scheme == scheme,
              let c = URLComponents(url: url, resolvingAgainstBaseURL: false),
              c.host == "open",
              let path = c.queryItems?.first(where: { $0.name == "path" })?.value,
              paths.contains(path)
        else { return nil }
        return path
    }
}
