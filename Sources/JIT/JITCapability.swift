//
//  JITCapability.swift
//  检测三件事：JIT 是否可用、是否带 get-task-allow、TXM/SPTM 是否存在。
//

import Foundation
import Security

enum JITCapability {

    // MARK: - JIT 可用性

    /// 单次探测（严格版）：
    /// ① 直接 mmap 申请 RWX —— 没有 JIT/debugger 权限时内核会拒绝，这是真判据；
    /// ② 往页里写一条 ret，确认「可写」与「可执行」同时成立；
    /// ③ 再 mprotect 改一次属性，确认权限可调。
    /// 旧实现只做「RW → mprotect RWX」，而 iOS 对匿名页的 mprotect 不校验 JIT 权限，会恒真误报。
    private static func singleProbe() -> Bool {
        let page = Int(getpagesize())

        guard let p = mmap(nil, page,
                           PROT_READ | PROT_WRITE | PROT_EXEC,
                           MAP_PRIVATE | MAP_ANON,
                           -1, 0),
              p != MAP_FAILED else {
            return false
        }
        defer { munmap(p, page) }

        let code = p.assumingMemoryBound(to: UInt8.self)
        #if arch(arm64)
        code[0] = 0xC0; code[1] = 0x03; code[2] = 0x5F; code[3] = 0xD6   // ret
        #elseif arch(x86_64)
        code[0] = 0xC3                                                    // ret
        #endif

        return mprotect(p, page, PROT_READ | PROT_EXEC) == 0
    }

    /// 进程是否带 CS_DEBUGGED（1=有，0=没有，-1=查询失败）。
    /// 这是 JIT 的**前提**：没有 debugger attach，iOS 不会让这段内存真正执行，
    /// 即便 mmap(PROT_EXEC) 能成功（匿名页映射成功 ≠ 能执行）。
    static func debuggedFlag() -> Int {
        Int(FCLJITDebugFlag())
    }

    /// 连续 3 次成功才算拿到。
    /// 先看 CS_DEBUGGED 再谈映射，否则在没 attach 的设备上会被"匿名页可映射"误导。
    static func probeJIT() -> Bool {
        guard debuggedFlag() == 1 else { return false }
        for _ in 0..<3 {
            if !singleProbe() { return false }
        }
        return true
    }

    // MARK: - get-task-allow

    /// 读自身 entitlements。没有该权限时，debugger attach 也无法打开可执行页。
    /// 实现放在 App/EntitlementProbe.m（SecTask 系列未暴露给 Swift）。
    static func hasGetTaskAllow() -> Bool {
        return FCLHasGetTaskAllow()
    }

    // MARK: - TXM / SPTM

    enum TXMPresence {
        case present
        case notPresent
        case unknown

        /// unknown 不可当作 notPresent：宁可多发一次 script 参数。
        var needsScript: Bool { self != .notPresent }
    }

    /// iOS 26 起新机型引入 TXM；版本判断只是保守近似，真机验证后再收紧。
    static func txmPresence() -> TXMPresence {
        if #available(iOS 26.0, *) {
            return .unknown
        }
        return .notPresent
    }

    // MARK: - 系统门槛

    /// StikDebug 需要 iOS 17.4+。
    static var isSystemSupported: Bool {
        if #available(iOS 17.4, *) { return true }
        return false
    }
}
