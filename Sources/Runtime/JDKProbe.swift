//
//  JDKProbe.swift
//  运行时自检：逐套 JDK 检查目录、libjli、Mach-O、能否真的 dlopen、release 版本。
//

import Foundation
import Darwin

struct JDKCheckResult: Identifiable, Sendable {
    let id = UUID()
    let name: String
    var path: String = ""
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

    /// 运行时随 app 打包，位于 FCL.app/runtime/java_runtimes
    static var runtimeRoot: URL {
        Bundle.main.bundleURL.appendingPathComponent("runtime/java_runtimes", isDirectory: true)
    }

    static func runAll() -> [JDKCheckResult] {
        candidates.map { probe($0) }
    }

    static func probe(_ name: String) -> JDKCheckResult {
        var r = JDKCheckResult(name: name)
        let dir = runtimeRoot.appendingPathComponent(name, isDirectory: true)
        r.path = dir.path

        var isDir: ObjCBool = false
        r.exists = FileManager.default.fileExists(atPath: dir.path, isDirectory: &isDir) && isDir.boolValue
        guard r.exists else { return r }

        // libjli 位置：java-8 在 lib/jli/，其余在 lib/
        let libCandidates = [
            dir.appendingPathComponent("lib/libjli.dylib"),
            dir.appendingPathComponent("lib/jli/libjli.dylib")
        ]
        if let lib = libCandidates.first(where: { FileManager.default.fileExists(atPath: $0.path) }) {
            r.libjli = lib.path
            r.libjliExists = true
            if let attrs = try? FileManager.default.attributesOfItem(atPath: lib.path),
               let size = attrs[.size] as? NSNumber {
                r.libjliSize = size.intValue
            }
            r.machO = isMachO(lib)
            let (ok, err) = tryDlopen(lib.path)
            r.dlopenOK = ok
            r.dlopenError = err
        }

        let release = dir.appendingPathComponent("release")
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
        // CF FA ED FE（arm64/x86_64 小端）或 FE ED FA CF（大端）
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
