//
//  HomeView.swift
//  首页：实例列表 + 启动入口。第一阶段只有壳。
//

import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var state: AppState
    @State private var showDiagnostics = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    JITBanner()
                    header
                    instanceList
                    footer
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showDiagnostics) {
                JDKDiagnosticsView()
            }
        }
    }

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Fold Craft Launcher")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.text)
                Text("iOS · \(state.instances.count) 个实例")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textDim)
            }
            Spacer()
            HStack(spacing: 8) {
                Button {
                    showDiagnostics = true
                } label: {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 36, height: 36)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 10))
                }
                Button {
                    state.addInstance()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 36, height: 36)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 10))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    private var instanceList: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(state.instances) { inst in
                    InstanceCard(instance: inst)
                        .contextMenu {
                            Button(role: .destructive) {
                                state.remove(inst)
                            } label: {
                                Label("删除实例", systemImage: "trash")
                            }
                        }
                        .onTapGesture { state.play(inst) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(state.phase == .failed ? Theme.danger : Theme.accent)
                .frame(width: 8, height: 8)
            Text(state.statusLine)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textDim)
                .lineLimit(1)
            Spacer()
            Text(state.phase.rawValue)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textDim)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Theme.surface)
    }
}
