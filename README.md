# FCL for iOS

**Fold Craft Launcher 的 iOS 移植分支**（Minecraft: Java Edition 启动器）。

本项目是 [FCL-Team/FoldCraftLauncher](https://github.com/FCL-Team/FoldCraftLauncher)（GPL-3.0）的衍生作品，上游基线 commit `6ab23bd`（v1.3.4.9，2026-11-29）。非官方项目，与 FCL-Team、Mojang、Microsoft 无隶属关系。

> 状态快照：**2026-12-16**，`main` 已包含干净基线 `885a2e2` 与 UIScene 启动修复 `4c8fd65`（其后为文档/诊断提交）。项目仍在开发中，**目前没有能进入游戏的可安装版本**。

## 当前状态

| 能力 | 状态 | 说明 |
|---|---|---|
| JIT 探测与 StikDebug 深链申请 | ✅ | 判据为 `csops` 的 `CS_DEBUGGED` + 可执行内存探针；2026-12-04 真机验证判据与实际授权一致 |
| 顶部 JIT 状态条 | ✅ | 拿到权限绿条约 3 秒淡出；未拿到红条常驻、可展开原因 |
| 四套 JDK 随包打包 | ✅ | `java-8 / 17 / 21 / 25` 来自 Amethyst，随 app 一起重签；`JDKProbe` 四关检查到 `dlopen(RTLD_NOW)` 成功 |
| fclcore 核心库 | ✅ 桌面 JVM 验证 | 已抽成独立 Gradle 工程；清单、安装、启动命令组装、JSON 引导入口在桌面 JVM 跑通 |
| 主页与 3D 皮肤 | ✅ | 按上游布局/配色/相机/UV/动画转译；`v0.2.0-skin` 起可装机查看 |
| 离线账户 | ✅ | 本地新增/选择/删除，UUID 按 `MD5("OfflinePlayer:<name>")` 置 v3 位；存于 `UserDefaults` |
| 微软 / 外置登录 | ⚠️ 仅入口 | 已有三入口 UI；真正走完 OAuth / authlib-injector 依赖 fclcore token 体系接入，尚未完成 |
| iOS 进程内启动 JVM | ⚠️ **当前卡点** | 2026-12-16 已拆除全部 HID/dlsym/objc_exception/abort hook，回到纯 JVM 探针基线；Release 交叉编译通过，**真机 JVM 启动尚未验证成功**。iOS 27.2 模拟器外壳已修复并能持续运行，探针正确返回 `-10 包内没有 java_runtimes`（模拟器产物未带 JDK） |
| Swift 调用 fclcore 下载/安装 | ❌ 未接 | iOS 目前只跑最小探针 `FCLSmoke`，没有调用 `FCLBootstrap` 的 install / command |
| 游戏渲染、输入、虚拟按键 | ❌ 未接 | GLFW / LWJGL / OpenGL 游戏链路尚未打通 |
| 从 App 内下载并进入 MC | ❌ 未完成 | 当前只是启动器外壳、核心库与运行时基础设施 |

### 当前状态：纯 JVM 干净基线（2026-12-16）

此前 `b001875` 上的绕过链已全部移除：删除 `App/HIDPatch.{h,m}`，`AppDelegate` 不再安装 hook，`JVMBridge` 不再显式 `dlopen(libjvm)` 或做 rebind，`CrashCatcher` 不再接管崩溃信号，只在 `JLI_Launch` 前把信号恢复为 `SIG_DFL`。

- `minimal: true` 现在只传 `-Djava.awt.headless=true` 与 `-Djava.class.path=<fclcore-all.jar>`；**不加载** `PojavClassLoader`、`patchjna_agent`、LWJGL、AWT/Cacio，也不再无条件加 `-XX:+MirrorMappedCodeCache`（仅 iOS 26+）。
- full 模式按上游 Amethyst 改为 Java 8 / Java 17+ 两套 cacio 配置：17+ 使用 `com.github.caciocavallosilano.*`、完整的 `--add-exports/--add-opens` 与 `-Xbootclasspath/a`；设置 `LD_LIBRARY_PATH=""`、`INTERNAL_JLI_PATH`、`AME_SKIP_JNI_GLFW`；`JLI_Launch` 末四个开关改为 `FALSE, TRUE, FALSE, TRUE`。
- 上游源码与打包二进制对照说明：Amethyst 的 JDK 是 `--enable-headless-only` 的 iOS 定制构建，`libawt_xawt` 是空实现桩；`java-17/21/25` 的 `libjvm` 不链接 UIKit/AppKit/IOKit。之前把问题直接归为“libjvm 必调 HID”缺少证据，而 dlsym 子串拦截会误伤 `hidden` 等符号，吞异常/把 abort 改成 pthread_exit 都会破坏 JVM 状态。
- **GitHub Actions 证据**：`build` run `49776303440`（`885a2e2`）的 `syntax` 与 `ios` Release 编译/打包均 success；这只证明编译打包。
- **iOS 27.2 模拟器：早退已修**。`xcode-27` 托管 runner 为 macOS 27.0.1 / Xcode 27.1 / Apple M1 Virtual，`kern.hv_support=0`。系统 Settings 对照可稳定存活；FCL 原先只跑到 ObjC pre-main 构造器，未进 `didFinishLaunching`。补上 `UIApplicationSceneManifest` + `Sources/App/SceneDelegate.swift` 后，run `49813397734`（`4c8fd65`）实测 `BUILD SUCCEEDED`、`simctl install` rc=0、console-pty 输出 pre-main → `didFinishLaunching` → `SceneDelegate window made key and visible`，PID 8622 持续存活超过 31 秒并被正常 terminate。写 `.run-jvm-probe` 后重启，新 PID 9754 存活，`jvm-probe-result.txt` 写入 `code=-10 包内没有 java_runtimes 耗时 0 ms`，`jvm-running.flag` 不存在。模拟器仍不是真机，不能验证 arm64 设备 JDK/JIT/HID。

真机触发方式：自检页点「运行 JVM 探针」→ 上滑完全杀掉 App → 重新打开。探针由 `AppDelegate` 在 runloop 启动 1 秒后派到后台队列执行，只有 `Documents/.run-jvm-probe` 存在时才跑。

- 结果：`Documents/jvm-probe-result.txt`
- 完整日志：`Documents/jvm-smoke.log`（追加、无缓冲）
- 运行标记：`Documents/jvm-running.flag`（正常返回才删除，残留说明上次没干净退出）
- 成功判据：结果 `code=0`、日志出现 Java 已启动。历史 `[HIDPatch]` 日志已随文件删除，不应再出现。

## 下载与安装

当前 GitHub 上**最新已发布的测试包**仍是 2026-12-11 的 `v0.3.0-fishhook`，不包含 2026-12-16 的干净基线。`v0.3.1-rebind` 只是历史标签，没有对应 Release。用户明确要求 JVM 验证完成前不上传新 Release。

| 项目 | 值 |
|---|---|
| 版本 | `v0.3.0-fishhook`（prerelease） |
| 资产 | [FCL-v0.3.0-fishhook.ipa](https://github.com/mdy114514mdy/fcl-ios/releases/download/v0.3.0-fishhook/FCL-v0.3.0-fishhook.ipa) |
| 大小 | 220,283,334 字节 |
| SHA-256 | `2b55e206b4a51ca9cb94d233db84297043d48edfbe0d4cf7d8b7bf830607b836` |

安装方式：TrollStore 直装；或用 Sideloadly 等工具重签，并勾选重签所有 Mach-O。包是未签名 Release 构建，运行时四套 JDK、Frameworks、libs 已 bundled，但仍需目标设备提供 `get-task-allow` 及 StikDebug JIT 授权。

**这版可以看主页、皮肤、JIT 状态与运行时自检，点启动还不能玩游戏。**

## 构建

### 环境要求

| 组件 | 要求 |
|---|---|
| iOS 构建 | macOS + Xcode 16.x + XcodeGen；工程最低 iOS 17.0，Swift 5.9 |
| CI runner | `macos-15`（`ubuntu-latest` 只跑 `swiftc -parse` 语法自检） |
| 打包网络 | 需要从 `Taylen27/Amethyst-iOS` release 下载运行时（约 215 MB） |
| fclcore | JDK 17 或更新 + Gradle；Kotlin JVM 插件 2.4.10 |
| 签名 | CI 产物不签名；装机侧用 TrollStore 或自带重签的侧载工具 |

`fclcore/` 目前**没有提交 Gradle Wrapper**，需要本机安装 Gradle，或先自行生成 wrapper。

### 1. 生成 Xcode 工程并编译（只用 Release）

```bash
git clone https://github.com/mdy114514mdy/fcl-ios.git
cd fcl-ios
brew install xcodegen

xcodegen generate --spec project.yml
xcodebuild \
  -project FCL.xcodeproj \
  -scheme FCL \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  build
```

期望结果：日志出现 `** BUILD SUCCEEDED **`，产物位于 `build/DerivedData/Build/Products/Release-iphoneos/FCL.app`。

> 不要用 Debug 产出装机包。Xcode 16 的 Debug 默认 `ENABLE_DEBUG_DYLIB=YES`，主二进制只是 Previews stub，真实代码在 `FCL.debug.dylib`，重签工具容易出错。仓库里的 `Scripts/build.sh` 还是旧的小工具，仍写 Debug，不应当作发版脚本。

上一步只得到裸 App，**还不含 JDK**。`Resources/fclcore-all.jar` 已在仓库内，直接参与编译；需要更新它时见下一节。

### 2. 塞入 bundled 运行时并打 ipa（与 CI 一致）

```bash
AME_URL="https://github.com/Taylen27/Amethyst-iOS/releases/download/release/Amethyst.ipa"
curl -L --retry 3 --retry-delay 2 --connect-timeout 20 -o amethyst.ipa "$AME_URL"

# 上游改过 asset 名，HTTP 200 也可能只下回几字节；必须校验大小
SIZE=$(stat -f%z amethyst.ipa)
[ "$SIZE" -ge 100000000 ] || { echo "运行时下载异常: $SIZE 字节"; head -c 300 amethyst.ipa; exit 1; }

rm -rf amethyst && mkdir -p amethyst
unzip -q amethyst.ipa -d amethyst
SRC=amethyst/Payload/AngelAuraAmethyst.app

APP=build/DerivedData/Build/Products/Release-iphoneos/FCL.app
mkdir -p "$APP/runtime"
cp -R "$SRC/java_runtimes" "$SRC/Frameworks" "$SRC/libs" "$APP/runtime/"
for d in libs_caciocavallo libs_caciocavallo17; do
  if [ -d "$SRC/$d" ]; then cp -R "$SRC/$d" "$APP/runtime/"; fi
done

# 四套 JDK 必须都在，java-8 的 libjli 在 lib/jli/，其余在 lib/
for v in 8 17 21 25; do
  d="$APP/runtime/java_runtimes/java-$v-openjdk"
  [ -d "$d" ] || { echo "缺 java-$v-openjdk"; exit 1; }
  [ -f "$d/lib/libjli.dylib" ] || [ -f "$d/lib/jli/libjli.dylib" ] || { echo "java-$v 缺 libjli.dylib"; exit 1; }
done

rm -rf Payload dist && mkdir -p Payload dist
cp -R "$APP" Payload/
zip -qry dist/FCL-release-unsigned.ipa Payload   # Payload 必须小写且在仓库根打包
unzip -l dist/FCL-release-unsigned.ipa | head -6
shasum -a 256 dist/FCL-release-unsigned.ipa
stat -f%z dist/FCL-release-unsigned.ipa
```

期望结果：`runtime/` 下有 `java_runtimes/`、`Frameworks/`、`libs/` 以及存在的 `libs_caciocavallo*`；ipa 内路径以 `Payload/FCL.app/` 开头；四套 JDK 校验全部通过。

实测参考（不是每次构建固定不变的值）：`main @ b001875` 的 CI run `48922328016` 两个 job 均成功，上传的 `FCL-release-ipa` artifact 为 **217,280,867 字节**（约 207.2 MiB），`FCL-unsigned-app` artifact 为 **222,027,615 字节**（约 211.7 MiB）。最新构建的字节数与 sha256 会写在 Actions run 的 step summary 里，以当次输出为准。

### 3. fclcore：纯 JVM 编译与验证

`fclcore/` 是可脱离 Android/Xcode 单独构建的 Gradle 工程。在仓库根执行：

```bash
gradle -p fclcore compileJava compileKotlin
gradle -p fclcore jar fatJar
```

产物在 `fclcore/build/libs/`：

| 产物 | 实测内容 |
|---|---|
| `fclcore-0.1.0.jar` | 1,279 条目、1,211 个 `.class`，不包含 Kotlin 运行时依赖；历史交接记为 1.9 MB 左右 |
| `fclcore-0.1.0-all.jar` | 9.3 MiB uber jar，6,029 条目、5,591 个 `.class`，含 `FCLSmoke`、`FCLBootstrap` 与全部依赖；仓库根 `Resources/fclcore-all.jar` 是它的拷贝 |

验证任务（桌面 JVM，需联网访问 Mojang / 依赖仓库；下列数字来自 2026-12-05～12-07 的桌面实测记录）：

| 命令 | 作用 | 实测参考 |
|---|---|---|
| `gradle -p fclcore smoke` | version manifest → 1.20.1 → version json | 1,404 ms；1,133 个候选版本；version json 35,038 字节 |
| `gradle -p fclcore installSmoke` | 全量下载依赖库、client.jar、assets 索引并校验 | 88 个库共 62.4 MB / 24.8 s，SHA-1 全匹配；client.jar 23 MB / 2.9 s；assets 索引 1.0 s |
| `gradle -p fclcore launchSmoke` | 组装 1.20.1 启动命令行 | 36 段、0 个未展开占位符、classpath 37 个 jar |
| `gradle -p fclcore bootstrap -PbootstrapArgs="selfcheck /绝对路径/selfcheck.json"` | 跑 `FCLBootstrap`，结果写 JSON | `ok:true`、args 35、37 jar |

`FCLBootstrap` 三个子命令：`selfcheck <out.json>`、`install <root> <version> <out.json>`、`command <root> <version> <out.json> <java> <user> <uuid>`。成功为 `{"ok":true,...}`，失败也写 JSON（`ok:false`、`error`、前 8 层 trace），方便 iOS 侧只读结果、不调 JNI。

改过 `fclcore` 的 Java 引导入口后，要把新的 `fclcore/build/libs/fclcore-0.1.0-all.jar` 拷到 `Resources/fclcore-all.jar` 并提交，否则 iOS 打的还是旧 jar。当前 iOS 侧只直接跑过最小探针 `FCLSmoke`；`install` / `command` 还没有接线到 Swift。

## 目录结构

```text
App/                         Info.plist、FCL.entitlements、Bridging-Header.h
  EntitlementProbe.m         get-task-allow 与 CS_DEBUGGED 的 ObjC 探针
  fishhook/                  第三方 fishhook（BSD 许可，当前无调用方；HIDPatch 已删除）
Sources/
  App/                       @main AppDelegate、SceneDelegate、RootView、SwiftUI 外壳
  Core/                      Models、AppState（运行时状态/实例状态）
  JIT/                       JITCapability、StikDebugBridge、JITManager、JITFailure、协议笔记
  Runtime/                   JDKProbe、JITDiagProbe、RuntimeLocator
  Account/                   AccountStore、AddAccountView
  Skin/                      PlayerModel、PlayerAnimations、SolidSkinLayer（SceneKit 皮肤）
  Launch/                    JVMBridge（libjli / JLI_Launch / 探针）、CrashCatcher
  UI/                        HomeView、LeftMenu、VersionRow、JITBanner、诊断页、SkinSceneView、Theme
Resources/                   Assets.xcassets、上游壁纸/皮肤、fclcore-all.jar
fclcore/                     独立 Java/Kotlin 核心库（java-library，JDK 17）
  src/main/java/             FCLSmoke、InstallSmoke、LaunchSmoke、LaunchCommandBuilder、FCLBootstrap
  src/main/java/com/tungsten/fclcore/   从上游抽出的核心代码
  src/main/resources/assets/ 版本表、别名表、补丁 jar、默认皮肤等运行时资源
  platform-pending/          5 个仍依赖 Android/未回归的源文件，不参与编译
.github/workflows/build.yml  syntax（ubuntu）+ ios（macos-15）双 job、打包与 artifact
.github/workflows/ios27-simulator.yml  手动 iOS 27 模拟器诊断
.github/workflows/remote-mac.yml       upterm 持久远程 macOS runner（默认 240 分钟）
project.yml                  XcodeGen 唯一工程真源
Scripts/build.sh             早期本地脚本（Debug，已过时）
TASKS.md                     11 阶段 / 200 条任务与勾选记录
fcl-dev.txt                  逐轮交接日志与实测数字
README.md / LICENSE / NOTICE
```

`fclcore/platform-pending/` 目前是 `download/ProcessService.kt`、`game/World.java`、`launch/DefaultLauncher.java`、`util/platform/MemoryUtils.java`、`util/skin/NormalizedSkin.java`，不在默认编译路径里。

## 已知问题与构建陷阱

| 现象 | 根因 | 处置 |
|---|---|---|
| 起 JVM 时崩在 IOKit / BKSHID | 旧实验把原因归给 libjvm，但上游不拦 HID 且运行时为定制构建；真正触发源待用最新真机堆栈确认 | `885a2e2` 已删除全部 hook 做干净基线；不要再恢复 dlsym/abort 绕过 |
| 探针日志 0 字节 | `freopen` 默认块缓冲，进程被信号杀死时没 flush | `CrashCatcher` 只保留追加模式 `"a"` + `setvbuf(_IONBF)`；不再拦截信号，交给系统生成 `.ips` |
| 设了 `DYLD_PRINT_LIBRARIES=1` 却没有 `dyld: loaded:` | dyld 只在进程瞬间读环境变量，运行时 `setenv` 无效 | 由启动器/CI 在进程外注入；进程内用 `JVMBridge.dumpImages` 的 `_dyld_get_image_name`。无效 `setenv` 已从 `CrashCatcher` 删除 |
| JVM 与 SwiftUI 同时活跃时崩 `AppGraph.shared may only be set once` | 完整 JVM/AWT 会建 UI 或占住线程 0，与 SwiftUI 生命周期冲突 | 当前仅做最小 headless 探针；真启动游戏必须做「界面完全退场、JVM 接管」 |
| `Debug` 包主二进制很小、搜不到类名 | Xcode 16 Debug 生成 Previews stub + `FCL.debug.dylib` | 一律 `-configuration Release` 再验代码是否编入 |
| Amethyst 运行时下载回 9 字节 `Not Found` | 上游改过 tag / asset 名 | CI 已改到 `release/Amethyst.ipa` 并加 `< 100 MB` 失败守卫 |
| iOS 27.2 模拟器 App 启动即消失（已修） | 只有传统 AppDelegate、缺 `UIApplicationSceneManifest`；进程过 dyld 构造器后在 didFinish 前退出，无 `.ips` | `4c8fd65` 增加 `UIApplicationSceneManifest` 与 `SceneDelegate`，窗口创建/探针调度移入 scene；console-pty 与 pgrep 已验证存活 |
| 给模拟器塞 macOS arm64 Temurin JDK 后探针 `code=-2` | dyld 报 `incompatible platform (have 'macOS', need 'iOS-simulator')`；设备版 Amethyst JDK 则是 platform=iOS，也不匹配模拟器 | `d714898` 的 `host_jdk_probe` 实验仅证明 `JVMBridge` 能干净返回 dlopen 错误；要真跑模拟器 JVM 需单独构建 iOS-simulator 平台 JDK，真机则用 bundled runtime IPA |
| `Sources/JIT/README.md` 的判据写成 mmap | 该笔记停更在 CS_DEBUGGED 修正之前 | 以 `Sources/JIT/JITCapability.swift` 和 `Runtime/JITDiagProbe.swift` 的当前实现为准 |
| 包里版本号像 0.1.0 | `project.yml` 的 `MARKETING_VERSION` 长期未随 tag 调整；版本以 GitHub tag / Release 为准 | 本轮只修文档，未改版本配置 |

CI 规则：macOS job 排队超过约 72 秒仍没分到 runner 就取消重试；是否真正分到 runner 看 `status == in_progress`，不要相信 queued 状态下的 `started_at`。GitHub 官方限制：托管 runner 单 job 最多 **6 小时**，所以 `remote-mac.yml` 默认存活 240 分钟、`timeout-minutes: 360`，8 小时无法配置；`kern.hv_support=0` 也意味着只能跑 iOS Simulator，不能嵌套建虚拟机。

## 路线图

1. **当前**：模拟器外壳与探针调度已验证；下一步用 bundled runtime 的干净基线 IPA 在**真机**取 `jvm-smoke.log` / `.ips`，确认真实 JVM 能否启动。模拟器产物不带设备 JDK，不用于判断 JVM 成功。
2. 把 `FCLBootstrap` 的 `selfcheck / install / command` 接到 Swift 侧，完成实机下载、补全 assets、组装启动参数。
3. 做「SwiftUI 退场、JVM 接管 thread 0」的架构切换，目标进入 Minecraft 1.20.1 主菜单。
4. 接渲染（GLFW/LWJGL/OpenGL 桥）、输入与虚拟按键、微软/外置登录，最后才是可对外发布的新版本。

## 许可证

GPL-3.0。见 [LICENSE](LICENSE) 与 [NOTICE](NOTICE)。分发二进制时必须同时提供完整对应源码。
