import UIKit
import WebKit
import Capacitor

enum ServerStore {
    private static let urlKey = "pulse.serverURL"
    private static let pickKey = "pulse.showPicker"
    // Sign-in hosts a Pulse server may sit behind; every other host opens in the browser.
    static let authHosts = ["*.cloudflareaccess.com"]
    static let changeServerShortcut = "dev.menzo.zortbit.change-server"

    static var url: String? { origin(UserDefaults.standard.string(forKey: urlKey)) }

    static func save(_ origin: String) {
        UserDefaults.standard.set(origin, forKey: urlKey)
        UserDefaults.standard.removeObject(forKey: pickKey)
    }

    static func requestPicker() {
        UserDefaults.standard.set(true, forKey: pickKey)
    }

    static func consumePicker() -> Bool {
        let pick = UserDefaults.standard.bool(forKey: pickKey)
        if pick { UserDefaults.standard.removeObject(forKey: pickKey) }
        return pick
    }

    // scheme://host[:port]/ — the trailing slash matters: Capacitor treats any URL starting with the server URL as the app.
    static func origin(_ raw: String?) -> String? {
        guard let raw, let components = URLComponents(string: raw.trimmingCharacters(in: .whitespaces)),
              components.scheme?.lowercased() == "https", let host = components.host, !host.isEmpty else { return nil }
        let port = components.port.flatMap { $0 == 443 ? nil : ":\($0)" } ?? ""
        return "https://\(host.lowercased())\(port)/"
    }
}

class MainViewController: CAPBridgeViewController {
    // WKWebView holds its navigation delegate weakly.
    private var navigation: ShellNavigation?

    override open func instanceDescriptor() -> InstanceDescriptor {
        let descriptor = super.instanceDescriptor()
        if !ServerStore.consumePicker(), let url = ServerStore.url {
            descriptor.serverURL = url
            descriptor.allowedNavigationHostnames = ServerStore.authHosts
        }
        return descriptor
    }

    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(PulseServerPlugin())
        guard let bridge = bridge as? CapacitorBridge, let webView = bridge.webView else { return }
        // The web app's Back assumes the iOS edge swipe walks its history.
        webView.allowsBackForwardNavigationGestures = true
        navigation = ShellNavigation(bridge.webViewDelegationHandler, errorURL: bridge.config.errorPathURL)
        webView.navigationDelegate = navigation
        // Capacitor answers plugin calls from any page in this WebView, the server and its sign-in proxy included.
        // Only the bundled pages (picker, error page) need native access, so calls from anywhere else are dropped.
        let controller = webView.configuration.userContentController
        controller.removeScriptMessageHandler(forName: "bridge")
        controller.add(BundledPagesOnly(bridge.webViewDelegationHandler, local: bridge.config.localURL), name: "bridge")
    }

    static func reload(in window: UIWindow?) {
        window?.rootViewController = MainViewController()
    }
}

// Capacitor's navigation delegate plus what it lacks on iOS: a 5xx from the server shows the bundled error page
// (Pulse's own 4xx pages stay), and a cancelled load does not.
final class ShellNavigation: NSObject, WKNavigationDelegate {
    private let capacitor: WebViewDelegationHandler
    private let errorURL: URL?

    init(_ capacitor: WebViewDelegationHandler, errorURL: URL?) {
        self.capacitor = capacitor
        self.errorURL = errorURL
    }

    override func responds(to aSelector: Selector!) -> Bool {
        super.responds(to: aSelector) || capacitor.responds(to: aSelector)
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        capacitor.responds(to: aSelector) ? capacitor : super.forwardingTarget(for: aSelector)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        guard navigationResponse.isForMainFrame, let errorURL,
              let status = (navigationResponse.response as? HTTPURLResponse)?.statusCode, status >= 500 else {
            return decisionHandler(.allow)
        }
        decisionHandler(.cancel)
        webView.load(URLRequest(url: errorURL))
    }

    // A page on the server finished loading: sign-in and sign-out show up here as cookie changes.
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        capacitor.webView(webView, didFinish: navigation)
        if let server = ServerStore.url, webView.url?.host == URL(string: server)?.host { WidgetBridge.sync(webView, refresh: false) }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if !Self.cancelled(error) { capacitor.webView(webView, didFail: navigation, withError: error) }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if !Self.cancelled(error) { capacitor.webView(webView, didFailProvisionalNavigation: navigation, withError: error) }
    }

    // A load replaced by another, or stopped by a policy decision (102, "frame load interrupted", which the 5xx cancel
    // above raises too). Capacitor would answer either with the error page.
    private static func cancelled(_ error: Error) -> Bool {
        let error = error as NSError
        return (error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled)
            || (error.domain == "WebKitErrorDomain" && error.code == 102)
    }
}

final class BundledPagesOnly: NSObject, WKScriptMessageHandler {
    private weak var handler: WebViewDelegationHandler?
    private let local: URL

    init(_ handler: WebViewDelegationHandler, local: URL) {
        self.handler = handler
        self.local = local
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        let origin = message.frameInfo.securityOrigin
        guard message.frameInfo.isMainFrame, origin.protocol == local.scheme, origin.host == local.host else { return }
        handler?.userContentController(controller, didReceive: message)
    }
}

@objc(PulseServerPlugin)
public class PulseServerPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "PulseServerPlugin"
    public let jsName = "PulseServer"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "get", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "set", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "pick", returnType: CAPPluginReturnPromise)
    ]

    @objc func get(_ call: CAPPluginCall) {
        var result: [String: Any] = [:]
        if let url = ServerStore.url { result["url"] = url }
        call.resolve(result)
    }

    @objc func set(_ call: CAPPluginCall) {
        guard let origin = ServerStore.origin(call.getString("url")) else {
            call.reject("Use an https:// address.")
            return
        }
        ServerStore.save(origin)
        WidgetBridge.clear()
        call.resolve()
        restart()
    }

    @objc func pick(_ call: CAPPluginCall) {
        ServerStore.requestPicker()
        WidgetBridge.clear()
        call.resolve()
        restart()
    }

    private func restart() {
        DispatchQueue.main.async { [weak self] in
            MainViewController.reload(in: self?.bridge?.viewController?.view.window)
        }
    }
}
