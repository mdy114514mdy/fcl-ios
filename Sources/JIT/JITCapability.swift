//
//  JITCapability.swift
//  检测三件事：JIT 是否可用、是否带 get-task-allow、TXM/SPTM 是否存在。
//

import Foundation
import Security

enum JITCapability {

    // MARK: - JIT 可用性

    /// 单次探测：映射一页 RW，再尝试改成 RWX。成功即说明内核允许可执行内存。
    private static func singleProbe() -> Bool {
        let page = Int(getpagesize())
        guard let p = mmap(nil, page,
                           PROT_READ | PROT_WRITE,
                           MAP_PRIVATE | MAP_ANON,
                           -1, 0),
              p != MAP_FAILED else {
            return false
        }
        defer { munmap(p, page) }
        return mprotect(p, page, PROT_READ | PROT_WRITE | PROT_EXEC) == 0
    }

    /// 连续 3 次成功才算拿到，降低偶发误判（例如恰好命中已被放行的页）。
    static func probeJIT() -> Bool {
        for _ in 0..<3 {
            if !singleProbe() { return false }
        }
        return true
    }

    // MARK: - get-task-allow

    /// 读自身 entitlements。没有该权限时，debugger attach 也无法打开可执行页。
    static func hasGetTaskAllow() -> Bool {
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        let value = SecTaskCopyValueForEntitlement(task, "get-task-allow" as CFString, nil)
        if let b = value as? Bool { return b }
        if let n = value as? NSNumber { return n.boolValue }
        return false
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
