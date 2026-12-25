// SPDX-License-Identifier: Apache-2.0
// Disposable Simulator-only fixture source. This intentionally has an exposed
// Documents folder, while the actual OCF app retains its normal private data.
import UIKit

@main
final class FixtureProvider: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let controller = UIViewController()
        controller.view.backgroundColor = .systemBackground
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}
