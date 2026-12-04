//
//  JDKProbe.swift
//  运行时自检：逐套 JDK 检查目录、libjli、Mach-O、能否真的 dlopen、release 版本。
//  路径解析统一走 RuntimeLocator（包内优先，Documents 兜底）。
//

import Foundation
import Darwin

struct JDKCheckResult: Identifiable, Sendable {
    let id = UUID()
    let name: String
    var path = ""
    /// 「包内」/「Documents」，空表示没找到
    var source = ""
    /// Documents 里的 dylib 在真机上签名无效，标出来
    var sourceUsable = true
    var exists = false
    var libjli: String?
    var libjliExists = false
    var libjliSize = 0
    var machO = false
    var dlopenOK = false
    var dlopenError: String?
    var releaseVersion: String?

    /// 真正能用的判据：四关都过
    var usable: Bool { exists && libjliExists && machO && dlopenOK }

    var title: String {
        switch name {
        case "java-8-openjdk": return "Java 8"
        case "java-17-openjdk": return "Java 17"
        case "java-21-openjdk": return "Java 21"
        case "java-25-openjdk": return "Java 25"
        default: return name
        }
    }
}

enum JDKProbe {

    static let candidates = [
        "java-8-openjdk",
        "java-17-openjdk",
        "java-21-openjdk",
        "java-25-openjdk"
    ]

    /// 包内运行时根目录（UI 上也显示这个）
    static var runtimeRoot: URL { RuntimeLocator.bundledRuntimeRoot }

    static func runAll() -> [JDKCheckResult] {
        candidates.map { probe($0) }
    }

    static func probe(_ name: String) -> JDKCheckResult {
        var r = JDKCheckResult(name: name)

        guard let loc = RuntimeLocator.locate(name) else {
            // 两处都没有：把包内应放的位置记下来，方便对照
            r.path = RuntimeLocator.bundledRuntimeRoot.appendingPathComponent(name, isDirectory: true).path
            return r
        }

        r.exists = true
        r.path = loc.home.path
        r.source = loc.source.rawValue
        r.sourceUsable = loc.source.isUsableOnDevice
        r.libjli = loc.libjli.path
        r.libjliExists = true

        if let attrs = try? FileManager.default.attributesOfItem(atPath: loc.libjli.path),
           let size = attrs[.size] as? NSNumber {
            r.libjliSize = size.intValue
        }
        r.machO = isMachO(loc.libjli)
        let (ok, err) = tryDlopen(loc.libjli.path)
        r.dlopenOK = ok
        r.dlopenError = err

        let release = loc.home.appendingPathComponent("release")
        if let text = try? String(contentsOf: release, encoding: .utf8) {
            for line in text.split(separator: "\n") where line.hasPrefix("JAVA_VERSION=") {
                r.releaseVersion = line
                    .dropFirst("JAVA_VERSION=".count)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "\" \r"))
            }
        }
        return r
    }

    // MARK: - 私有

    private static func isMachO(_ url: URL) -> Bool {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? fh.close() }
        guard let data = try? fh.read(upToCount: 4), data.count == 4 else { return false }
        let b = [UInt8](data)
        return b == [0xCF, 0xFA, 0xED, 0xFE] || b == [0xFE, 0xED, 0xFA, 0xCF]
    }

    private static func tryDlopen(_ path: String) -> (Bool, String?) {
        guard let handle = dlopen(path, RTLD_NOW) else {
            if let err = dlerror() {
                return (false, String(cString: err))
            }
            return (false, "dlopen 返回空且无 dlerror")
        }
        dlclose(handle)
        return (true, nil)
    }
}
