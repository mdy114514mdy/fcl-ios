//
//  FCLApp.swift
//  FCL — Minecraft Java Edition 启动器（iOS）
//
//  本项目是 FCL-Team/FoldCraftLauncher 的 iOS 移植分支，遵循 GPL-3.0。
//
//  注意：入口已改为 `@main AppDelegate`（见 AppDelegate.swift）。
//  SwiftUI 的 `App.init()` 不在主线程，带 -XstartOnFirstThread 的 JVM 会抛
//  「Must be called from the main thread.」，所以入口必须走
//  `application(_:didFinishLaunchingWithOptions:)`。
//  这里只保留 RootView —— 由 AppDelegate 用 UIHostingController 承载。
//

import SwiftUI

/// 根视图：把三个全局对象注入环境
struct RootView: View {
    @StateObject private var appState = AppState()
    @StateObject private var jit = JITManager()
    @StateObject private var accounts = AccountStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        HomeView()
            .environmentObject(appState)
            .environmentObject(jit)
            .environmentObject(accounts)
            .task {
                // 冷启动先探一次：已经带 JIT 的进程会直接亮绿条
                jit.refresh(flashOnSuccess: true)
                appState.refreshRuntime()
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                // 从 StikDebug 回来（或切前台）都重新探测；只有新拿到才亮绿条
                jit.refresh(flashOnSuccess: false)
            }
    }
}
