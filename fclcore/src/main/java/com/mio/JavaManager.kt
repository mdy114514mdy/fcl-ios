package com.mio

import com.tungsten.fclcore.game.JavaVersion
import com.tungsten.fclcore.game.Version

/**
 * Android 版的 JavaManager 会扫描 <files>/java 下已安装的 JRE 并挑最合适的。
 * iOS/桌面版由平台在启动前把运行时装到 FCLPath.JAVA_PATH，这里给出等价的最小实现：
 * 读取目录里第一个 jre-* 或 java-* 目录；没有则回落到 Java 17。
 */
object JavaManager {

    @JvmStatic
    fun getSuitableJavaVersion(version: Version?): JavaVersion {
        val dirs = java.io.File(com.tungsten.fclauncher.utils.FCLPath.JAVA_PATH)
            .listFiles { f -> f.isDirectory }
            ?.sortedBy { it.name }
        val installed = dirs?.firstOrNull()
        if (installed != null) {
            val name = installed.name
            val major = Regex("(\\d+)").findAll(name).map { it.value.toIntOrNull() ?: 0 }
                .filter { it >= 8 }.maxOrNull() ?: 17
            return JavaVersion(false, major.toString(), name)
        }
        val target = version?.javaVersion?.majorVersion ?: 17
        val major = if (target >= 8) target else 17
        return JavaVersion(false, major.toString(), "jre-$major")
    }
}
