//
//  Theme.swift
//  配色照 FCL 安卓版：浅灰页面 + 白卡片 + 蓝灰主题色（#7797CF）。
//

import SwiftUI

enum Theme {
    /// 页面背景（FCL 的 ui_bg_color 是 #40F4F4F4，等效于纯浅灰）
    static let page = Color(hex: 0xF4F4F4)
    /// 卡片（bg_container_white：纯白 + 8dp 圆角）
    static let card = Color(hex: 0xFFFFFF)
    /// 次级容器（输入框、chip 底）
    static let field = Color(hex: 0xEFEFEF)

    /// 主题色（default_theme_color / default_theme_color_dark）
    static let accent = Color(hex: 0x7797CF)
    static let accentDeep = Color(hex: 0x4E77C1)

    /// 文字
    static let text = Color(hex: 0x0E0E0E)
    static let textSecondary = Color(hex: 0x757575)
    static let divider = Color(hex: 0xE4E4E4)

    static let danger = Color(hex: 0xD64545)
    static let success = Color(hex: 0x2E7D32)

    // 兼容旧命名（JITBanner 等处已引用）
    static let background = page
    static let surface = card
    static let surfaceHigh = field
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
