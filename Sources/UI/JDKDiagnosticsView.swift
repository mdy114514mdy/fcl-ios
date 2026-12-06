//
//  JDKDiagnosticsView.swift
//  运行时自检面板：进来就自动跑一遍，逐套 JDK 给结论。
//

import SwiftUI

struct JDKDiagnosticsView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var results: [JDKCheckResult] = []
    @State private var jit: JITDiagResult?
    @State private var running = false
    @State private var tested = false
    @State private var javaRunning = false
    @State private var javaLog: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 10) {
                        header
                        if let jit { jitCard(jit) }
                        javaCard
                        if running {
                            HStack(spacing: 8) {
                                ProgressView().tint(Theme.accent)
                                Text("正在测试…")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.textDim)
                            }
                            .padding(.vertical, 8)
                        }
                        ForEach(results) { r in
                            row(r)
                        }
                        if tested {
                            Text("判据：目录存在 → libjli 存在 → Mach-O 头正确 → dlopen 成功。四关全过才算可用。")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.textDim)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 4)
                            Text("定位顺序：包内 \(JDKProbe.runtimeRoot.path) → Documents（红标表示该处 dylib 无有效签名，真机加载会失败）。")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.textDim)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("运行时自检")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                        .foregroundStyle(Theme.text)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(running ? "测试中…" : "重新测试") { start() }
                        .disabled(running)
                        .foregroundStyle(running ? Theme.textDim : Theme.accent)
                }
            }
            .task {
                loadProbeResult()
                start()
            }
        }
    }

    // MARK: - M3 JVM 探针

    private var javaCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("JVM 探针（M3）")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.text)
            Text("用包内 JDK 起一个 JVM，跑 fclcore 的 FCLSmoke：验证 JLI_Launch、类加载、资源读取。必须先拿到 JIT，否则代码缓存申请失败会直接崩。")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textDim)

            Button {
                runJavaProbe()
            } label: {
                Text(javaRunning ? "运行中…" : "运行 JVM 探针")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(javaRunning ? Theme.textDim : Theme.accentDeep)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Theme.surfaceHigh, in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .disabled(javaRunning)

            if let javaLog {
                Text(javaLog)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .background(Theme.surfaceHigh, in: RoundedRectangle(cornerRadius: 6))
            }
        }
        .padding(12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 10))
    }

    private func runJavaProbe() {
        // JVM 不能和 SwiftUI 同时活着，所以这里只写标记，真正的启动放到下次冷启动
        let home = NSHomeDirectory()
        let flag = (home as NSString).appendingPathComponent("Documents/\(JVMBridge.probeFlagName)")
        FileManager.default.createFile(atPath: flag, contents: nil)
        javaLog = "已标记。请**完全退出 app**（上滑杀掉），再打开——探针会在启动时跑完，然后回到这一页看结果。"
    }

    private func loadProbeResult() {
        let home = NSHomeDirectory()
        let path = (home as NSString).appendingPathComponent("Documents/\(JVMBridge.probeResultName)")
        if let text = try? String(contentsOfFile: path, encoding: .utf8), !text.isEmpty {
            javaLog = text
        }
    }

    private func jitCard(_ r: JITDiagResult) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(r.usable ? "✅" : "⚠️")
                Text("JIT")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Spacer()
                Text(r.summary)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(r.usable ? Theme.accent : Theme.danger)
            }
            checkLine("系统版本", r.systemSupported, r.systemSupported ? "" : "需 iOS 17.4+")
            checkLine("调试标志", r.debugFlag == 1, r.debugText)
            checkLine("get-task-allow", r.getTaskAllow, r.getTaskAllow ? "" : "当前签名缺该权限")
            checkLine("可执行内存", r.jitReady, r.jitReady ? "" : "mprotect RWX 失败")
            checkLine("TXM/SPTM", true, r.txmText)
            if !r.usable, r.systemSupported, r.getTaskAllow {
                Text("点首页红条的「重新申请」跳 StikDebug 获取权限。")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textDim)
            }
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("运行时目录")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.textDim)
            Text(JDKProbe.runtimeRoot.path)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Theme.textDim)
                .lineLimit(3)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
    }

    private func row(_ r: JDKCheckResult) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(r.usable ? "✅" : "❌")
                Text(r.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.text)
                if let v = r.releaseVersion {
                    Text("v\(v)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Theme.textDim)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Theme.surfaceHigh, in: Capsule())
                }
                if !r.source.isEmpty {
                    Text(r.source)
                        .font(.system(size: 11))
                        .foregroundStyle(r.sourceUsable ? Theme.textDim : Theme.danger)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Theme.surfaceHigh, in: Capsule())
                }
                Spacer()
                Text(r.usable ? "可用" : "不可用")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(r.usable ? Theme.accent : Theme.danger)
            }

            checkLine("目录", r.exists, r.exists ? "" : "缺失")
            checkLine("libjli", r.libjliExists, r.libjliExists ? byteText(r.libjliSize) : "缺失")
            if r.libjliExists {
                checkLine("Mach-O 头", r.machO, r.machO ? "" : "不是合法 Mach-O")
                checkLine("dlopen", r.dlopenOK, r.dlopenOK ? "" : (r.dlopenError ?? "失败"))
            }
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
    }

    private func checkLine(_ name: String, _ ok: Bool, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text(ok ? "✓" : "✗")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(ok ? Theme.accent : Theme.danger)
                .frame(width: 14)
            Text(name)
                .font(.system(size: 11))
                .foregroundStyle(Theme.textDim)
                .frame(width: 70, alignment: .leading)
            Text(detail.isEmpty ? (ok ? "正常" : "异常") : detail)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(ok ? Theme.textDim : Theme.danger)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private func byteText(_ n: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(n), countStyle: .file)
    }

    private func start() {
        guard !running else { return }
        running = true
        tested = false
        Task {
            let snapshot = await Task.detached(priority: .userInitiated) {
                (JDKProbe.runAll(), JITDiagProbe.run())
            }.value
            await MainActor.run {
                results = snapshot.0
                jit = snapshot.1
                running = false
                tested = true
            }
        }
    }
}
