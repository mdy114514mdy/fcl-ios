//
//  HomeView.swift
//  逐项照 FCL 首页（ui_main.xml + activity_main.xml 的 left_menu / right_menu）：
//  壁纸背景 → 左竖排菜单 | 中间（公告 40% + 皮肤 50%/80% 高）| 右侧（账号 + 版本卡 + 启动）
//  右上角 FPS，底部居中 DynamicIsland 标题位。
//

import SwiftUI
import UIKit

struct HomeView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var accounts: AccountStore
    @State private var menuIndex = 0
    @State private var showDiagnostics = false
    @State private var showAnnouncement = true
    @State private var showAddAccount = false

    var body: some View {
        GeometryReader { geo in
            let rightWidth = max(180, geo.size.width * 0.22)

            ZStack(alignment: .topLeading) {
                wallpaper

                HStack(alignment: .top, spacing: 0) {
                    LeftMenu(selected: $menuIndex, runtimeReady: state.runtimeCount > 0) {
                        showDiagnostics = true
                    }
                    .frame(height: geo.size.height)

                    HStack(alignment: .center, spacing: 0) {
                        if showAnnouncement {
                            announcement
                                .frame(width: max(150, (geo.size.width - 70 - rightWidth) * 0.40))
                        }
                        skinViewer
                    }
                    .padding(10)
                    .frame(width: max(0, geo.size.width - 70 - rightWidth),
                           height: geo.size.height,
                           alignment: .center)
                    .clipped()

                    rightMenu(height: geo.size.height)
                        .frame(width: rightWidth, height: geo.size.height)
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                .clipped()

                // 右上 FPS
                fpsBadge
                    .padding(.top, 10)
                    .padding(.trailing, 12)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .background(Theme.page.ignoresSafeArea())
        .statusBarHidden(true)
        .sheet(isPresented: $showDiagnostics) {
            JDKDiagnosticsView()
        }
        .sheet(isPresented: $showAddAccount) {
            AddAccountView()
        }
        .onAppear {
            if state.runtimeCount == 0 { state.refreshRuntime() }
        }
    }

    // MARK: - 壁纸（FCL 用可自定义的视频/图片，这里先用天空渐变占位）

    private var wallpaper: some View {
        GeometryReader { geo in
            Image("background_light")
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
        }
        .ignoresSafeArea()
    }

    /// 直接从 bundle 读头像 PNG（绕开 SwiftUI 资源名查找，加载失败时退回灰块而不是空白）
    private var avatarImage: UIImage? {
        let name = accounts.selected == nil ? "alex_head" : "steve_head"
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
              let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    private var grassImage: UIImage? {
        guard let url = Bundle.main.url(forResource: "img_grass", withExtension: "png"),
              let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    // MARK: - 公告卡（40% 宽、撑满高、白卡 tint 成半透明主题色）

    private var announcement: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                Text("公告：关于 1.3.1.5")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.onPanel)
                    .padding(10)

                Rectangle().fill(Color.black.opacity(0.18)).frame(height: 1)

                ScrollView {
                    Text("""
                    如果你发现更新到 1.3.1.5 后在部分需要选择文件夹的操作中启动器发生崩溃，可以前往 GitHub（https://github.com/FCL-Team/FoldCraftLauncher/releases/tag/1.3.1.5）或是 https://pan.quark.cn/s/8a47b4534956 重新下载最新版本。
                    """)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.onPanel)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Rectangle().fill(Color.black.opacity(0.18)).frame(height: 1)

                Text("日期：2026.06.28")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.onPanel)
                    .padding(10)
            }
            .frame(maxHeight: .infinity)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 8))

            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showAnnouncement = false }
            } label: {
                Text("不再显示")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.onPanel)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .padding(.top, 10)
        }
    }

    // MARK: - 皮肤查看器（50% 宽、80% 高；3D 待接 SceneKit，先用像素人占位）

    private var skinViewer: some View {
        SkinSceneView(skinName: "alex", animationIndex: 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 右侧：账号 + 版本卡 + 启动

    private func rightMenu(height: CGFloat) -> some View {
        VStack(spacing: 0) {
            // account：头像 52 + 名字 16sp bold + 提示 12sp
            Button {
                showAddAccount = true
            } label: {
                VStack(spacing: 4) {
                    Group {
                        if let head = avatarImage {
                            Image(uiImage: head)
                                .resizable()
                                .interpolation(.none)
                        } else {
                            Color.white.opacity(0.3)
                        }
                    }
                    .frame(width: 52, height: 52)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 6))

                    Text(accounts.selected?.name ?? "没有账户")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.onPanel)
                        .lineLimit(1)
                    Text(accounts.selected == nil ? "点击添加账户" : accounts.selected!.kind.rawValue)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.onPanelDim)
                }
            }
            .buttonStyle(.plain)
            .padding(.top, max(24, height * 0.22))

            Spacer()

            // version_card：padding 8/6/4/6，图标 30 + 名字 14sp bold + 提示 11sp + 设置 28
            HStack(spacing: 8) {
                Group {
                    if let grass = grassImage {
                        Image(uiImage: grass).resizable().interpolation(.none)
                    } else {
                        Color.white.opacity(0.3)
                    }
                }
                .frame(width: 30, height: 30)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 3))

                VStack(alignment: .leading, spacing: 2) {
                    Text(state.selectedID.flatMap { id in state.instances.first { $0.id == id }?.name } ?? "没有版本")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.onPanel)
                        .lineLimit(1)
                    Text(state.selectedID.flatMap { id in state.instances.first { $0.id == id }?.mcVersion } ?? "点击选择版本")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.onPanelDim)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    showDiagnostics = true
                } label: {
                    Image("ic_settings")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                        .foregroundStyle(Theme.onPanel)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, 8)
            .padding(.trailing, 4)
            .padding(.vertical, 6)
            .padding(.horizontal, 10)

            // start：图标 20 + 「启动」16sp bold，marginH 10 / marginBottom 10
            Button {
                if let id = state.selectedID, let inst = state.instances.first(where: { $0.id == id }) {
                    state.play(inst)
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.text)
                    Text("启动")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.text)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.62), in: RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.black.opacity(0.45), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
            .padding(.top, 10)
        }
    }

    // MARK: - FPS

    private var fpsBadge: some View {
        Text("60")
            .font(.system(size: 13, weight: .semibold, design: .monospaced))
            .foregroundStyle(Theme.onPanel)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color(hex: 0x333D4C), in: RoundedRectangle(cornerRadius: 6))
    }
}

