import Capacitor
import UIKit
import WebKit
import WidgetData
import WidgetKit
import WidgetModel

/// Hands the WebView's cookies for the saved server to the widgets, which run in another process and have none.
/// Native code only: no page can reach this.
enum WidgetBridge {
    /// `refresh` fetches and reloads the widgets even when the cookies did not change (the app came to the front).
    static func sync(_ webView: WKWebView?, refresh: Bool) {
        webView?.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
            let changed = WidgetLinkStore.save(server: ServerStore.url, cookies: cookies)
            guard changed || refresh else { return }
            Task {
                _ = await SummaryLoader.load(maxAge: 0)
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }

    /// A server change never replays cookies to another host.
    static func clear() {
        if WidgetLinkStore.save(server: nil, cookies: []) { WidgetCenter.shared.reloadAllTimelines() }
    }

    /// A widget tap: zortbit://open?path=<path>, only for the paths DeepLink allows, on the saved server.
    static func open(_ url: URL, in window: UIWindow?) -> Bool {
        guard let path = DeepLink.path(from: url) else { return false }
        guard let server = ServerStore.url, let target = URL(string: String(path.dropFirst()), relativeTo: URL(string: server)),
              let webView = (window?.rootViewController as? CAPBridgeViewController)?.webView else { return true }
        webView.load(URLRequest(url: target.absoluteURL))
        return true
    }
}
