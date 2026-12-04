package com.tungsten.fclcore.download

import com.tungsten.fcl.FCLApp
import com.tungsten.fclcore.util.Logging.LOG
import java.io.File
import java.io.IOException
import java.util.concurrent.CancellationException
import java.util.concurrent.TimeUnit
import java.util.function.Consumer
import java.util.function.LongConsumer
import java.util.function.Supplier

/**
 * 安装处理器（Forge / NeoForge / OptiFine 的 installer jar）。
 *
 * Android 版原本要 Context + ActivityManager + 前台 Service；纯 JVM（iOS / 桌面）
 * 直接用 ProcessBuilder 起子进程，合并 stdout/stderr 逐行回调，支持取消与超时。
 * 对外签名与旧实现一致，三个 InstallTask 不用改。
 */
object InstallerProcessRunner {

    /** 单次安装处理器上限：10 分钟。 */
    private const val TIMEOUT_MS = 10 * 60 * 1000L

    @JvmStatic
    fun run(
        context: FCLApp.Context,
        command: Array<String>,
        java: Int,
        isCancelled: Supplier<Boolean>,
        onLog: Consumer<String>,
        onTick: LongConsumer,
    ): Int {
        val workDir = File(context.cacheDir, "installer").apply { mkdirs() }
        LOG.info("Running installer processor (java $java): " + command.joinToString(" "))

        val process: Process = try {
            ProcessBuilder(*command)
                .redirectErrorStream(true)
                .directory(workDir)
                .start()
        } catch (e: IOException) {
            throw IOException("无法启动安装处理器（java $java）: ${e.message}", e)
        }

        val start = System.currentTimeMillis()
        var lastTick = 0L

        val readerThread = Thread {
            try {
                process.inputStream.bufferedReader().useLines { lines ->
                    lines.forEach { line -> onLog.accept(line) }
                }
            } catch (_: Exception) {
                // 进程被强杀时读到 EOF/异常都属正常
            }
        }.apply {
            name = "installer-reader"
            isDaemon = true
            start()
        }

        try {
            while (true) {
                if (process.waitFor(200, TimeUnit.MILLISECONDS)) break

                val now = System.currentTimeMillis()
                if (now - lastTick >= 1000) {
                    lastTick = now
                    onTick.accept(now - start)
                }

                if (isCancelled.get()) {
                    process.destroyForcibly()
                    throw CancellationException("安装处理器已取消")
                }

                if (now - start > TIMEOUT_MS) {
                    process.destroyForcibly()
                    throw IOException("安装处理器超时（${TIMEOUT_MS / 1000}s）")
                }
            }
        } finally {
            readerThread.join(1000)
        }

        return process.exitValue()
    }
}
