import UIKit
import WebKit

@MainActor
final class OrientationDelegate: NSObject, UIApplicationDelegate {
    private static let browserScenes = NSCountedSet()

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        guard let scene = window?.windowScene, Self.browserScenes.contains(scene) else { return .portrait }
        return .allButUpsideDown
    }

    static func setBrowserVisible(_ visible: Bool, in scene: UIWindowScene) {
        if visible { browserScenes.add(scene) } else { browserScenes.remove(scene) }
        let allowsLandscape = browserScenes.contains(scene)
        for window in scene.windows {
            var controller = window.rootViewController
            while let current = controller {
                current.setNeedsUpdateOfSupportedInterfaceOrientations()
                controller = current.presentedViewController
            }
        }
        let target: UIInterfaceOrientationMask
        switch (allowsLandscape, UIDevice.current.orientation) {
        case (true, .landscapeLeft): target = .landscapeRight
        case (true, .landscapeRight): target = .landscapeLeft
        case (true, _): target = .allButUpsideDown
        default: target = .portrait
        }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: target))
    }
}

final class BrowserWebView: WKWebView {
    private weak var browserScene: UIWindowScene?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        let next = window?.windowScene
        guard next !== browserScene else { return }
        if let browserScene { OrientationDelegate.setBrowserVisible(false, in: browserScene) }
        browserScene = next
        if let next { OrientationDelegate.setBrowserVisible(true, in: next) }
    }
}
