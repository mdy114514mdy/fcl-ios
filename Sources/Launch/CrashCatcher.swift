//
//  CrashCatcher.swift
//  进程内嵌 JVM 被带崩时的取证：
//  ① freopen 重定向 stdout/stderr（追加模式，避免覆盖上次）
//  ② **setvbuf 关闭缓冲** —— 不加这条，崩溃时缓冲区不 flush，日志就是 0 字节
//  ③ sigaction 接 SIGSEGV/BUS/ILL/ABRT/FPE/TRAP，写 backtrace 后按默认方式重抛，
//     让系统崩溃报告照常生成
//

import Foundation
import Darwin

enum CrashCatcher {

    private static var installed = false

    static func install(logPath: String) {
        guard !installed else { return }
        installed = true

        // 追加模式：本次崩溃不会把上次的现场覆盖掉
        freopen(logPath, "a", stdout)
        freopen(logPath, "a", stderr)
        dup2(STDOUT_FILENO, STDERR_FILENO)

        // 关键：不缓冲。默认块缓冲会让崩溃现场全部丢在内存里
        setvbuf(stdout, nil, _IONBF, 0)
        setvbuf(stderr, nil, _IONBF, 0)

        // 诊断：让 dyld 打印每个被 dlopen 的库，定位 IOKit HID 注册来自哪个 dylib
        setenv("DYLD_PRINT_LIBRARIES", "1", 1)

        let handler: @convention(c) (Int32) -> Void = { sig in
            let head = "*** FCL caught signal ***\n"
            head.withCString { _ = write(STDERR_FILENO, $0, strlen($0)) }

            var frames = [UnsafeMutableRawPointer?](repeating: nil, count: 64)
            let n = backtrace(&frames, 64)
            backtrace_symbols_fd(&frames, n, STDERR_FILENO)

            // 恢复默认处理并重抛，让系统的 .ips 崩溃报告照常生成
            signal(sig, SIG_DFL)
            raise(sig)
        }

        for sig in [SIGSEGV, SIGBUS, SIGILL, SIGABRT, SIGFPE, SIGTRAP] {
            signal(sig, handler)
        }
    }

    /// 启动前写、正常返回后删。下次启动见到它就说明上次没干净退出。
    static func markRunning(_ path: String) {
        FileManager.default.createFile(atPath: path, contents: Data("1".utf8))
    }

    static func clearRunning(_ path: String) {
        try? FileManager.default.removeItem(atPath: path)
    }

    static func didCrashLastTime(_ path: String) -> Bool {
        FileManager.default.fileExists(atPath: path)
    }
}
