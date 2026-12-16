//
//  JVMBridge.swift
//  M3：在 iOS 里用 dlopen + JLI_Launch 起一个 JVM，跑 fclcore 的探针主类。
//  参数集照上游 PocketJLauncher / Amethyst 的 JavaLauncher.m（见 fcl-dev.txt 的启动链记录）。
//

import Foundation

enum JVMBridge {

    struct Result {
        let code: Int32
        let message: String
        var ok: Bool { code == 0 }
    }

    /// JLI_Launch 的 C 签名（14 参数）
    private typealias JLILaunch = @convention(c) (
        Int32,                                              // argc
        UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?, // argv
        Int32,                                              // jargc
        UnsafeMutablePointer<UnsafePointer<CChar>?>?,        // jargv
        Int32,                                              // appclassc
        UnsafeMutablePointer<UnsafePointer<CChar>?>?,        // appclassv
        UnsafePointer<CChar>?,                              // fullversion
        UnsafePointer<CChar>?,                              // dotversion
        UnsafePointer<CChar>?,                              // pname
        UnsafePointer<CChar>?,                              // lname
        UInt8, UInt8, UInt8, Int32                          // javaargs, cpwildcard, javaw, ergo
    ) -> Int32

    /// 打印与 JVM / HID 相关的 dyld image（1096 个全打没有意义）
    private static func dumpImages(_ tag: String) {
        let n = _dyld_image_count()
        let keys = ["libjvm", "libjli", "libjava", "cacio", "BackBoard", "IOKit",
                    "HID", "Accessib", "TextToSpeech", "GameController", "Braille",
                    "OpenAL", "libjli", "Frameworks/"]
        var hits = 0
        var seen: Set<String> = []
        for i in 0..<Int(n) {
            guard let c = _dyld_get_image_name(UInt32(i)) else { continue }
            let full = String(cString: c)
            let lower = full.lowercased()
            guard keys.contains(where: { lower.contains($0.lowercased()) }) else { continue }
            let short = full.split(separator: "/").suffix(2).joined(separator: "/")
            if seen.contains(short) { continue }
            seen.insert(short)
            trace("  img[\(i)] \(short)")
            hits += 1
            if hits >= 24 { trace("  ... (truncated)"); break }
        }
        trace("dyld total=\(n), matched=\(hits) after \(tag)")
    }

    /// 逐步骤写日志（CrashCatcher 已关缓冲，写一行落一行）
    private static func trace(_ s: String) {
        fputs("[JVMBridge] " + s + "\n", stdout)
        fflush(stdout)
    }

    /// 干净基线：与上游 Amethyst 一样只 dlopen(libjli, RTLD_GLOBAL) 后调用
    /// JLI_Launch；不装任何 HID/dlsym/objc_exception/abort hook。
    /// 完整图形模式才需要在主线程调用（GLFW 补丁要在 thread 0 建 UIKit 视图）；
    /// minimal 探针是 headless，由 AppDelegate 派到后台队列执行。
    static func launch(javaHome: URL, classpath: String, mainClass: String,
                       startOnFirstThread: Bool = false,
                       minimal: Bool = false) -> Result {
        let jli = javaHome.appendingPathComponent("lib/libjli.dylib")
        guard FileManager.default.fileExists(atPath: jli.path) else {
            return Result(code: -1, message: "找不到 libjli: \(jli.path)")
        }
        trace("step1 dlopen " + jli.path)
        guard let handle = dlopen(jli.path, RTLD_NOW | RTLD_GLOBAL) else {
            let err = dlerror().map { String(cString: $0) } ?? "unknown"
            return Result(code: -2, message: "dlopen 失败: \(err)")
        }
        trace("step2 dlopen OK, dlsym JLI_Launch")
        dumpImages("dlopen(libjli)")

        guard let sym = dlsym(handle, "JLI_Launch") else {
            return Result(code: -3, message: "libjli 里没有 JLI_Launch 符号")
        }
        let fn = unsafeBitCast(sym, to: JLILaunch.self)

        let version = readJavaVersion(javaHome: javaHome) ?? "17"
        let runtimeRoot = Bundle.main.bundleURL.appendingPathComponent("runtime")
        let frameworks = runtimeRoot.appendingPathComponent("Frameworks").path
        let libs = runtimeRoot.appendingPathComponent("libs").path
        let home = NSHomeDirectory()
        let isJava8 = FileManager.default.fileExists(
            atPath: javaHome.appendingPathComponent("lib/jli/libjli.dylib").path)

        func jarList(in directory: URL) -> [String] {
            let dir = directory.path
            let files = (try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? []
            return files.filter { $0.hasSuffix(".jar") }.sorted().map { dir + "/" + $0 }
        }

        // argv[0] 必须是 <javaHome>/bin/java，否则 JLI_Launch 会把第一个 -Xmx 当程序名
        var args: [String] = [
            javaHome.appendingPathComponent("bin/java").path
        ]
        if startOnFirstThread {
            args.append("-XstartOnFirstThread")
        }

        if minimal {
            // 纯 JVM 基线：不加载 PojavClassLoader、patchjna agent、LWJGL、AWT/Cacio。
            // 只验证 iOS 上的定制 JDK 能否启动并执行 fclcore 的 FCLSmoke。
            args.append("-Djava.awt.headless=true")
        } else {
            // 完整图形模式：对齐 Amethyst JavaLauncher.m 的 cacio17/Java8 两套参数。
            args.append(contentsOf: [
                "-Dorg.lwjgl.glfw.checkThread0=false",
                "-Dorg.lwjgl.system.allocator=system",
                "-Djava.awt.headless=false",
                "-Dcacio.font.fontmanager=sun.awt.X11FontManager",
                "-Dcacio.font.fontscaler=sun.font.FreetypeFontScaler",
                "-Dcacio.managed.screensize=1280x720",
                "-Dswing.defaultlaf=javax.swing.plaf.metal.MetalLookAndFeel"
            ])
            if isJava8 {
                args.append(contentsOf: [
                    "-Dawt.toolkit=net.java.openjdk.cacio.ctc.CTCToolkit",
                    "-Djava.awt.graphicsenv=net.java.openjdk.cacio.ctc.CTCGraphicsEnvironment"
                ])
                let cacioJars = jarList(in: runtimeRoot.appendingPathComponent("libs_caciocavallo"))
                if !cacioJars.isEmpty {
                    args.append("-Xbootclasspath/p=" + cacioJars.joined(separator: ":"))
                }
            } else {
                args.append(contentsOf: [
                    "--add-opens=java.base/java.net=ALL-UNNAMED",
                    "-Dawt.toolkit=com.github.caciocavallosilano.cacio.ctc.CTCToolkit",
                    "-Djava.awt.graphicsenv=com.github.caciocavallosilano.cacio.ctc.CTCGraphicsEnvironment",
                    "--add-exports=java.desktop/java.awt=ALL-UNNAMED",
                    "--add-exports=java.desktop/java.awt.peer=ALL-UNNAMED",
                    "--add-exports=java.desktop/sun.awt.image=ALL-UNNAMED",
                    "--add-exports=java.desktop/sun.java2d=ALL-UNNAMED",
                    "--add-exports=java.desktop/java.awt.dnd.peer=ALL-UNNAMED",
                    "--add-exports=java.desktop/sun.awt=ALL-UNNAMED",
                    "--add-exports=java.desktop/sun.awt.event=ALL-UNNAMED",
                    "--add-exports=java.desktop/sun.awt.datatransfer=ALL-UNNAMED",
                    "--add-exports=java.desktop/sun.font=ALL-UNNAMED",
                    "--add-exports=java.base/sun.security.action=ALL-UNNAMED",
                    "--add-opens=java.base/java.util=ALL-UNNAMED",
                    "--add-opens=java.desktop/java.awt=ALL-UNNAMED",
                    "--add-opens=java.desktop/sun.font=ALL-UNNAMED",
                    "--add-opens=java.desktop/sun.java2d=ALL-UNNAMED",
                    "--add-opens=java.base/java.lang.reflect=ALL-UNNAMED"
                ])
                let cacioJars = jarList(in: runtimeRoot.appendingPathComponent("libs_caciocavallo17"))
                if !cacioJars.isEmpty {
                    args.append("-Xbootclasspath/a=" + cacioJars.joined(separator: ":"))
                }
            }
        }

        args.append(contentsOf: [
            "-Xms128M",
            "-Xmx2048M",
            "-XX:+UnlockExperimentalVMOptions",
            "-XX:+DisablePrimordialThreadGuardPages",
            "-XX:InitialCodeCacheSize=2M",
            "-XX:ReservedCodeCacheSize=64M"
        ])
        // 与上游一致：只有 iOS 26+ 才启用镜像映射代码缓存。
        if #available(iOS 26.0, *) {
            args.append("-XX:+MirrorMappedCodeCache")
        }
        args.append("-Dlog4j2.formatMsgNoLookups=true")

        if minimal {
            args.append("-Djava.class.path=\(classpath)")
        } else {
            // 完整模式才加载 Pojav 运行时依赖：
            // libs → gson / PojavClassLoader / patchjna；两个 cacio 目录 → Caciocavallo。
            var allJars = jarList(in: runtimeRoot.appendingPathComponent("libs"))
            allJars += jarList(in: runtimeRoot.appendingPathComponent("libs_caciocavallo"))
            allJars += jarList(in: runtimeRoot.appendingPathComponent("libs_caciocavallo17"))
            args.append(contentsOf: [
                "-Djava.class.path=\(classpath):\(allJars.joined(separator: ":"))",
                "-Djava.system.class.loader=net.kdt.pojavlaunch.PojavClassLoader",
                "-javaagent:\(libs)/patchjna_agent.jar=",
                "-Djava.library.path=\(frameworks):\(libs)"
            ])
        }

        args.append(contentsOf: [
            "-Duser.home=\(home)",
            "-Duser.dir=\(home)",
            "-Djava.io.tmpdir=\(home)/tmp",
            "-Dfile.encoding=UTF-8",
            "-XX:ErrorFile=\(home)/Documents/hs_err_%p.log",
            mainClass
        ])
        // 只做追加式、无缓冲的 stdout/stderr 重定向；不接管任何崩溃信号。
        let logPath = (home as NSString).appendingPathComponent("Documents/jvm-smoke.log")
        CrashCatcher.install(logPath: logPath)
        try? FileManager.default.createDirectory(atPath: home + "/tmp", withIntermediateDirectories: true)

        // 环境变量：默认值与 Amethyst init_loadDefaultEnv 对齐。
        setenv("LD_LIBRARY_PATH", "", 1)
        setenv("HACK_IGNORE_START_ON_FIRST_THREAD", "1", 1)
        setenv("LIBGL_NOINTOVLHACK", "1", 1)
        setenv("LIBGL_NORMALIZE", "1", 1)
        setenv("MESA_GL_VERSION_OVERRIDE", "4.1", 1)
        setenv("JAVA_HOME", javaHome.path, 1)
        setenv("INTERNAL_JLI_PATH", jli.path, 1)
        if !minimal {
            setenv("AME_SKIP_JNI_GLFW", "1", 1)
        }

        // 转成 C 字符串，生命周期覆盖整个调用
        let cargs: [UnsafeMutablePointer<CChar>?] = args.map { strdup($0) }
        defer { cargs.forEach { free($0) } }

        // fullversion / dotversion 各要一个独立的 C 字符串（不能对同一指针嵌套 withCString）
        let fullPtr = strdup(version)
        let dotPtr = strdup(version)
        defer {
            free(fullPtr)
            free(dotPtr)
        }

        trace("step3 args ready (" + String(args.count) + ", minimal=\(minimal)), calling JLI_Launch")
        // HotSpot 必须接管这些信号；在调用前恢复默认，避免旧处理器/忽略状态影响 VM。
        CrashCatcher.resetSignalsForJVM()
        var argv = cargs
        let rc = argv.withUnsafeMutableBufferPointer { buf -> Int32 in
            fn(Int32(args.count), buf.baseAddress,
               0, nil,
               0, nil,
               UnsafePointer(fullPtr), UnsafePointer(dotPtr),
               nil, nil,
               // javaargs=FALSE, cpwildcard=TRUE, javaw=FALSE, ergo=TRUE（同上游）
               0, 1, 0, 1)
        }
        trace("step4 JLI_Launch returned " + String(rc))
        return Result(code: rc, message: rc == 0 ? "JVM 正常退出" : "JVM 返回 " + String(rc))
    }

    /// 从 release 文件里读 JAVA_VERSION="17.0.9"
    private static func readJavaVersion(javaHome: URL) -> String? {
        let release = javaHome.appendingPathComponent("release")
        guard let text = try? String(contentsOf: release, encoding: .utf8) else { return nil }
        for line in text.split(separator: "\n") where line.hasPrefix("JAVA_VERSION=") {
            return line.replacingOccurrences(of: "JAVA_VERSION=", with: "")
                .trimmingCharacters(in: CharacterSet(charactersIn: "\""))
        }
        return nil
    }


    // MARK: - 启动期探针（由 AppDelegate 在 runloop 起来后派到后台队列）

    static let probeFlagName = ".run-jvm-probe"
    static let probeResultName = "jvm-probe-result.txt"

    /// 由 AppDelegate 调用。有标记就跑一次 FCLSmoke，结果落到 Documents。
    /// 当前是 headless 最小探针，可与 SwiftUI 外壳并存；完整图形 JVM 仍须 UI 退场。
    static func runProbeIfRequested() {
        let home = NSHomeDirectory()
        let flag = (home as NSString).appendingPathComponent("Documents/" + probeFlagName)
        let resultPath = (home as NSString).appendingPathComponent("Documents/" + probeResultName)
        guard FileManager.default.fileExists(atPath: flag) else { return }
        try? FileManager.default.removeItem(atPath: flag)

        // ★ 必须在任何 trace 之前装好：否则 step1/step2/step1b 会写进重定向前的 stdout，
        //   日志里只剩 step3，看起来像"前半段没执行"（2026-12-11 就是这个坑）
        let earlyLog = (home as NSString).appendingPathComponent("Documents/jvm-smoke.log")
        CrashCatcher.install(logPath: earlyLog)

        let flagName = "jvm-running.flag"
        let flagPath = (home as NSString).appendingPathComponent("Documents/" + flagName)
        CrashCatcher.markRunning(flagPath)

        let started = Date()
        let r = runSmokeTest()
        CrashCatcher.clearRunning(flagPath)
        let elapsed = Int(Date().timeIntervalSince(started) * 1000)

        let logPath = (home as NSString).appendingPathComponent("Documents/jvm-smoke.log")
        let log = (try? String(contentsOfFile: logPath, encoding: .utf8)) ?? "(没有日志)"

        let report = """
        ===== JVM 探针（启动期）=====
        code=\(r.code)   \(r.message)   耗时 \(elapsed) ms
        javaHome: \(findJavaHome()?.path ?? "(未找到)")

        \(log)
        """
        try? report.write(toFile: resultPath, atomically: true, encoding: .utf8)
    }

    /// 找一套可用 JDK（包内优先）
    static func findJavaHome() -> URL? {
        guard let runtime = Bundle.main.resourceURL?.appendingPathComponent("runtime/java_runtimes"),
              let list = try? FileManager.default.contentsOfDirectory(atPath: runtime.path) else { return nil }
        // 17 优先，其次 21、25、8
        let order = ["java-17-openjdk", "java-21-openjdk", "java-25-openjdk", "java-8-openjdk"]
        for name in order where list.contains(name) {
            return runtime.appendingPathComponent(name)
        }
        return list.first.map { runtime.appendingPathComponent($0) }
    }

    /// 探针入口：跑 FCLSmoke
    static func runSmokeTest() -> Result {
        guard let javaHome = findJavaHome() else {
            return Result(code: -10, message: "包内没有 java_runtimes")
        }
        guard let jar = Bundle.main.url(forResource: "fclcore-all", withExtension: "jar") else {
            return Result(code: -11, message: "包内没有 fclcore-all.jar")
        }
        // 干净基线：headless 最小模式，不带 -XstartOnFirstThread，不装任何 hook。
        // 只跑纯 Java 的 FCLSmoke；若这里仍崩，优先查 JIT/TXM 与运行时加载。
        return launch(javaHome: javaHome, classpath: jar.path, mainClass: "FCLSmoke",
                      startOnFirstThread: false, minimal: true)
    }
}
