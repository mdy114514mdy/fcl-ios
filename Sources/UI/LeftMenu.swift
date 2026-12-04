//
//  LeftMenu.swift
//  照 activity_main.xml 的 left_menu：竖排图标菜单，背景 bg_game_menu（8dp 圆角 + #40F4F4F4）。
//

import SwiftUI

struct LeftMenu: View {
    @Binding var selected: Int
    /// 底部状态点：运行时是否就绪，点进自检
    let runtimeReady: Bool
    let onStatusTap: () -> Void

    private let items: [(icon: String, title: String)] = [
        ("ic_home", "主页"),
        ("ic_build", "管理"),
        ("ic_download", "下载"),
        ("ic_controller", "控制器"),
        ("ic_account_tree", "联机"),
        ("ic_settings", "设置")
    ]

    var body: some View {
        VStack(spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                menuButton(item.icon, title: item.title, active: selected == idx) {
                    selected = idx
                }
            }

            Spacer(minLength: 8)

            Button(action: onStatusTap) {
                Circle()
                    .fill(runtimeReady ? Theme.success : Theme.danger)
                    .frame(width: 8, height: 8)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)

            menuButton("ic_back", title: "返回", active: false) {}
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 10)
        .frame(width: 50)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Theme.page.opacity(0.9))
        )
    }

    private func menuButton(_ icon: String, title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(icon)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 24, height: 24)
                .foregroundStyle(active ? Theme.accentDeep : Theme.textSecondary)
                .frame(width: 40, height: 40)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}
