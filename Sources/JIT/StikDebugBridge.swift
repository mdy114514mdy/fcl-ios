//
//  StikDebugBridge.swift
//  只做一件事：按官方协议拼 URL 并打开 StikDebug。
//  协议来源：StikDebug 源码 Views/HomeView.swift + StikJIT INTEGRATION.md
//

import UIKit

enum StikDebugBridge {

    static let scheme = "stikdebug"
    private static let scriptName = "universal.js"

    /// 设备上是否装了 StikDebug。依赖 Info.plist 的 LSApplicationQueriesSchemes。
    static func isInstalled() -> Bool {
        guard let url = URL(string: "\(scheme)://") else { return false }
        return UIApplication.shared.canOpenURL(url)
    }

    /// 发起 JIT 申请。没有回调，返回 true 只代表 URL 已被系统接受。
    @discardableResult
    static func requestJIT() -> Bool {
        guard let bundleID = Bundle.main.bundleIdentifier else { return false }

        var components = URLComponents()
        components.scheme = scheme
        components.host = "enable-jit"

        var items: [URLQueryItem] = [
            URLQueryItem(name: "bundle-id", value: bundleID),
            URLQueryItem(name: "pid", value: String(getpid()))
        ]
        // TXM/SPTM 存在（或无法确定）时，必须带上脚本；不存在时不带。
        if JITCapability.txmPresence().needsScript {
            items.append(URLQueryItem(name: "script-name", value: scriptName))
        }
        components.queryItems = items

        guard let url = components.url else { return false }
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
        return true
    }

    /// 供 UI 展示当前会发出的 URL（诊断用，不含敏感信息）。
    static func describeRequest() -> String {
        var components = URLComponents()
        components.scheme = scheme
        components.host = "enable-jit"
        var items: [URLQueryItem] = [
            URLQueryItem(name: "bundle-id", value: Bundle.main.bundleIdentifier ?? "?"),
            URLQueryItem(name: "pid", value: String(getpid()))
        ]
        if JITCapability.txmPresence().needsScript {
            items.append(URLQueryItem(name: "script-name", value: scriptName))
        }
        components.queryItems = items
        return components.url?.absoluteString ?? "(无法构造)"
    }
}
