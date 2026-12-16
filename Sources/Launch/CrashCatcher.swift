//
//  CrashCatcher.swift
//  Minimal stdout/stderr capture for the embedded JVM probe.
//
//  2026-12-16 clean baseline:
//  - Do NOT install process-wide signal handlers here. HotSpot owns SIGSEGV/SIGBUS/
//    SIGILL/SIGFPE and must see the defaults; swallowing or re-raising signals from
//    Swift can hide the real fault or leave the JVM in a broken state.
//  - Keep stdout/stderr unbuffered so lines survive an abnormal termination.
//  - Do not set DYLD_PRINT_LIBRARIES here: dyld reads it once at process launch.
//

import Foundation
import Darwin

enum CrashCatcher {

    private static var installed = false

    /// Redirect stdout/stderr (append, unbuffered). Doesn't touch signal handlers.
    static func install(logPath: String) {
        guard !installed else { return }
        installed = true

        freopen(logPath, "a", stdout)
        freopen(logPath, "a", stderr)
        dup2(STDOUT_FILENO, STDERR_FILENO)

        setvbuf(stdout, nil, _IONBF, 0)
        setvbuf(stderr, nil, _IONBF, 0)
    }

    /// Restore the signals HotSpot needs right before calling JLI_Launch.
    /// Mirrors Amethyst's JavaLauncher.m; in particular SIGPIPE belongs to the VM.
    static func resetSignalsForJVM() {
        signal(SIGSEGV, SIG_DFL)
        signal(SIGPIPE, SIG_DFL)
        signal(SIGBUS, SIG_DFL)
        signal(SIGILL, SIG_DFL)
        signal(SIGFPE, SIG_DFL)
    }

    /// Written before launch, removed only after JLI_Launch returns normally.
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
