//
//  AppDelegate.swift
//  用传统 UIApplicationDelegate 驱动（不用 @main App）。
//
//  原因（2026-12-06 实测）：SwiftUI 的 `App.init()` **不在主线程**，
//  JVM 带 -XstartOnFirstThread 启动时会抛
//  NSInternalInconsistencyException: 'Must be called from the main thread.'
//  `application(_:didFinishLaunchingWithOptions:)` 是 UIKit 保证的主线程回调，
//  且此时 SwiftUI 视图树还没建，JVM 与 SwiftUI 不会撞 AppGraph 断言。
//

import SwiftUI
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {

        let root = RootView()
            .preferredColorScheme(.light)

        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = UIHostingController(rootView: root)
        window?.makeKeyAndVisible()

        // 关键：不能在 didFinishLaunching 里同步跑 JVM。
        // 此时 UIApplication 还在初始化，libjvm 的补丁会以为"没有 UIApplication"
        // 而去创建第二个 → 'There can only be one UIApplication instance.'（多线程同时崩）。
        // 延到 runloop 起来之后再跑（Amethyst 也是在 ViewController 里起 JVM 的）。
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                // 干净基线：不再安装 HID / dlsym / objc_exception / abort hook。
                // 最小探针以 headless 模式运行，不碰图形栈，主线程继续跑 runloop。
                // 只有 Documents/.run-jvm-probe 存在时才会真正进入 JVM。
                DispatchQueue.global(qos: .userInitiated).async {
                    JVMBridge.runProbeIfRequested()
                }
            }
        return true
    }
}
