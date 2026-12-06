//
//  FCLApp.swift
//  FCL — Minecraft Java Edition 启动器（iOS）
//
//  本项目是 FCL-Team/FoldCraftLauncher 的 iOS 移植分支，遵循 GPL-3.0。
//

import SwiftUI

@main
struct FCLApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var jit = JITManager()
    @StateObject private var accounts = AccountStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // 探针必须在 SwiftUI 视图树建立之前跑完：JVM 与 SwiftUI 同时活跃会撞
        // 「AppGraph.shared may only be set once」直接闪退
        JVMBridge.runProbeIfRequested()
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(appState)
                .environmentObject(jit)
                .environmentObject(accounts)
                .preferredColorScheme(.light)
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
}
