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

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(appState)
                .preferredColorScheme(.dark)
        }
    }
}
