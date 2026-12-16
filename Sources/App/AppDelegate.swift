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
        // iOS 13+ 场景生命周期：窗口由 SceneDelegate 创建；这里只负责应用级回调。
        AppDelegate.bootTrace("didFinishLaunching return true")
        return true
    }

    /// 窗口可见后延迟 1 秒，再把可选的 JVM 探针派到后台队列。
    /// 不能同步起 JVM：完整 JVM 与 UIKit/SwiftUI 生命周期冲突；当前只是 headless 探针。
    static func scheduleProbeIfNeeded(after delay: TimeInterval = 1.0) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            // 只有 Documents/.run-jvm-probe 存在时才会真正进入 JVM。
            DispatchQueue.global(qos: .userInitiated).async {
                AppDelegate.bootTrace("probe queue enter")
                JVMBridge.runProbeIfRequested()
                AppDelegate.bootTrace("probe queue exit")
            }
        }
    }
}
