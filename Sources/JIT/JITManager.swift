//
//  JITManager.swift
//  JIT 状态机：检测 → （必要时）发起申请 → 回前台重测 → 给出结果。
//

import Foundation
import SwiftUI

enum JITStatus: Equatable {
    case unknown
    case granted
    case denied(JITFailure)
}

@MainActor
final class JITManager: ObservableObject {

    @Published private(set) var status: JITStatus = .unknown
    /// 成功横幅是否可见（显示 3 秒后自动隐藏）
    @Published private(set) var grantedBannerVisible = false
    /// 是否正在等待申请结果
    @Published private(set) var waiting = false

    private var pollTask: Task<Void, Never>?
    private var bannerTask: Task<Void, Never>?

    // MARK: - 检测

    /// 进来就调一次；回前台再调一次。
    /// - Parameter flashOnSuccess: 首次拿到时是否弹绿条（冷启动已有时不弹）
    func refresh(flashOnSuccess: Bool = true) {
        if JITCapability.probeJIT() {
            status = .granted
            waiting = false
            pollTask?.cancel()
            if flashOnSuccess { flashGranted() }
            return
        }
        if !JITCapability.isSystemSupported {
            status = .denied(.unsupportedSystem)
        } else if !JITCapability.hasGetTaskAllow() {
            status = .denied(.noGetTaskAllow)
        } else if !StikDebugBridge.isInstalled() {
            status = .denied(.stikDebugNotInstalled)
        } else {
            status = .denied(.tunnelOrDDINotReady)
        }
    }

    // MARK: - 申请

    /// 用户点“获取 JIT”或首启自动调用。
    func request() {
        guard JITCapability.isSystemSupported else {
            status = .denied(.unsupportedSystem)
            return
        }
        guard JITCapability.hasGetTaskAllow() else {
            status = .denied(.noGetTaskAllow)
            return
        }
        guard StikDebugBridge.isInstalled() else {
            status = .denied(.stikDebugNotInstalled)
            return
        }

        waiting = true
        guard StikDebugBridge.requestJIT() else {
            waiting = false
            status = .denied(.timeout)
            return
        }
        startPolling()
    }

    /// StikDebug 会重启目标 app，因此正常情况下是冷启动进来重新检测。
    /// 这条轮询只覆盖“没有被重启、只是回到前台”的机型。
    private func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            guard let self else { return }
            for _ in 0..<3 {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                if Task.isCancelled { return }
                if JITCapability.probeJIT() {
                    self.status = .granted
                    self.waiting = false
                    self.flashGranted()
                    return
                }
            }
            self.waiting = false
            self.status = .denied(.timeout)
        }
    }

    // MARK: - 横幅

    private func flashGranted() {
        bannerTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { grantedBannerVisible = true }
        bannerTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard let self, !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.3)) { self.grantedBannerVisible = false }
        }
    }
}
