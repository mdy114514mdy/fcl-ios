//
//  Theme.swift
//  配色照 FCL：主题色 #7797CF，卡片在半透明主题色上（auto_tint），文字白色。
//

import SwiftUI

enum Theme {
    /// 页面/容器背景（壁纸下层）
    static let page = Color(hex: 0x7797CF)
    static let card = Color(hex: 0xFFFFFF)

    /// 半透明面板（FCL 的 ui_bg_color + auto_tint 实际观感）
    /// 面板：与主题色同值、不透明（截图取色 #7797CF）
    static let panel = Color(hex: 0x7797CF)
    /// 启动键/次级按钮：深色半透明（截图取色 #979797 over 浅底）
    static let panelStrong = Color(hex: 0x000000, alpha: 0.28)
    static let panelBorder = Color(hex: 0xFFFFFF, alpha: 0.22)

    static let accent = Color(hex: 0x7797CF)
    static let accentDeep = Color(hex: 0x4E77C1)

    /// 文字
    static let text = Color(hex: 0x0E0E0E)
    static let textSecondary = Color(hex: 0x757575)
    static let onPanel = Color(hex: 0xFFFFFF)
    static let onPanelDim = Color(hex: 0xEAF0FA)
    static let divider = Color(hex: 0xE4E4E4)

    static let danger = Color(hex: 0xD64545)
    static let success = Color(hex: 0x6EDB6E)

    // 兼容旧命名
    static let background = page
    static let surface = card
    static let surfaceHigh = Color(hex: 0xEFEFEF)
    static let textDim = textSecondary
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}
