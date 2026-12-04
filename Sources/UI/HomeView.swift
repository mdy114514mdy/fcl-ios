//
//  HomeView.swift
//  逐项照 page_version_list.xml：
//  左侧 30% 列 = 搜索框 + profile 列表 + 刷新/新建/渲染器三个文字按钮（贴底）
//  右侧 70% 列 = 分类 Tab（顶部圆角背景）+ 版本列表（marginTop 3dp）
//  外层 padding 10dp，两列间距 10dp。
//

import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var state: AppState
    @State private var menuIndex = 0
    @State private var query = ""
    @State private var tab = 0
    @State private var showDiagnostics = false

    private let tabs = ["全部", "Fabric", "Forge", "NeoForge", "其他"]

    var body: some View {
        HStack(spacing: 0) {
            LeftMenu(selected: $menuIndex, runtimeReady: state.runtimeCount > 0) {
                showDiagnostics = true
            }

            GeometryReader { geo in
                HStack(alignment: .top, spacing: 10) {
                    leftColumn
                        .frame(width: max(110, geo.size.width * 0.3))
                    rightColumn
                }
                .padding(10)
            }
        }
        .background(Theme.page.ignoresSafeArea())
        .navigationBarHidden(true)
        .sheet(isPresented: $showDiagnostics) {
            JDKDiagnosticsView()
        }
        .onAppear {
            if state.runtimeCount == 0 { state.refreshRuntime() }
        }
    }

    // MARK: - 左列（30%）

    private var leftColumn: some View {
        VStack(spacing: 0) {
            // FCLEditText：单行、文字居中、hint「搜索」
            TextField("搜索", text: $query)
                .font(.system(size: 14))
                .multilineTextAlignment(.center)
                .textFieldStyle(.plain)
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
                .padding(.bottom, 8)

            // profile_list：ListView 撑满
            VStack(spacing: 6) {
                profileRow("默认")
            }
            .frame(maxHeight: .infinity, alignment: .top)

            // 刷新 / 新建 / 渲染器
            plainButton("刷新") { state.refreshRuntime() }
                .padding(.bottom, 8)
            plainButton("新建") { state.addInstance() }
                .padding(.bottom, 8)
            plainButton("渲染器") { showDiagnostics = true }
        }
    }

    private func profileRow(_ name: String) -> some View {
        HStack {
            Text(name)
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
    }

    private func plainButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14))
                .foregroundStyle(Theme.accentDeep)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 右列（70%）

    private var rightColumn: some View {
        VStack(spacing: 0) {
            JITBanner()

            // FCLTabLayout：背景 bg_tab_top_rounded（顶部两角 8dp）
            HStack(spacing: 0) {
                ForEach(Array(tabs.enumerated()), id: \.offset) { idx, name in
                    VStack(spacing: 0) {
                        Text(name)
                            .font(.system(size: 13, weight: tab == idx ? .medium : .regular))
                            .foregroundStyle(tab == idx ? Theme.accentDeep : Theme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                        Rectangle()
                            .fill(tab == idx ? Theme.accent : .clear)
                            .frame(height: 2)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { withAnimation(.easeInOut(duration: 0.15)) { tab = idx } }
                }
            }
            .background(
                UnevenRoundedRectangle(topLeadingRadius: 8, topTrailingRadius: 8)
                    .fill(Theme.card)
            )

            // RecyclerView：marginTop 3dp
            versionList
                .padding(.top, 3)
        }
    }

    private var filtered: [GameInstance] {
        state.instances.filter { inst in
            let matchQuery = query.isEmpty
                || inst.name.localizedCaseInsensitiveContains(query)
                || inst.mcVersion.localizedCaseInsensitiveContains(query)
            guard matchQuery else { return false }
            switch tab {
            case 1: return inst.loader == .fabric || inst.loader == .quilt
            case 2: return inst.loader == .forge
            case 3: return inst.loader == .neoforge
            case 4: return inst.loader == .vanilla
            default: return true
            }
        }
    }

    private var versionList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(filtered) { inst in
                    VersionRow(
                        instance: inst,
                        selected: inst.id == state.selectedID,
                        onSelect: { state.selectedID = inst.id },
                        onDelete: { state.remove(inst) }
                    )
                    .onTapGesture { state.selectedID = inst.id }
                    .contextMenu {
                        Button("启动") { state.play(inst) }
                        Button("删除", role: .destructive) { state.remove(inst) }
                    }
                }
                if filtered.isEmpty {
                    Text("没有匹配的版本")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.top, 40)
                }
            }
            .padding(.bottom, 8)
        }
    }
}
