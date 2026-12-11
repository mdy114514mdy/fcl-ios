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

    /// 必须在主线程调用（GLFW 补丁要在 thread 0 建 UIKit 视图）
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
        // libjvm 是 dlopen(libjli) 时被连带加载的，此刻才进符号表 —— 必须再 rebind 一次
        trace("step1b libjli loaded, re-patching HID")
        _ = FCLPatchHIDRegistration()
        dumpImages("dlopen(libjli)")

        // libjvm 可能是 lazy 加载的：显式 dlopen 一次，保证它进符号表后再 rebind。
        // （此前两次 rebind 都 replaced=no，很可能就是因为 libjvm 还没被加载）
        let jvmPath = javaHome.appendingPathComponent("lib/server/libjvm.dylib").path
        if FileManager.default.fileExists(atPath: jvmPath) {
            if let h2 = dlopen(jvmPath, RTLD_NOW | RTLD_GLOBAL) {
                _ = h2
                trace("step1c dlopen(libjvm) OK")
            } else {
                let e = dlerror().map { String(cString: $0) } ?? "?"
                trace("step1c dlopen(libjvm) FAILED: " + e)
            }
        } else {
            trace("step1c libjvm not at " + jvmPath)
        }
        trace("step1d re-patching HID with libjvm loaded")
        _ = FCLPatchHIDRegistration()
        dumpImages("dlopen(libjvm)")

        guard let sym = dlsym(handle, "JLI_Launch") else {
            return Result(code: -3, message: "libjli 里没有 JLI_Launch 符号")
        }
        let fn = unsafeBitCast(sym, to: JLILaunch.self)

        let version = readJavaVersion(javaHome: javaHome) ?? "17"
        let frameworks = Bundle.main.bundleURL.appendingPathComponent("runtime/Frameworks").path
        let libs = Bundle.main.bundleURL.appendingPathComponent("runtime/libs").path
        // cacio 等依赖在 runtime/libs 下，必须一起进 classpath
        // 三个目录都要进 classpath：
        //   libs                 → gson / launcher(PojavClassLoader) / patchjna / arc_dns
        //   libs_caciocavallo    → cacio-androidnw + cacio-shared（Java 8）
        //   libs_caciocavallo17  → cacio-shared-1.18 + cacio-tta-1.18（Java 17）
        let runtimeJars: String = {
            var jars: [String] = []
            for sub in ["libs", "libs_caciocavallo", "libs_caciocavallo17"] {
                let dir = Bundle.main.bundleURL
                    .appendingPathComponent("runtime/" + sub).path
                let files = (try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? []
                jars += files.filter { $0.hasSuffix(".jar") }.map { dir + "/" + $0 }
            }
            return jars.joined(separator: ":")
        }()
        let home = NSHomeDirectory()

        // argv[0] 必须是 <javaHome>/bin/java，否则 JLI_Launch 会把第一个 -Xmx 当程序名
        var args: [String] = [
            javaHome.appendingPathComponent("bin/java").path
        ]
        // 只有真正启动游戏（GLFW 要在 thread 0 建 UIKit 视图）才需要这个；
        // 纯 Java 探针加它反而会要求 JVM 占住主线程，撞 SwiftUI 的 AppGraph 断言
        if startOnFirstThread {
            args.append("-XstartOnFirstThread")
        }
        if !minimal {
            args.append(contentsOf: [
                "-Dorg.lwjgl.glfw.checkThread0=false",
                "-Dorg.lwjgl.system.allocator=system",
                "-Djava.awt.headless=false",
                "-Dcacio.font.fontmanager=sun.awt.X11FontManager",
                "-Dcacio.font.fontscaler=sun.font.FreetypeFontScaler",
                "-Dcacio.managed.screensize=1280x720",
                "-Dswing.defaultlaf=javax.swing.plaf.metal.MetalLookAndFeel",
                "-Dawt.toolkit=net.java.openjdk.cacio.ctc.CTCToolkit",
                "-Djava.awt.graphicsenv=net.java.openjdk.cacio.ctc.CTCGraphicsEnvironment",
                "-Djava.system.class.loader=net.kdt.pojavlaunch.PojavClassLoader",
                "-javaagent:\(libs)/patchjna_agent.jar="
            ])
        } else {
            // 最小模式：完全不初始化 AWT / LWJGL / agent，纯算 fclcore 的类
            args.append("-Djava.awt.headless=true")
        }

        args.append(contentsOf: [
            "-Xmx2g",
            "-Xss2m",
            "-XX:+UnlockExperimentalVMOptions",
            "-XX:+DisablePrimordialThreadGuardPages",
            "-XX:+MirrorMappedCodeCache",
            "-XX:InitialCodeCacheSize=2M",
            "-XX:ReservedCodeCacheSize=64M",
            "-Djava.class.path=\(classpath):\(runtimeJars)",
            "-Djava.system.class.loader=net.kdt.pojavlaunch.PojavClassLoader",
            "-javaagent:\(libs)/patchjna_agent.jar=",
            "-Djava.library.path=\(frameworks):\(libs)",
            "-Duser.home=\(home)",
            "-Duser.dir=\(home)",
            "-Djava.io.tmpdir=\(home)/tmp",
            "-Dfile.encoding=UTF-8",
            "-Dlog4j2.formatMsgNoLookups=true",
            "-XX:ErrorFile=\(home)/Documents/hs_err_%p.log",
            mainClass
        ])
        // 关键：先装崩溃取证（freopen + 关缓冲 + 信号），再起 JVM。
        // 上一版只 freopen 不关缓冲，崩溃时日志是 0 字节。
        let logPath = (home as NSString).appendingPathComponent("Documents/jvm-smoke.log")
        CrashCatcher.install(logPath: logPath)

        // 环境变量
        setenv("HACK_IGNORE_START_ON_FIRST_THREAD", "1", 1)
        setenv("LIBGL_NOINTOVLHACK", "1", 1)
        setenv("LIBGL_NORMALIZE", "1", 1)
        setenv("MESA_GL_VERSION_OVERRIDE", "4.1", 1)
        setenv("JAVA_HOME", javaHome.path, 1)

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

        trace("step3 args ready (" + String(args.count) + "), calling JLI_Launch")
        var argv = cargs
        let rc = argv.withUnsafeMutableBufferPointer { buf -> Int32 in
            fn(Int32(args.count), buf.baseAddress,
               0, nil,
               0, nil,
               UnsafePointer(fullPtr), UnsafePointer(dotPtr),
               nil, nil,
               0, 0, 0, 0)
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


    // MARK: - 启动期探针（关键：必须在 SwiftUI 视图树建立之前跑）

    static let probeFlagName = ".run-jvm-probe"
    static let probeResultName = "jvm-probe-result.txt"

    /// 由 `FCLApp.init()` 调用。有标记就跑一次 FCLSmoke，结果落到 Documents。
    /// 放在 init 里是因为 JVM 与 SwiftUI 不能同时活跃（否则撞
    /// 「AppGraph.shared may only be set once」直接闪退）。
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
        // 必须带 -XstartOnFirstThread：JVM 不知道主线程归属时，
        // 初始化阶段会在错误线程调 UIKit，抛 'Must be called from the main thread.'
        // 调用点本身在 FCLApp.init()（主线程），三个条件同时满足
        // 最小模式：不碰图形栈，可在后台线程跑，主线程留给 runloop
        return launch(javaHome: javaHome, classpath: jar.path, mainClass: "FCLSmoke",
                      startOnFirstThread: false, minimal: true)
    }
}
