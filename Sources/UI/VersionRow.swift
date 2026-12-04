//
//  VersionRow.swift
//  照 FCL 的 item_version.xml：单选圈 + 30pt 图标 + 标题/标签 + 副标题 + 设置/固定按钮。
//

import SwiftUI

struct VersionRow: View {
    let instance: GameInstance
    let selected: Bool
    let onSelect: () -> Void
    let onLaunch: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            // 单选圈（FCLRadioButton 30dp）
            ZStack {
                Circle()
                    .strokeBorder(selected ? Theme.accent : Theme.divider, lineWidth: 1.5)
                    .frame(width: 20, height: 20)
                if selected {
                    Circle()
                        .fill(Theme.accent)
                        .frame(width: 10, height: 10)
                }
            }
            .frame(width: 30, height: 30)
            .contentShape(Rectangle())
            .onTapGesture(perform: onSelect)

            // 图标（30dp）
            RoundedRectangle(cornerRadius: 6)
                .fill(Theme.accent.opacity(0.14))
                .frame(width: 30, height: 30)
                .overlay(
                    Text(shortVersion)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(Theme.accentDeep)
                )

            // 标题 + tag + 副标题
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(instance.name)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)

                    if instance.loader != .vanilla {
                        Text(instance.loader.rawValue)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Theme.accentDeep)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Theme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 3))
                    }
                }
                Text("\(instance.mcVersion) · \(instance.loader.rawValue)")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button(action: onLaunch) {
                Image(systemName: "play.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 30, height: 30)
                    .background(Theme.accent.opacity(0.10), in: Circle())
            }
            .buttonStyle(.plain)

            Image(systemName: "gearshape")
                .font(.system(size: 15))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 30, height: 30)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
    }

    private var shortVersion: String {
        // 1.21.4 → 1.21；26.3 → 26.3
        let parts = instance.mcVersion.split(separator: ".")
        if parts.count >= 2, parts[0] == "1" {
            return "\(parts[0]).\(parts[1])"
        }
        return instance.mcVersion
    }
}
