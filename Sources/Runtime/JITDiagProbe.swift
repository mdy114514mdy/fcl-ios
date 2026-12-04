//
//  JITDiagProbe.swift
//  JIT 状态自检：CS_DEBUGGED、系统门槛、get-task-allow、实际可执行内存、TXM。
//

import Foundation

struct JITDiagResult: Sendable {
    var debugFlag = 0          // 1=CS_DEBUGGED, 0=没有, -1=查询失败
    var systemSupported = false
    var getTaskAllow = false
    var jitReady = false
    var txmText = "未知"

    var usable: Bool { jitReady }

    var debugText: String {
        switch debugFlag {
        case 1: return "已 attach（CS_DEBUGGED）"
        case 0: return "未 attach（无 CS_DEBUGGED）"
        default: return "查询失败"
        }
    }

    var summary: String {
        if jitReady { return "可用" }
        if !systemSupported { return "系统版本不支持" }
        if !getTaskAllow { return "缺少 get-task-allow" }
        if debugFlag != 1 { return "未授权（需 StikDebug attach）" }
        return "已 attach 但可执行内存不可用"
    }
}

enum JITDiagProbe {

    /// 五项一起测：CS_DEBUGGED → 系统门槛 → entitlements → 真实 mprotect 探针 → TXM/SPTM。
    /// CS_DEBUGGED 是前提：没有它，匿名页能映射但执行会被杀，不能算「有 JIT」。
    static func run() -> JITDiagResult {
        var r = JITDiagResult()
        r.debugFlag = JITCapability.debuggedFlag()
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
