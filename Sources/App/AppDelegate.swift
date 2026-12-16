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

    /// 启动取证：写到 Documents/boot-trace.log，同时打到 stderr（simctl --console-pty 可见）。
    /// 只在宿主/模拟器无法进入下一步时用于定位，不参与 JVM 启动逻辑。
    static func bootTrace(_ message: String) {
        let line = "[FCLApp] \(message)\n"
        FileHandle.standardError.write(Data(line.utf8))
        let home = NSHomeDirectory()
        let path = (home as NSString).appendingPathComponent("Documents/boot-trace.log")
        let data = Data(line.utf8)
        if FileManager.default.fileExists(atPath: path),
           let fh = try? FileHandle(forWritingTo: URL(fileURLWithPath: path)) {
            _ = try? fh.seekToEnd()
            try? fh.write(contentsOf: data)
            try? fh.close()
        } else {
            try? data.write(to: URL(fileURLWithPath: path), options: .atomic)
        }
    }

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {

        AppDelegate.bootTrace("didFinishLaunching enter pid=\(getpid()) bundle=\(Bundle.main.bundleIdentifier ?? "nil")")
        let root = RootView()
            .preferredColorScheme(.light)
        AppDelegate.bootTrace("RootView created")

        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = UIHostingController(rootView: root)
        window?.makeKeyAndVisible()
        AppDelegate.bootTrace("window made key and visible")

        // 关键：不能在 didFinishLaunching 里同步跑 JVM。
        // 此时 UIApplication 还在初始化，libjvm 的补丁会以为"没有 UIApplication"
        // 而去创建第二个 → 'There can only be one UIApplication instance.'（多线程同时崩）。
        // 延到 runloop 起来之后再跑（Amethyst 也是在 ViewController 里起 JVM 的）。
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                // 干净基线：不再安装 HID / dlsym / objc_exception / abort hook。
                // 最小探针以 headless 模式运行，不碰图形栈，主线程继续跑 runloop。
                // 只有 Documents/.run-jvm-probe 存在时才会真正进入 JVM。
                DispatchQueue.global(qos: .userInitiated).async {
                    AppDelegate.bootTrace("probe queue enter")
                    JVMBridge.runProbeIfRequested()
                    AppDelegate.bootTrace("probe queue exit")
                }
            }
        AppDelegate.bootTrace("didFinishLaunching return true")
        return true
    }
}
