//
//  JITFailure.swift
//  失败原因的分类与给用户看的文案。
//

import Foundation

enum JITFailure: String, CaseIterable {
    /// 设备上没有 StikDebug
    case stikDebugNotInstalled
    /// 装了但没连上设备（隧道/DDI 未就绪）
    case tunnelOrDDINotReady
    /// 当前安装包没有 get-task-allow
    case noGetTaskAllow
    /// 系统版本过低（< 17.4）
    case unsupportedSystem
    /// 打开深链后回前台，15 秒内没探测到
    case timeout

    var title: String {
        switch self {
        case .stikDebugNotInstalled: return "未安装 StikDebug"
        case .tunnelOrDDINotReady:   return "StikDebug 未就绪"
        case .noGetTaskAllow:        return "安装包缺少 get-task-allow"
        case .unsupportedSystem:     return "系统版本不支持"
        case .timeout:               return "申请超时"
        }
    }

    var detail: String {
        switch self {
        case .stikDebugNotInstalled:
            return "需要先安装 StikDebug（iOS 17.4+）。装好后回到本应用会自动重试。"
        case .tunnelOrDDINotReady:
            return "打开 StikDebug，导入配对文件并等它显示已连接（DDI 已挂载），再回来。"
        case .noGetTaskAllow:
            return "当前 ipa 的签名没有 get-task-allow。用 TrollStore 安装，或用带该权限的证书重签。"
        case .unsupportedSystem:
            return "StikDebug 需要 iOS 17.4 或更高版本。"
        case .timeout:
            return "StikDebug 已打开但没拿到权限。请确认它已连上设备，然后点「重新申请」。"
        }
    }
}
