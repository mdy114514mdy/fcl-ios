plugins {
    `java-library`
    kotlin("jvm") version "2.4.10"
    kotlin("plugin.serialization") version "2.4.10"
}

group = "com.tungsten.fclcore"
version = "0.1.0"

java {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
    sourceSets["main"].kotlin.exclude(
        // 这些文件直接调 Android 框架（Context/ActivityManager/Bitmap/Room），
        // 属平台层，由 iOS 侧 PlatformBridge 替代。第一轮先排除，逐个改造后回归。
        "**/download/InstallerProcessRunner.kt",
        "**/download/ProcessService.kt",
        "**/auth/offline/Texture.java",
        "**/game/World.java",
        "**/mod/RemoteModCache.kt",
        "**/util/png/fakefx/PNGFakeFXUtils.java",
    )
    sourceSets["main"].kotlin.exclude(
        "**/launch/DefaultLauncher.java",
        "**/mod/ModManager.java",
        "**/mod/RemoteMod.java",
        "**/task/Schedulers.java",
        "**/util/platform/MemoryUtils.java",
        "**/util/skin/NormalizedSkin.java",
    )
}

dependencies {
    // 与上游 1.3.4.9 对齐的纯 JVM 依赖（不含任何 Android 组件）
    api("com.google.code.gson:gson:2.10.1")
    api("org.apache.commons:commons-compress:1.26.0")
    api("commons-io:commons-io:2.15.1")
    api("org.tukaani:xz:1.9")
    api("com.github.steveice10:opennbt:1.5")
    api("org.glavo:lz4-java:1.10.4.1")
    api("net.fornwall:jelf:0.9.0")
    api("org.jsoup:jsoup:1.18.3")
    api("org.glavo:chardet:2.5.0")
    api("com.github.junrar:junrar:7.5.5")
    api("org.tomlj:tomlj:1.1.1")
    api("org.jenkins-ci:constant-pool-scanner:1.2")
    api("org.jetbrains.kotlinx:kotlinx-serialization-json:1.10.0")
    api("org.jetbrains:annotations:24.1.0")
    // 纯 JVM 的注解库（原本由 Android 提供）
    compileOnly("androidx.annotation:annotation:1.9.1")
    // 内置 HTTP 服务（Yggdrasil 本地验证 / 资源服务），纯 Java
    api("org.nanohttpd:nanohttpd:2.3.1")
}

// M1 桌面 smoke test：gradlew smoke（不打包，只跑 SmokeMain）
tasks.register<JavaExec>("smoke") {
    group = "verification"
    description = "在纯 JVM 上跑 fclcore 的版本清单 → 解析 → 下载链路"
    mainClass.set("SmokeMain")
    classpath = sourceSets["main"].runtimeClasspath
    standardInput = System.`in`
}

// M2 fat jar：把 runtimeClasspath 全解压合并（不依赖 shadow 插件）
tasks.register<Jar>("fatJar") {
    group = "build"
    description = "打一个包含全部依赖的 uber jar（iOS 侧 classpath 只放这一个文件）"
    archiveClassifier.set("all")
    duplicatesStrategy = DuplicatesStrategy.EXCLUDE
    from(sourceSets["main"].output)
    from(configurations.runtimeClasspath.get().map { if (it.isDirectory) it else zipTree(it) }) {
        exclude("META-INF/*.SF", "META-INF/*.DSA", "META-INF/*.RSA", "META-INF/MANIFEST.MF")
    }
    manifest {
        attributes["Main-Class"] = "FCLSmoke"
    }
    // 让 processResources 先跑，保证 assets 在里面
    dependsOn("classes")
}

// M1.5 安装链路验证：gradlew installSmoke
tasks.register<JavaExec>("installSmoke") {
    group = "verification"
    description = "拉清单 → 下载 version json → 解析 Version → 真下载 library 并校验 SHA-1"
    mainClass.set("InstallSmoke")
    classpath = sourceSets["main"].runtimeClasspath
}

// M1.6 启动命令验证：gradlew launchSmoke
tasks.register<JavaExec>("launchSmoke") {
    group = "verification"
    description = "组装 1.20.1 的完整 java 命令行并自检占位符/主类/classpath"
    mainClass.set("LaunchSmoke")
    classpath = sourceSets["main"].runtimeClasspath
}

// M4 引导入口：gradlew bootstrap -PbootstrapArgs="selfcheck E:/deepseek/_smoke ..."
tasks.register<JavaExec>("bootstrap") {
    group = "verification"
    description = "跑 FCLBootstrap（iOS 侧将来用 JLI_Launch 调它，结果写 JSON）"
    mainClass.set("FCLBootstrap")
    classpath = sourceSets["main"].runtimeClasspath
    args = (project.findProperty("bootstrapArgs") as String? ?: "selfcheck E:/deepseek/_smoke/fcl-selfcheck.json")
            .split(" ").filter { it.isNotBlank() }
}
