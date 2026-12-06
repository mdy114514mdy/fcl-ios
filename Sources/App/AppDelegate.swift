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

        // 必须在创建任何 SwiftUI 视图之前跑：JVM 会接管主线程直到退出
        JVMBridge.runProbeIfRequested()

        let root = RootView()
            .preferredColorScheme(.light)

        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = UIHostingController(rootView: root)
        window?.makeKeyAndVisible()
        return true
    }
}
