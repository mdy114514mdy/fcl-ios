//
//  InstanceCard.swift
//  实例卡片
//

import SwiftUI

struct InstanceCard: View {
    let instance: GameInstance

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 12)
                .fill(Theme.surfaceHigh)
                .frame(width: 52, height: 52)
                .overlay(
                    Text(String(instance.mcVersion.prefix(4)))
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(Theme.accent)
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(instance.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text("\(instance.mcVersion)  ·  \(instance.loader.rawValue)")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textDim)
            }

            Spacer()

            Image(systemName: "play.fill")
                .font(.system(size: 14))
                .foregroundStyle(Theme.accent)
                .frame(width: 34, height: 34)
                .background(Theme.accent.opacity(0.12), in: Circle())
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
    }
}
