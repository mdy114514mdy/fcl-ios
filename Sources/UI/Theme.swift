//
//  Theme.swift
//  FCL 的配色：深灰底 + 绿色强调（沿用安卓版视觉语言）
//

import SwiftUI

enum Theme {
    static let background = Color(hex: 0x121212)
    static let surface = Color(hex: 0x1E1E1E)
    static let surfaceHigh = Color(hex: 0x262626)
    static let accent = Color(hex: 0x4CAF50)
    static let accentDim = Color(hex: 0x2E7D32)
    static let text = Color(hex: 0xEDEDED)
    static let textDim = Color(hex: 0x9E9E9E)
    static let danger = Color(hex: 0xE57373)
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
