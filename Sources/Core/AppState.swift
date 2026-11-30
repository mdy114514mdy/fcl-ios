//
//  AppState.swift
//  全局状态。第一阶段是内存态，后续换成落盘（instances.json）。
//

import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    @Published var instances: [GameInstance] = []
    @Published var phase: LaunchPhase = .idle
    @Published var statusLine: String = "尚未安装游戏运行时"

    init() {
        // 首次启动放两个占位实例，方便验证界面
        if instances.isEmpty {
            instances = [
                GameInstance(name: "生存 1.21.4", mcVersion: "1.21.4", loader: .fabric),
                GameInstance(name: "纯净 1.20.1", mcVersion: "1.20.1", loader: .vanilla)
            ]
        }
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
        // 第一阶段：仅演示状态流转，真实启动由 LaunchService 接管
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard let self else { return }
            self.phase = .failed
            self.statusLine = "运行时未就位：需要 Java 运行时与 nativeloader（下一阶段）"
        }
    }
}
