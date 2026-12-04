//
//  RuntimeLocator.swift
//  运行时定位：优先 `.app/runtime/`（随包重签，能用），缺失才回落 Documents（调试用）。
//

import Foundation

enum RuntimeSource: String {
    /// 打进 ipa、随 app 一起重签 —— 唯一在真机上能加载的位置
    case bundled = "包内"
    /// 沙盒 Documents —— dylib 无有效签名，真机会 code signature invalid，仅作调试
    case documents = "Documents"

    var isUsableOnDevice: Bool { self == .bundled }
}

struct JavaHomeLocation {
    let name: String
    let home: URL
    let libjli: URL
    let source: RuntimeSource
}

enum RuntimeLocator {

    static var bundledRuntimeRoot: URL {
        Bundle.main.bundleURL.appendingPathComponent("runtime/java_runtimes", isDirectory: true)
    }

    static var documentsRuntimeRoot: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return docs.appendingPathComponent("runtime/java_runtimes", isDirectory: true)
    }

    /// 搜索顺序：包内 → Documents。
    static var searchOrder: [(root: URL, source: RuntimeSource)] {
        [(bundledRuntimeRoot, .bundled), (documentsRuntimeRoot, .documents)]
    }

    /// libjli 位置：java-8 在 `lib/jli/`，其余在 `lib/`。
    static func libjli(in home: URL) -> URL? {
        let candidates = [
            home.appendingPathComponent("lib/libjli.dylib"),
            home.appendingPathComponent("lib/jli/libjli.dylib")
        ]
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// 定位一套 JRE；返回 nil 表示两处都没有可用的。
    static func locate(_ name: String) -> JavaHomeLocation? {
        for entry in searchOrder {
            let home = entry.root.appendingPathComponent(name, isDirectory: true)
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: home.path, isDirectory: &isDir),
                  isDir.boolValue else { continue }
            guard let lib = libjli(in: home) else { continue }
            return JavaHomeLocation(name: name, home: home, libjli: lib, source: entry.source)
        }
        return nil
    }

    static func locateAll(_ names: [String]) -> [JavaHomeLocation] {
        names.compactMap { locate($0) }
    }

    /// 给启动链用：java 可执行文件路径（`<home>/bin/java`）。
    static func javaExecutable(in loc: JavaHomeLocation) -> URL {
        loc.home.appendingPathComponent("bin/java")
    }
}
