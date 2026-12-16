import UIKit
import Capacitor
import WebKit
import WidgetModel

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }

        if connectionOptions.shortcutItem?.type == ServerStore.changeServerShortcut {
            ServerStore.requestPicker()
        }
        window = UIWindow(windowScene: windowScene)
        window?.rootViewController = MainViewController()
        window?.makeKeyAndVisible()

        // A cold start from a widget: the deep link replaces the server's first load.
        if let url = connectionOptions.urlContexts.first?.url, DeepLink.path(from: url) != nil {
            DispatchQueue.main.async { [weak self] in _ = WidgetBridge.open(url, in: self?.window) }
        }
        SceneDelegateProxy.shared.scene(scene, willConnectTo: session, options: connectionOptions)
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        WidgetBridge.sync(webView, refresh: true)
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        WidgetBridge.sync(webView, refresh: false)
    }

    private var webView: WKWebView? { (window?.rootViewController as? CAPBridgeViewController)?.webView }

    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        guard shortcutItem.type == ServerStore.changeServerShortcut else { return completionHandler(false) }
        ServerStore.requestPicker()
        MainViewController.reload(in: window)
        completionHandler(true)
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        if let url = URLContexts.first?.url, WidgetBridge.open(url, in: window) { return }
        SceneDelegateProxy.shared.scene(scene, openURLContexts: URLContexts)
    }

    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        SceneDelegateProxy.shared.scene(scene, continue: userActivity)
    }
}
