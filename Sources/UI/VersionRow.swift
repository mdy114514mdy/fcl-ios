//
//  VersionRow.swift
//  逐项照 item_version.xml：
//  外层 paddingBottom 8dp → 白卡(8dp 圆角, padding 5dp) → 单选 30 + 图标 30
//  → 文本列(左右各 10dp)：标题 + tag(11sp, 内边距 4/2) / 副标题(11sp) → 星标 + 删除
//

import SwiftUI

struct VersionRow: View {
    let instance: GameInstance
    let selected: Bool
    let onSelect: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            // FCLRadioButton 30dp
            Button(action: onSelect) {
                ZStack {
                    Circle()
                        .strokeBorder(selected ? Theme.accent : Theme.divider, lineWidth: 1.5)
                        .frame(width: 18, height: 18)
                    if selected {
                        Circle()
                            .fill(Theme.accent)
                            .frame(width: 9, height: 9)
                    }
                }
                .frame(width: 30, height: 30)
            }
            .buttonStyle(.plain)

            // icon 30dp（start_toEndOf radio，无间距）
            RoundedRectangle(cornerRadius: 6)
                .fill(Theme.accent.opacity(0.13))
                .frame(width: 30, height: 30)
                .overlay(
                    Text(shortVersion)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(Theme.accentDeep)
                )

            // 文本列：margin 10 / 10
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 10) {
                    Text(instance.name)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)

                    if instance.loader != .vanilla {
                        Text(instance.loader.rawValue)
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.accentDeep)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(Theme.accent.opacity(0.13), in: RoundedRectangle(cornerRadius: 3))
                    }
                }
                Text("\(instance.mcVersion) · \(instance.loader.rawValue)")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)

            Spacer(minLength: 0)

            // pin（ic_star_outline）
            Image("ic_star")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 34, height: 30)

            // delete（ic_baseline_delete_24）
            Button(action: onDelete) {
                Image("ic_delete")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 34, height: 30)
            }
            .buttonStyle(.plain)
        }
        .padding(5)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
        .padding(.bottom, 8)
    }

    private var shortVersion: String {
        let parts = instance.mcVersion.split(separator: ".")
        if parts.count >= 2, parts[0] == "1" {
            return "\(parts[0]).\(parts[1])"
        }
        return instance.mcVersion
    }
}
