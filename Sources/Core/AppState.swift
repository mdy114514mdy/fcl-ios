//
//  AppState.swift
//  全局状态。第一阶段是内存态，后续换成落盘（instances.json）。
//

import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    @Published var instances: [GameInstance] = []
    /// 当前选中的版本（对应 FCL 的单选圈）
    @Published var selectedID: UUID?
    @Published var phase: LaunchPhase = .idle
    @Published var statusLine: String = "正在检测运行时…"
    /// 命中的 JRE 套数（0 表示包里没有可用运行时）
    @Published private(set) var runtimeCount = 0

    init() {
        // 首次启动放两个占位实例，方便验证界面
        if instances.isEmpty {
            instances = [
                GameInstance(name: "生存 1.21.4", mcVersion: "1.21.4", loader: .fabric),
                GameInstance(name: "纯净 1.20.1", mcVersion: "1.20.1", loader: .vanilla)
            ]
        }
        selectedID = instances.first?.id
    }

    /// 首页状态栏反映真实运行时状况：JDK 在不在、用哪一套、还缺什么。
    func refreshRuntime() {
        let locs = RuntimeLocator.locateAll(JDKProbe.candidates)
        runtimeCount = locs.count

        guard !locs.isEmpty else {
            statusLine = "未找到 Java 运行时（点右上角心电图查看详情）"
            return
        }

        let vers = locs.map { loc -> String in
            loc.name
                .replacingOccurrences(of: "java-", with: "J")
                .replacingOccurrences(of: "-openjdk", with: "")
        }
        let src = locs[0].source.rawValue
        statusLine = "运行时就绪 \(vers.joined(separator: "/")) · \(src) · 尚未安装游戏版本"
    }

    func addInstance() {
        let v = ["1.21.4", "1.21.1", "1.20.6", "1.20.1", "1.19.2"].randomElement() ?? "1.21.4"
        let loader = LoaderKind.allCases.randomElement() ?? .vanilla
        instances.append(GameInstance(name: "新实例 \(instances.count + 1)", mcVersion: v, loader: loader))
    }

    func remove(_ instance: GameInstance) {
        instances.removeAll { $0.id == instance.id }
    }

    func play(_ instance: GameInstance) {
        phase = .checking
        statusLine = "正在检查 \(instance.name) 的文件…"
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard let self else { return }
            self.phase = .failed
            // 运行时已经就绪，缺的是启动链（fclcore jar + JLI_Launch）
            if self.runtimeCount > 0 {
                self.statusLine = "启动链未接入：需先产出 fclcore.jar 并接上 JLI_Launch（阶段 5）"
            } else {
                self.statusLine = "没有可用运行时：重装 bundled 包，或点右上角查看自检"
            }
        }
    }
}
