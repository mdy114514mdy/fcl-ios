//
//  Models.swift
//  第一阶段只有实例模型；版本清单/加载器状态留给 fclcore 层。
//

import Foundation

/// 一个游戏实例（对应 FCL 的 version 目录）
struct GameInstance: Identifiable, Hashable {
    let id: UUID
    var name: String
    var mcVersion: String
    var loader: LoaderKind
    var lastPlayed: Date?

    init(id: UUID = UUID(), name: String, mcVersion: String, loader: LoaderKind, lastPlayed: Date? = nil) {
        self.id = id
        self.name = name
        self.mcVersion = mcVersion
        self.loader = loader
        self.lastPlayed = lastPlayed
    }
}

enum LoaderKind: String, CaseIterable, Hashable {
    case vanilla = "原版"
    case fabric = "Fabric"
    case forge = "Forge"
    case neoforge = "NeoForge"
    case quilt = "Quilt"

    var tint: String {
        switch self {
        case .vanilla: return "原版"
        case .fabric: return "Fabric"
        case .forge: return "Forge"
        case .neoforge: return "NeoForge"
        case .quilt: return "Quilt"
        }
    }
}

/// 启动阶段（后面接 JVM 时扩展）
enum LaunchPhase: String {
    case idle = "就绪"
    case checking = "校验文件"
    case downloading = "下载资源"
    case startingJVM = "启动 JVM"
    case running = "游戏中"
    case failed = "失败"
}
