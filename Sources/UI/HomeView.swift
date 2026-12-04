//
//  HomeView.swift
//  启动页：照 FCL 的 page_version_list.xml —— 搜索栏 + 三个工具按钮 + 分类 Tab + 版本列表 + 底部五页签。
//

import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var state: AppState
    @State private var showDiagnostics = false
    @State private var query = ""
    @State private var tab = 0

    private let tabs = ["全部", "Fabric", "Forge", "NeoForge", "其他"]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                JITBanner()
                toolbar
                categoryTabs
                versionList
                statusLine
                bottomTabs
            }
            .background(Theme.page.ignoresSafeArea())
            .navigationBarHidden(true)
            .sheet(isPresented: $showDiagnostics) {
                JDKDiagnosticsView()
            }
        }
    }

    // MARK: - 顶部：搜索 + 刷新/新建/渲染器

    private var toolbar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                TextField("搜索版本", text: $query)
                    .font(.system(size: 14))
                    .textFieldStyle(.plain)
                    .submitLabel(.search)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))

            toolButton("arrow.clockwise") {
                state.refreshRuntime()
            }
            toolButton("plus") {
                state.addInstance()
            }
            toolButton("paintbrush") {
                showDiagnostics = true
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private func toolButton(_ systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.accentDeep)
                .frame(width: 34, height: 34)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 分类 Tab

    private var categoryTabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 18) {
                ForEach(Array(tabs.enumerated()), id: \.offset) { idx, name in
                    VStack(spacing: 4) {
                        Text(name)
                            .font(.system(size: 13, weight: tab == idx ? .semibold : .regular))
                            .foregroundStyle(tab == idx ? Theme.accentDeep : Theme.textSecondary)
                        Rectangle()
                            .fill(tab == idx ? Theme.accent : .clear)
                            .frame(height: 2)
                            .cornerRadius(1)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { withAnimation(.easeInOut(duration: 0.15)) { tab = idx } }
                }
            }
            .padding(.horizontal, 12)
        }
        .padding(.bottom, 6)
    }

    // MARK: - 版本列表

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
            LazyVStack(spacing: 6) {
                ForEach(filtered) { inst in
                    VersionRow(
                        instance: inst,
                        selected: inst.id == state.selectedID,
                        onSelect: { state.selectedID = inst.id },
                        onLaunch: { state.play(inst) }
                    )
                }
                if filtered.isEmpty {
                    Text("没有匹配的版本")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.top, 40)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
        }
    }

    // MARK: - 状态行

    private var statusLine: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(state.runtimeCount > 0 ? Theme.success : Theme.danger)
                .frame(width: 6, height: 6)
            Text(state.statusLine)
                .font(.system(size: 11))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
            Spacer()
            Text(state.phase.rawValue)
                .font(.system(size: 10))
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(Theme.card)
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.divider).frame(height: 0.5)
        }
    }

    // MARK: - 底部五页签

    private var bottomTabs: some View {
        HStack(spacing: 0) {
            tabItem("play.square", "启动", active: true) {}
            tabItem("list.bullet", "版本", active: false) {}
            tabItem("arrow.down.circle", "下载", active: false) {}
            tabItem("folder", "文件", active: false) {}
            tabItem("gearshape", "设置", active: false) {}
        }
        .padding(.top, 6)
        .padding(.bottom, 2)
        .background(Theme.card)
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.divider).frame(height: 0.5)
        }
    }

    private func tabItem(_ icon: String, _ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 17))
                Text(title)
                    .font(.system(size: 10))
            }
            .foregroundStyle(active ? Theme.accentDeep : Theme.textSecondary)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}
