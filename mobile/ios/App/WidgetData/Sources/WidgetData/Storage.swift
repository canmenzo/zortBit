import Foundation
import WidgetModel

public enum AppGroup {
    static let fallback = "group.dev.menzo.zortbit"

    /// The group the signing profile grants, since iloader rewrites it per team; the entitlements' own group without a profile.
    public static let id: String = groupID(provision: Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision").flatMap { try? Data(contentsOf: $0) }) ?? fallback

    public static var container: URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) }

    /// A provisioning profile is a CMS envelope around an XML plist.
    static func groupID(provision data: Data?) -> String? {
        guard let data,
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(from: data[start.lowerBound..<end.upperBound], format: nil) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String]
        else { return nil }
        return groups.first
    }
}

/// Files in the App Group container. Widgets refresh while the phone is locked, so files stay readable after the first unlock.
enum Files {
    static var root: URL? = AppGroup.container
    static let link = "widget-link.json"
    static let snapshot = "widget-snapshot.json"

    static func read(_ name: String) -> Data? {
        root.flatMap { try? Data(contentsOf: $0.appendingPathComponent(name)) }
    }

    @discardableResult
    static func write(_ data: Data, _ name: String) -> Bool {
        guard let root else { return false }
        return (try? data.write(to: root.appendingPathComponent(name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])) != nil
    }
}

struct StoredCookie: Codable, Equatable {
    let name: String
    let value: String
    let domain: String
    let path: String
    let secure: Bool
    let expires: Date?

    init(_ c: HTTPCookie) {
        name = c.name
        value = c.value
        domain = c.domain
        path = c.path
        secure = c.isSecure
        expires = c.expiresDate
    }

    var cookie: HTTPCookie? {
        var p: [HTTPCookiePropertyKey: Any] = [.name: name, .value: value, .domain: domain, .path: path]
        if secure { p[.secure] = "TRUE" }
        if let expires { p[.expires] = expires }
        return HTTPCookie(properties: p)
    }
}

/// What the app hands the extension: the server and the WebView's cookies for its host. Never logged.
struct WidgetLink: Codable, Equatable {
    var server: String?
    var cookies: [StoredCookie]
}

public enum WidgetLinkStore {
    /// Keeps only the cookies the server's host would be sent; no server or no such cookie stores an empty link.
    /// True when the stored link changed.
    @discardableResult
    public static func save(server: String?, cookies: [HTTPCookie]) -> Bool {
        let host = server.flatMap { URL(string: $0)?.host?.lowercased() }
        let kept = host.map { h in cookies.filter { sends($0, to: h) }.map(StoredCookie.init) } ?? []
        let sorted = kept.sorted { ($0.name, $0.domain, $0.path) < ($1.name, $1.domain, $1.path) }
        let link = sorted.isEmpty ? WidgetLink(server: nil, cookies: []) : WidgetLink(server: server, cookies: sorted)
        guard let data = try? encoder.encode(link), Files.read(Files.link) != data else { return false }
        return Files.write(data, Files.link)
    }

    static func load() -> WidgetLink? {
        Files.read(Files.link).flatMap { try? JSONDecoder().decode(WidgetLink.self, from: $0) }
    }

    static func sends(_ cookie: HTTPCookie, to host: String) -> Bool {
        let domain = cookie.domain.lowercased()
        guard domain.hasPrefix(".") else { return domain == host }
        return host == domain.dropFirst() || host.hasSuffix(domain)
    }

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = .sortedKeys
        return e
    }()
}
