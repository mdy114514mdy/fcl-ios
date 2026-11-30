//
//  JITBanner.swift
//  顶部横幅：拿到 JIT 显示绿色 3 秒；没拿到显示红色常驻（不可关闭，可展开原因）。
//

import SwiftUI

struct JITBanner: View {
    @EnvironmentObject private var jit: JITManager
    @State private var expanded = false

    var body: some View {
        Group {
            switch jit.status {
            case .granted where jit.grantedBannerVisible:
                granted
            case .denied(let failure):
                denied(failure)
            default:
                EmptyView()
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }

    private var granted: some View {
        HStack(spacing: 8) {
            Text("✅")
            Text("已获取JIT权限")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.white)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color(hex: 0x2E7D32), in: RoundedRectangle(cornerRadius: 10))
        .transition(.opacity)
    }

    private func denied(_ failure: JITFailure) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("❌")
                Text("未获取JIT权限")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.white)
                Spacer(minLength: 8)
                if jit.waiting {
                    ProgressView()
                        .scaleEffect(0.6)
                        .tint(.white)
                } else {
                    Text("重新申请")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.18), in: Capsule())
                        .onTapGesture { jit.request() }
                }
            }
            if expanded {
                Text(failure.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.95))
                Text(failure.detail)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color(hex: 0x8E2A2A), in: RoundedRectangle(cornerRadius: 10))
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() } }
    }
}
