# TASKS.md — fcl-ios 目标拆解（175 个小任务）

> 目标：**FCL 的 iOS 移植达到可用**（能装版本 → 起 JVM → 进游戏 → 能玩）。
> 粒度：单条 15 分钟 – 2 小时，能独立提交、有可验证判据。
> 勾选状态由实现者维护；每完成一批就 commit + push 触发 macos-15 CI。

---

## 阶段 0 · 工程与 CI（T001–T012）

- [ ] T001 在 `project.yml` 增加 `FCLCore.wrapper` 资源打包目录（预留 jar 位）
- [ ] T002 CI 增加 `fclcore` 独立构建 job（ubuntu + JDK 21 + `gradlew jar`）
- [ ] T003 CI 把 jar 作为 artifact 传给 ios job
- [ ] T004 CI 里校验 jar 内 class 数 > 500，低于则失败
- [ ] T005 仓库加 `.gitattributes`，强制 `*.sh`/`*.yml` 用 LF
- [ ] T006 加 `Scripts/verify.sh`：本地一键跑 fclcore 编译 + xcodebuild
- [ ] T007 README 补「当前能力/不能做什么」表格，随进度更新
- [ ] T008 建立 `CHANGELOG.md`，按版本记录
- [ ] T009 CI 增加 ipa 大小回归阈值（超过预期 ±20% 报警）
- [ ] T010 CI 失败时把 build.log 作为 artifact 上传
- [ ] T011 给仓库加 issue 模板（bug / 构建失败 / 装机问题）
- [ ] T012 每次 push 自动在 step summary 里贴 ipa 的 sha256 与字节数（已有，确认稳定）

## 阶段 1 · fclcore 脱 Android（T013–T060）

### 1.1 构建模块化（T013–T018）
- [ ] T013 `fclcore/build.gradle.kts` 加 `--add-modules jdk.zipfs` 编译参数
- [ ] T014 验证 `CompressingUtils` 的 zipfs 用法在 JDK 21 下编译通过
- [ ] T015 把 `platform-pending/` 纳入 CI 的「待修清单」统计（数量只减不增）
- [ ] T016 给 fclcore 加 `checkstyle` 或 `ktlint`（可选，暂不阻断）
- [ ] T017 建 `fclcore/src/test/java` 骨架与 JUnit 5 依赖
- [ ] T018 第一个单测：`VersionNumber` 比较（验证构建链路）

### 1.2 进程与安装器（T019–T030）
- [ ] T019 读透 `InstallerProcessRunner.kt` 的 5 个 Android 依赖点
- [ ] T020 抽出 `ProcessLauncher` 接口（启动/等待/杀进程/读流）
- [ ] T021 写纯 JVM 实现 `JavaProcessLauncher`（ProcessBuilder）
- [ ] T022 去掉 `Context`/`ActivityManager`，改用 `ProcessHandle` 判断存活
- [ ] T023 把 `R.string.*` 调用替换为常量或注入的字符串表
- [ ] T024 日志回调从 `Consumer<String>` 改为可注入 sink
- [ ] T025 进度回调（onTick）改为 `LongConsumer` 注入
- [ ] T026 加超时与取消（`Future.cancel` + 强杀）
- [ ] T027 让 `ForgeNewInstallTask` 用新接口编译通过
- [ ] T028 让 `NeoForgeOldInstallTask` 用新接口编译通过
- [ ] T029 让 `OptiFineInstallTask` 用新接口编译通过
- [ ] T030 安装器跑一次真 Forge 安装（桌面），确认产物 jar 生成

### 1.3 图片与皮肤（T031–T038）
- [ ] T031 把 `Texture.java` 的 `android.graphics.Bitmap` 换成 `BufferedImage`
- [ ] T032 `PNGFakeFXUtils` 用 `javax.imageio` 重写读/写 PNG
- [ ] T033 皮肤裁剪（64×64 → 头/身/腿）用 `BufferedImage.getSubimage`
- [ ] T034 皮肤渲染成头像 PNG，输出到缓存目录
- [ ] T035 单测：给一张 64×64 皮肤，验证输出 8×8 头像尺寸
- [ ] T036 处理无头 JRE（`java.awt.headless=true`）下的 ImageIO 可用性
- [ ] T037 `YggdrasilServer` 用新图片层重新编译
- [ ] T038 本地起 YggdrasilServer，curl 拿一次 texture 响应

### 1.4 任务框架与网络（T039–T046）
- [ ] T039 定位 `Task.java` 7 处符号缺失的具体类型
- [ ] T040 补 fakefx 缺失的属性类（或换标准库实现）
- [ ] T041 让 `Task.java` 编译通过
- [ ] T042 修 `HttpRequest.java` 的符号
- [ ] T043 修 `HttpServer.java`（NanoHTTPD 2.3.1 已加依赖）
- [ ] T044 单测：本地起 HttpServer 返回 200
- [ ] T045 单测：HttpRequest 走一次 https 请求（可用 example.com）
- [ ] T046 修掉剩余 Java 编译错误，`compileJava` 归零

### 1.5 平台隔离收尾（T047–T060）
- [ ] T047 `DefaultLauncher.java` 回归（去掉 Android 依赖）
- [ ] T048 `game/World.java` 回归（存档解析）
- [ ] T049 `task/Schedulers.java` 回归（线程调度）
- [ ] T050 `util/platform/MemoryUtils.java` 回归（内存查询改读 /proc 或 JVM API）
- [ ] T051 `util/skin/NormalizedSkin.java` 回归
- [ ] T052 `download/ProcessService.kt` 决定：改造或彻底删除
- [ ] T053 `mod/RemoteModCache` 换成文件实现后，补一条单测（命中/过期/负缓存）
- [ ] T054 删除 `platform-pending/` 里已回归的文件
- [ ] T055 `FCLPath` 增加 iOS 沙盒路径注入的单元验证
- [ ] T056 `FCLApp.Context` 写一个 iOS 侧的测试替身（Swift 侧用不到，Java 侧测）
- [ ] T057 全仓 grep 确认 0 处 `import android`
- [ ] T058 全仓 grep 确认 0 处 `import androidx`（除 compileOnly 注解）
- [ ] T059 生成一份「仍然依赖平台」的清单写进 fcl-dev.txt
- [ ] T060 阶段验收：`compileJava` 0 错 + `jar` 成功

## 阶段 2 · jar 与桌面验证（T061–T075）

- [ ] T061 `gradlew jar` 产出 `fclcore.jar`
- [ ] T062 `unzip -l` 统计 class 数并记录基线
- [ ] T063 写 `tools/smoke/ManifestSmoke.java`：拉 version_manifest.json
- [ ] T064 解析 manifest 得到最新正式版号
- [ ] T065 拉该版本的 version.json 并解析 libraries
- [ ] T066 下载一个 library jar（几 MB）验证下载器
- [ ] T067 校验 sha1
- [ ] T068 打印耗时与字节数作为基线
- [ ] T069 smoke 跑通后写进 fcl-dev.txt 当「这层是活的」证据
- [ ] T070 桌面跑一次「扫描本地版本目录」
- [ ] T071 桌面跑一次「安装 Fabric」到临时目录（需网络）
- [ ] T072 桌面跑一次「解析一个 mod jar 的元数据」
- [ ] T073 记录三个 smoke 的耗时，作为 iOS 侧性能预期
- [ ] T074 把 jar 依赖收敛成 `fclcore-all.jar`（fat jar，便于塞进 ipa）
- [ ] T075 阶段验收：三个 smoke 全绿

## 阶段 3 · iOS 运行时接入（T076–T100）

- [ ] T076 确认 iOS 侧 JRE 来源（Amethyst 的 java-21/25 或自建）
- [ ] T077 把 JRE 塞进 `.app/runtime/`（bundled 模式）
- [ ] T078 写 `RuntimeLocator.swift`：三层兜底找 libjli
- [ ] T079 写 `JVMBridge.m`：`JLI_Launch` 14 参数封装
- [ ] T080 argv[0] 固定为 `<javaHome>/bin/java`
- [ ] T081 确认 `JLI_Launch` 在主线程调用 + 0.35s 让视图就绪
- [ ] T082 装配 `-Xmx` / `-Xss2m` / code cache 参数
- [ ] T083 装配 `-Djava.library.path`（natives + Frameworks）
- [ ] T084 装配 classpath：fclcore-all.jar + LWJGL 补丁 jar
- [ ] T085 `freopen` 重定向 stdout/stderr 到 Documents/logs
- [ ] T086 `sigaction` 捕获 SIGSEGV/BUS/ILL 写 backtrace
- [ ] T087 写 `jvm-running.flag` 标记异常退出
- [ ] T088 启动前预检（jar 存在/libjli 可读/内存足够）
- [ ] T089 预检失败给出可读原因（不弹裸崩溃）
- [ ] T090 用 fclcore 的 `JavaVersion` 决定用哪个 JRE
- [ ] T091 首启流程：解压 runtime → 校验 → 标记已装
- [ ] T092 解压用 raw deflate（`inflateInit2(-15)`），别用 Compression 框架
- [ ] T093 解压后校验 Mach-O magic
- [ ] T094 运行时完整性自检页（路径/文件数/版本）
- [ ] T095 把 fclcore 的路径常量（FCLPath）指向 iOS 沙盒
- [ ] T096 让 fclcore 的下载器在 iOS 上跑（网络权限）
- [ ] T097 让 fclcore 的版本解析产出可启动的 classpath
- [ ] T098 首次「点启动不崩」里程碑
- [ ] T099 进主菜单里程碑
- [ ] T100 阶段验收：日志里出现 MC 主菜单的渲染帧

## 阶段 4 · 渲染（T101–T115）

- [ ] T101 选定后端：GL4ES / MobileGL(Vulkan) / ANGLE 三选一先做 GL4ES
- [ ] T102 引入 `libgl4es_114.dylib` 并重签
- [ ] T103 写 `EGLBridge`：创建 EGLSurface 绑到 UIView 的 layer
- [ ] T104 处理 Retina scale（2x/3x）
- [ ] T105 处理横竖屏切换时的 surface 重建
- [ ] T106 GLFW 补丁：`glfwCreateWindow` 返回自定义窗口
- [ ] T107 `-Dorg.lwjgl.glfw.checkThread0=false`
- [ ] T108 `-Dorg.lwjgl.opengl.libname=libgl4es_114`
- [ ] T109 帧同步：`CADisplayLink` 驱动 swap
- [ ] T110 首帧渲染成功（黑屏→菜单）
- [ ] T111 分辨率缩放策略（性能 vs 清晰度）
- [ ] T112 掉帧检测（记录 fps 到日志）
- [ ] T113 MobileGL 分支（Vulkan）作为第二后端
- [ ] T114 MoltenVK 集成验证
- [ ] T115 阶段验收：稳定 30fps 进世界

## 阶段 5 · 输入与控制（T116–T126）

- [ ] T116 `ControlLayout` 模型（归一化坐标、按实例持久化）
- [ ] T117 渲染层：按钮/摇杆绘制
- [ ] T118 编辑态：拖动、双指缩放、选中描边
- [ ] T119 触摸事件 → GLFW 事件桥（`input_bridge`）
- [ ] T120 键盘事件（外接键盘）
- [ ] T121 鼠标事件（iPad 指针）
- [ ] T122 摇杆向量映射到 WASD
- [ ] T123 组合键（Shift+左键）
- [ ] T124 长按连发
- [ ] T125 手柄支持（GCController）
- [ ] T126 阶段验收：虚拟按键能走动、能挖方块

## 阶段 6 · 下载与安装（T127–T140）

- [ ] T127 版本列表页接 fclcore 的 manifest
- [ ] T128 新建实例：选版本 + 加载器
- [ ] T129 下载 client.jar
- [ ] T130 下载 libraries（并发 + 分块）
- [ ] T131 下载 assets（3600 个对象）
- [ ] T132 完整性校验（sha1）
- [ ] T133 断点续传
- [ ] T134 镜像源切换（BMCLAPI）
- [ ] T135 进度 UI（总进度 + 当前文件 + 速度 + 剩余时间）
- [ ] T136 失败重试与错误分类
- [ ] T137 安装 Fabric
- [ ] T138 安装 Forge（走 InstallerProcessRunner）
- [ ] T139 模组管理（导入/启停/删除）
- [ ] T140 阶段验收：从零装一个 1.21.4 Fabric 实例并能启动

## 阶段 7 · 登录与账号（T141–T148）

- [ ] T141 离线登录（用户名 → UUID）
- [ ] T142 微软 OAuth 设备码流程
- [ ] T143 XSTS 换 token
- [ ] T144 拉 profile（皮肤/披风）
- [ ] T145 token 持久化（Keychain）
- [ ] T146 多账号切换
- [ ] T147 皮肤渲染用 T031–T034 的图片层
- [ ] T148 阶段验收：正版账号能进服务器

## 阶段 8 · UI（T149–T165）

- [ ] T149 首页：实例卡片 + 启动键 + 状态栏（已有骨架，接真实数据）
- [ ] T150 版本列表页（分组：正式/快照/远古）
- [ ] T151 新建实例页（版本 + 加载器 + 名称）
- [ ] T152 实例详情/设置页（内存、JRE、渲染器、参数）
- [ ] T153 下载中心（进度列表）
- [ ] T154 文件页（Documents 浏览 + 文本编辑）
- [ ] T155 日志页（实时 tail + 复制）
- [ ] T156 设置页（语言、主题、缓存清理）
- [ ] T157 崩溃报告页（读 hs_err + backtrace）
- [ ] T158 引导页（首次安装 runtime）
- [ ] T159 深色/浅色主题
- [ ] T160 图标与启动图
- [ ] T161 本地化（zh-Hans / en）
- [ ] T162 无障碍（VoiceOver 标签）
- [ ] T163 iPad 分栏布局
- [ ] T164 横屏游戏态隐藏状态栏
- [ ] T165 阶段验收：从首页到进游戏全程无死路

## 阶段 9 · 发布与合规（T166–T175）

- [ ] T166 LICENSE 与 NOTICE 随依赖变化更新
- [ ] T167 README 的 Fork 声明带上游 commit
- [ ] T168 release 工作流（tag 触发，上传 ipa）
- [ ] T169 每个 release 附 sha256 与安装说明
- [ ] T170 装机说明：TrollStore / Sideloadly / SideStore 三种
- [ ] T171 已知限制清单（JIT、App Store 不可用）
- [ ] T172 商标合规检查（不用 Minecraft 字样与官方素材）
- [ ] T173 源码完整性检查（GPL §6：构建脚本与工程文件齐全）
- [ ] T174 在干净机器上从零 clone 构建一次验证
- [ ] T175 v1.0 发布

---

## 优先级说明

- **阻塞链**：T013–T060（fclcore 编译）→ T061–T075（jar + smoke）→ T076–T100（起 JVM）→ T101–T115（出画面）。
- 前四段没走通之前，UI（阶段 8）做了也没法验证，只做骨架占位即可。
- 输入桥（T119）是「能玩」和「能进」的分界线。
