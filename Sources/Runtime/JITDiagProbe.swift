//
//  JITDiagProbe.swift
//  JIT 状态自检：系统门槛、get-task-allow、实际可执行内存、TXM。
//

import Foundation

struct JITDiagResult: Sendable {
    var systemSupported = false
    var getTaskAllow = false
    var jitReady = false
    var txmText = "未知"

    var usable: Bool { jitReady }

    var summary: String {
        if jitReady { return "可用" }
        if !systemSupported { return "系统版本不支持" }
        if !getTaskAllow { return "缺少 get-task-allow" }
        return "未授权（需 StikDebug）"
    }
}

enum JITDiagProbe {

    /// 四项一起测：系统门槛 → entitlements → 真实 mprotect 探针 → TXM/SPTM。
    /// 只有第三项为真是「现在就能跑 JIT」，前两项是它失败时给原因的。
    static func run() -> JITDiagResult {
        var r = JITDiagResult()
        r.systemSupported = JITCapability.isSystemSupported
        r.getTaskAllow = JITCapability.hasGetTaskAllow()
        r.jitReady = JITCapability.probeJIT()
        switch JITCapability.txmPresence() {
        case .present: r.txmText = "存在（需脚本协议）"
        case .notPresent: r.txmText = "不存在"
        case .unknown: r.txmText = "未知（按存在处理）"
        }
        return r
    }
}
