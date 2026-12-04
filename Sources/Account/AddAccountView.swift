//
//  AddAccountView.swift
//  照 FCL 的 CreateAccountDialog：三种入口（离线 / 微软 / 外置）。
//  离线登录完全本地可用；微软与外置依赖 fclcore 的 token 体系（阶段 5 接入后启用）。
//

import SwiftUI

struct AddAccountView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: AccountStore

    enum Mode: String, CaseIterable {
        case offline = "离线登录"
        case microsoft = "微软登录"
        case authlib = "外置登录"
    }

    @State private var mode: Mode = .offline
    @State private var name = ""
    @State private var server = ""
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.page.ignoresSafeArea()

                VStack(spacing: 0) {
                    Picker("", selection: $mode) {
                        ForEach(Mode.allCases, id: \.self) { m in
                            Text(m.rawValue).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            content
                        }
                        .padding(16)
                    }
                }
            }
            .navigationTitle("添加账户")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("确定") { submit() }
                        .disabled(mode == .offline ? name.trimmingCharacters(in: .whitespaces).isEmpty : true)
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch mode {
        case .offline:
            field("用户名（3–16 位，字母数字下划线）", text: $name)
            Text("离线账户只在本机有效，进不了正版服务器。")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
            if let uuid = previewUUID {
                HStack(spacing: 6) {
                    Text("UUID").font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
                    Text(uuid)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Theme.textSecondary)
                }
            }

        case .microsoft:
            Text("微软登录需要走设备码 OAuth：请求 code → 浏览器输入 → 轮询 token → XSTS → profile。")
                .font(.system(size: 13))
                .foregroundStyle(Theme.text)
            Text("这条链依赖 fclcore 的 OAuth/XSTS 实现，要等 fclcore.jar 接进 iOS 之后才能跑通（阶段 5）。")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)

        case .authlib:
            field("服务器地址（https://…）", text: $server)
            Text("外置登录（authlib-injector）同样依赖 fclcore 的 Yggdrasil 客户端。")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
        }

        if let errorText {
            Text(errorText)
                .font(.system(size: 12))
                .foregroundStyle(Theme.danger)
        }
    }

    private func field(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .textFieldStyle(.plain)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .padding(12)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
    }

    private var previewUUID: String? {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard n.count >= 1 else { return nil }
        return AccountStore.offlineUUID(name: n)
    }

    private func submit() {
        switch mode {
        case .offline:
            let n = name.trimmingCharacters(in: .whitespaces)
            guard (1...16).contains(n.count) else {
                errorText = "用户名长度需在 1–16 之间"
                return
            }
            store.addOffline(name: n)
            dismiss()

        case .microsoft:
            errorText = "需要 fclcore 接入后可用"

        case .authlib:
            errorText = "需要 fclcore 接入后可用"
        }
    }
}
