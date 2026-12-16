//
//  SceneDelegate.swift
//  FCL
//
//  iOS 13+ UIScene 生命周期入口。iOS 27 Simulator 实测：
//  无 UIApplicationSceneManifest 时进程能过 dyld 构造器却在 application(_:didFinishLaunching)
//  之前静默退出；显式提供 WindowScene + SceneDelegate 后由系统创建窗口。
//

import SwiftUI
import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene,
               willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else {
            AppDelegate.bootTrace("SceneDelegate: scene is not UIWindowScene")
            return
        }

        AppDelegate.bootTrace("SceneDelegate willConnectTo enter")
        let root = RootView()
            .preferredColorScheme(.light)
        AppDelegate.bootTrace("RootView created")

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = UIHostingController(rootView: root)
        self.window = window
        window.makeKeyAndVisible()
        AppDelegate.bootTrace("SceneDelegate window made key and visible")

        AppDelegate.scheduleProbeIfNeeded()
    }
}
