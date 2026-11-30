# TASKS.md — fcl-ios 目标拆解（175 个小任务）

> 目标：**FCL 的 iOS 移植达到可用**（能装版本 → 起 JVM → 进游戏 → 能玩）。
> 粒度：单条 15 分钟 – 2 小时，能独立提交、有可验证判据。
> 勾选状态由实现者维护；每完成一批就 commit + push 触发 macos-15 CI。

---

## 阶段 1 · JIT 授权与首启（T001–T025）

> 用户需求原文：「支持使用stickdebug获取jit权限……用户第一次进app会自动下载多个版本的jdk，像fcl一样实时汇报下载进度，下载好后进入app，检测当前环境是否有jit权限，如果有就在界面上方提示3秒绿色的"✅已获取JIT权限"，否则显示红色的"❌未获取JIT权限"且并不会消失。不要参考之前项目的代码！！！！！」
>
> **本阶段全部重写，禁止复制旧的 CraftLauncher 实现**。只允许参考上游 StikDebug / StikJIT 官方源码与文档：
> - 源码：`E:\deepseek\StikDebug-src`（2026-11-30 clone，含 `Views/HomeView.swift` 的深链解析、`Device/JITEnableContext.swift`）
> - 官方集成指南：`E:\deepseek\StikJIT_INTEGRATION.md`（22 KB，Part 1 = iOS 26 JIT 协议，Part 2 = 集成 StikDebug）

### 1.1 协议与前置条件（T001–T007）
- [x] T001 把两份参考资料的关键结论写进 `Sources/JIT/README.md`（本地存档，不入构建）
- [x] T002 第一版只做 **StikDebug URL scheme** 一种方式，不做 Built-in StikJIT / Wait for Debugger
- [x] T003 `Info.plist` 加 `LSApplicationQueriesSchemes` = `["stikdebug"]`（否则 canOpenURL 永远 false）
- [x] T004 侧载签名的 entitlements 确认含 `get-task-allow`（否则 JIT 必失败，错误信息要指出来）
- [x] T005 写 `JITCapability.probe()`：`mmap(PROT_READ|WRITE)` → `mprotect(PROT_READ|WRITE|EXEC)`，成功即 JIT 可用
- [x] T006 处理 probe 误判：连续 3 次 mprotect 成功才算 true；失败保留 errno 供日志
- [x] T007 写 `TXM/SPTM` 检测（present / not present / unknown），unknown 不当 absent 处理

### 1.2 发起与回调（T008–T014）
- [x] T008 构造深链：`stikdebug://enable-jit?bundle-id=<Bundle.main.bundleIdentifier>&pid=<getpid()>`
- [x] T009 TXM present 时追加 `script-name=universal.js`（每个 app 写死一个脚本，不做运行时脚本选择）
- [x] T010 `canOpenURL("stikdebug://")` 判定 StikDebug 是否安装，未装走引导
- [x] T011 `UIApplication.open` 之后进入「等待回前台」状态（StikDebug 会重启目标 app）
- [x] T012 回前台后自动重测：`probe()` 轮询 5 s × 3 次，成功即算拿到
- [x] T013 冷启动也要重测一次（进程是新的，JIT 可能已继承）
- [x] T014 结果写入 `JITState`（unknown / granted / denied + 原因码），供 UI 与启动链读取

### 1.3 顶部状态条（T015–T018）
- [x] T015 组件 `JITBanner`：成功「✅已获取JIT权限」绿色，3 秒后自动淡出
- [x] T016 失败「❌未获取JIT权限」红色，**常驻不可关闭**，点击展开原因与解决步骤
- [x] T017 失败原因分五类：未装 StikDebug / 未连接隧道 / 未挂载 DDI / 无 get-task-allow / 系统不支持
- [x] T018 每次进前台重新评估横幅，避免"绿条已消失但权限掉了"的状态错位

### 1.4 运行时随包打包（T019–T024）— 已改为 bundled，不再现场下载

> **2026-11-30 用户修正**：现场下载解压的 JDK 没有签名，iOS 会拒绝加载（`code signature invalid`）。运行时必须打进 ipa、随 app 一起重签。来源用 `Taylen27/Amethyst-iOS` 1.2.0（该修复版自带最新 JDK）。
> 已用 HTTP Range 读中央目录核实（ipa 215,286,120 B / 600 条目）：`java-8/17/21/25-openjdk` 四套齐全，另有 `Frameworks/`（lwjgl33、lwjgl34、libgl4es_114、libtinygl4angle、libMobileGL、libOSMesa.8、libopenal、libMoltenVK、libEGL/libGLESv2 等）与 `libs/`（launcher.jar、gson、patchjna_agent、arc_dns_injector）。

- [x] T019 核实 Amethyst 1.2.0 内含 java-8/17/21/25 四套 JDK（Range 读中央目录，600 条目）
- [ ] T020 CI：下载 `Amethyst-1.2.0.ipa`（215 MB）并解出 `java_runtimes/`、`Frameworks/`、`libs/`、`libs_caciocavallo*`
- [ ] T021 CI：塞进 `FCL.app/runtime/`（随 app 重签，绕开签名问题）
- [ ] T022 打包前校验：4 套 JDK 目录都在，每套有 `libjli.dylib`（java-8 在 `lib/jli/` 下）
- [ ] T023 运行时定位器优先读 `<Bundle>/runtime/`，缺失才回落 Documents（真机上 Documents 必然加载失败）
- [ ] T024 记录带 runtime 的 ipa 体积与 sha256，确认运行时真的进去了

### 1.5 收尾（T025）
- [ ] T025 真机验证清单：TrollStore 装（有 get-task-allow）/ Sideloadly 重签 / 无 StikDebug / 未连隧道，四种组合各跑一遍并记录界面表现

### 阶段 1 与主线的顺序

**JIT 已提到最前面（阶段 1），先于一切**：没有可写可执行内存，`JLI_Launch` 起不来；而且在 iOS 上拿不到 JIT 时，即便能起 JVM 也会卡到不可用。iOS 26 的 TXM/SPTM 机型需要脚本协议，第一版可以只在「TXM 不存在 + TrollStore」组合上先跑通，再补 `universal.js`。

---

## 阶段 2 · 工程与 CI（T026–T037）

- [ ] T026 在 `project.yml` 增加 `FCLCore.wrapper` 资源打包目录（预留 jar 位）
- [ ] T027 CI 增加 `fclcore` 独立构建 job（ubuntu + JDK 21 + `gradlew jar`）
- [ ] T028 CI 把 jar 作为 artifact 传给 ios job
- [ ] T029 CI 里校验 jar 内 class 数 > 500，低于则失败
- [ ] T030 仓库加 `.gitattributes`，强制 `*.sh`/`*.yml` 用 LF
- [ ] T031 加 `Scripts/verify.sh`：本地一键跑 fclcore 编译 + xcodebuild
- [ ] T032 README 补「当前能力/不能做什么」表格，随进度更新
- [ ] T033 建立 `CHANGELOG.md`，按版本记录
- [ ] T034 CI 增加 ipa 大小回归阈值（超过预期 ±20% 报警）
- [ ] T035 CI 失败时把 build.log 作为 artifact 上传
- [ ] T036 给仓库加 issue 模板（bug / 构建失败 / 装机问题）
- [ ] T037 每次 push 自动在 step summary 里贴 ipa 的 sha256 与字节数（已有，确认稳定）

## 阶段 3 · fclcore 脱 Android（T038–T085）

### 3.1 构建模块化（T038–T043）
- [ ] T038 `fclcore/build.gradle.kts` 加 `--add-modules jdk.zipfs` 编译参数
- [ ] T039 验证 `CompressingUtils` 的 zipfs 用法在 JDK 21 下编译通过
- [ ] T040 把 `platform-pending/` 纳入 CI 的「待修清单」统计（数量只减不增）
- [ ] T041 给 fclcore 加 `checkstyle` 或 `ktlint`（可选，暂不阻断）
- [ ] T042 建 `fclcore/src/test/java` 骨架与 JUnit 5 依赖
- [ ] T043 第一个单测：`VersionNumber` 比较（验证构建链路）

### 3.2 进程与安装器（T044–T055）
- [ ] T044 读透 `InstallerProcessRunner.kt` 的 5 个 Android 依赖点
- [ ] T045 抽出 `ProcessLauncher` 接口（启动/等待/杀进程/读流）
- [ ] T046 写纯 JVM 实现 `JavaProcessLauncher`（ProcessBuilder）
- [ ] T047 去掉 `Context`/`ActivityManager`，改用 `ProcessHandle` 判断存活
- [ ] T048 把 `R.string.*` 调用替换为常量或注入的字符串表
- [ ] T049 日志回调从 `Consumer<String>` 改为可注入 sink
- [ ] T050 进度回调（onTick）改为 `LongConsumer` 注入
- [ ] T051 加超时与取消（`Future.cancel` + 强杀）
- [ ] T052 让 `ForgeNewInstallTask` 用新接口编译通过
- [ ] T053 让 `NeoForgeOldInstallTask` 用新接口编译通过
- [ ] T054 让 `OptiFineInstallTask` 用新接口编译通过
- [ ] T055 安装器跑一次真 Forge 安装（桌面），确认产物 jar 生成

### 3.3 图片与皮肤（T056–T063）
- [ ] T056 把 `Texture.java` 的 `android.graphics.Bitmap` 换成 `BufferedImage`
- [ ] T057 `PNGFakeFXUtils` 用 `javax.imageio` 重写读/写 PNG
- [ ] T058 皮肤裁剪（64×64 → 头/身/腿）用 `BufferedImage.getSubimage`
- [ ] T059 皮肤渲染成头像 PNG，输出到缓存目录
- [ ] T060 单测：给一张 64×64 皮肤，验证输出 8×8 头像尺寸
- [ ] T061 处理无头 JRE（`java.awt.headless=true`）下的 ImageIO 可用性
- [ ] T062 `YggdrasilServer` 用新图片层重新编译
- [ ] T063 本地起 YggdrasilServer，curl 拿一次 texture 响应

### 3.4 任务框架与网络（T064–T071）
- [ ] T064 定位 `Task.java` 7 处符号缺失的具体类型
- [ ] T065 补 fakefx 缺失的属性类（或换标准库实现）
- [ ] T066 让 `Task.java` 编译通过
- [ ] T067 修 `HttpRequest.java` 的符号
- [ ] T068 修 `HttpServer.java`（NanoHTTPD 2.3.1 已加依赖）
- [ ] T069 单测：本地起 HttpServer 返回 200
- [ ] T070 单测：HttpRequest 走一次 https 请求（可用 example.com）
- [ ] T071 修掉剩余 Java 编译错误，`compileJava` 归零

### 3.5 平台隔离收尾（T072–T085）
- [ ] T072 `DefaultLauncher.java` 回归（去掉 Android 依赖）
- [ ] T073 `game/World.java` 回归（存档解析）
- [ ] T074 `task/Schedulers.java` 回归（线程调度）
- [ ] T075 `util/platform/MemoryUtils.java` 回归（内存查询改读 /proc 或 JVM API）
- [ ] T076 `util/skin/NormalizedSkin.java` 回归
- [ ] T077 `download/ProcessService.kt` 决定：改造或彻底删除
- [ ] T078 `mod/RemoteModCache` 换成文件实现后，补一条单测（命中/过期/负缓存）
- [ ] T079 删除 `platform-pending/` 里已回归的文件
- [ ] T080 `FCLPath` 增加 iOS 沙盒路径注入的单元验证
- [ ] T081 `FCLApp.Context` 写一个 iOS 侧的测试替身（Swift 侧用不到，Java 侧测）
- [ ] T082 全仓 grep 确认 0 处 `import android`
- [ ] T083 全仓 grep 确认 0 处 `import androidx`（除 compileOnly 注解）
- [ ] T084 生成一份「仍然依赖平台」的清单写进 fcl-dev.txt
- [ ] T085 阶段验收：`compileJava` 0 错 + `jar` 成功

## 阶段 4 · jar 与桌面验证（T086–T100）

- [ ] T086 `gradlew jar` 产出 `fclcore.jar`
- [ ] T087 `unzip -l` 统计 class 数并记录基线
- [ ] T088 写 `tools/smoke/ManifestSmoke.java`：拉 version_manifest.json
- [ ] T089 解析 manifest 得到最新正式版号
- [ ] T090 拉该版本的 version.json 并解析 libraries
- [ ] T091 下载一个 library jar（几 MB）验证下载器
- [ ] T092 校验 sha1
- [ ] T093 打印耗时与字节数作为基线
- [ ] T094 smoke 跑通后写进 fcl-dev.txt 当「这层是活的」证据
- [ ] T095 桌面跑一次「扫描本地版本目录」
- [ ] T096 桌面跑一次「安装 Fabric」到临时目录（需网络）
- [ ] T097 桌面跑一次「解析一个 mod jar 的元数据」
- [ ] T098 记录三个 smoke 的耗时，作为 iOS 侧性能预期
- [ ] T099 把 jar 依赖收敛成 `fclcore-all.jar`（fat jar，便于塞进 ipa）
- [ ] T100 阶段验收：三个 smoke 全绿

## 阶段 5 · iOS 运行时接入（T101–T125）

- [ ] T101 确认 iOS 侧 JRE 来源（Amethyst 的 java-21/25 或自建）
- [ ] T102 把 JRE 塞进 `.app/runtime/`（bundled 模式）
- [ ] T103 写 `RuntimeLocator.swift`：三层兜底找 libjli
- [ ] T104 写 `JVMBridge.m`：`JLI_Launch` 14 参数封装
- [ ] T105 argv[0] 固定为 `<javaHome>/bin/java`
- [ ] T106 确认 `JLI_Launch` 在主线程调用 + 0.35s 让视图就绪
- [ ] T107 装配 `-Xmx` / `-Xss2m` / code cache 参数
- [ ] T108 装配 `-Djava.library.path`（natives + Frameworks）
- [ ] T109 装配 classpath：fclcore-all.jar + LWJGL 补丁 jar
- [ ] T110 `freopen` 重定向 stdout/stderr 到 Documents/logs
- [ ] T111 `sigaction` 捕获 SIGSEGV/BUS/ILL 写 backtrace
- [ ] T112 写 `jvm-running.flag` 标记异常退出
- [ ] T113 启动前预检（jar 存在/libjli 可读/内存足够）
- [ ] T114 预检失败给出可读原因（不弹裸崩溃）
- [ ] T115 用 fclcore 的 `JavaVersion` 决定用哪个 JRE
- [ ] T116 首启流程：解压 runtime → 校验 → 标记已装
- [ ] T117 解压用 raw deflate（`inflateInit2(-15)`），别用 Compression 框架
- [ ] T118 解压后校验 Mach-O magic
- [ ] T119 运行时完整性自检页（路径/文件数/版本）
- [ ] T120 把 fclcore 的路径常量（FCLPath）指向 iOS 沙盒
- [ ] T121 让 fclcore 的下载器在 iOS 上跑（网络权限）
- [ ] T122 让 fclcore 的版本解析产出可启动的 classpath
- [ ] T123 首次「点启动不崩」里程碑
- [ ] T124 进主菜单里程碑
- [ ] T125 阶段验收：日志里出现 MC 主菜单的渲染帧

## 阶段 6 · 渲染（T126–T140）

- [ ] T126 选定后端：GL4ES / MobileGL(Vulkan) / ANGLE 三选一先做 GL4ES
- [ ] T127 引入 `libgl4es_114.dylib` 并重签
- [ ] T128 写 `EGLBridge`：创建 EGLSurface 绑到 UIView 的 layer
- [ ] T129 处理 Retina scale（2x/3x）
- [ ] T130 处理横竖屏切换时的 surface 重建
- [ ] T131 GLFW 补丁：`glfwCreateWindow` 返回自定义窗口
- [ ] T132 `-Dorg.lwjgl.glfw.checkThread0=false`
- [ ] T133 `-Dorg.lwjgl.opengl.libname=libgl4es_114`
- [ ] T134 帧同步：`CADisplayLink` 驱动 swap
- [ ] T135 首帧渲染成功（黑屏→菜单）
- [ ] T136 分辨率缩放策略（性能 vs 清晰度）
- [ ] T137 掉帧检测（记录 fps 到日志）
- [ ] T138 MobileGL 分支（Vulkan）作为第二后端
- [ ] T139 MoltenVK 集成验证
- [ ] T140 阶段验收：稳定 30fps 进世界

## 阶段 7 · 输入与控制（T141–T151）

- [ ] T141 `ControlLayout` 模型（归一化坐标、按实例持久化）
- [ ] T142 渲染层：按钮/摇杆绘制
- [ ] T143 编辑态：拖动、双指缩放、选中描边
- [ ] T144 触摸事件 → GLFW 事件桥（`input_bridge`）
- [ ] T145 键盘事件（外接键盘）
- [ ] T146 鼠标事件（iPad 指针）
- [ ] T147 摇杆向量映射到 WASD
- [ ] T148 组合键（Shift+左键）
- [ ] T149 长按连发
- [ ] T150 手柄支持（GCController）
- [ ] T151 阶段验收：虚拟按键能走动、能挖方块

## 阶段 8 · 下载与安装（T152–T165）

- [ ] T152 版本列表页接 fclcore 的 manifest
- [ ] T153 新建实例：选版本 + 加载器
- [ ] T154 下载 client.jar
- [ ] T155 下载 libraries（并发 + 分块）
- [ ] T156 下载 assets（3600 个对象）
- [ ] T157 完整性校验（sha1）
- [ ] T158 断点续传
- [ ] T159 镜像源切换（BMCLAPI）
- [ ] T160 进度 UI（总进度 + 当前文件 + 速度 + 剩余时间）
- [ ] T161 失败重试与错误分类
- [ ] T162 安装 Fabric
- [ ] T163 安装 Forge（走 InstallerProcessRunner）
- [ ] T164 模组管理（导入/启停/删除）
- [ ] T165 阶段验收：从零装一个 1.21.4 Fabric 实例并能启动

## 阶段 9 · 登录与账号（T166–T173）

- [ ] T166 离线登录（用户名 → UUID）
- [ ] T167 微软 OAuth 设备码流程
- [ ] T168 XSTS 换 token
- [ ] T169 拉 profile（皮肤/披风）
- [ ] T170 token 持久化（Keychain）
- [ ] T171 多账号切换
- [ ] T172 皮肤渲染用 T031–T034 的图片层
- [ ] T173 阶段验收：正版账号能进服务器

## 阶段 10 · UI（T174–T190）

- [ ] T174 首页：实例卡片 + 启动键 + 状态栏（已有骨架，接真实数据）
- [ ] T175 版本列表页（分组：正式/快照/远古）
- [ ] T176 新建实例页（版本 + 加载器 + 名称）
- [ ] T177 实例详情/设置页（内存、JRE、渲染器、参数）
- [ ] T178 下载中心（进度列表）
- [ ] T179 文件页（Documents 浏览 + 文本编辑）
- [ ] T180 日志页（实时 tail + 复制）
- [ ] T181 设置页（语言、主题、缓存清理）
- [ ] T182 崩溃报告页（读 hs_err + backtrace）
- [ ] T183 引导页（首次安装 runtime）
- [ ] T184 深色/浅色主题
- [ ] T185 图标与启动图
- [ ] T186 本地化（zh-Hans / en）
- [ ] T187 无障碍（VoiceOver 标签）
- [ ] T188 iPad 分栏布局
- [ ] T189 横屏游戏态隐藏状态栏
- [ ] T190 阶段验收：从首页到进游戏全程无死路

## 阶段 11 · 发布与合规（T191–T200）

- [ ] T191 LICENSE 与 NOTICE 随依赖变化更新
- [ ] T192 README 的 Fork 声明带上游 commit
- [ ] T193 release 工作流（tag 触发，上传 ipa）
- [ ] T194 每个 release 附 sha256 与安装说明
- [ ] T195 装机说明：TrollStore / Sideloadly / SideStore 三种
- [ ] T196 已知限制清单（JIT、App Store 不可用）
- [ ] T197 商标合规检查（不用 Minecraft 字样与官方素材）
- [ ] T198 源码完整性检查（GPL §6：构建脚本与工程文件齐全）
- [ ] T199 在干净机器上从零 clone 构建一次验证
- [ ] T200 v1.0 发布

---

## 优先级说明

- **执行顺序 = 文档顺序 = 编号顺序**（JIT 已提到最前，因为 iOS 上拿不到 JIT 会卡到没法用）。
- **第一优先**：阶段 1（T001–T025）JIT 检测 + 深链申请 + 顶部横幅 + 首启四套 JDK 下载。
- **阻塞链**：T038–T085（fclcore 编译归零）→ T086–T100（jar + 桌面 smoke）→ T101–T125（起 JVM）→ T126–T140（出画面）。
- 阶段 10（UI）在主链路走通前只做骨架占位，做了也没法验证。
- 输入桥（T144）是「能进」到「能玩」的分界线。
- 阶段 11（T191–T200）每完成一批就同步更新，别攒到最后。
