# FCL for iOS

**Fold Craft Launcher 的 iOS 移植分支**（Minecraft: Java Edition 启动器）。

本项目是 [FCL-Team/FoldCraftLauncher](https://github.com/FCL-Team/FoldCraftLauncher)（GPL-3.0）的衍生作品，上游基线 commit `6ab23bd`（v1.3.4.9，2026-11-29）。非官方项目，与 FCL-Team、Mojang、Microsoft 无隶属关系。

## 当前状态：v0.1.0 — 只有界面骨架

| 能力 | 状态 |
|---|---|
| SwiftUI 首页 / 实例列表 / 状态栏 | ✅ 可用 |
| 实例增删、状态流转 | ✅ 可用（内存态） |
| Java 运行时（JRE） | ❌ 未接入 |
| nativeloader / JVM 启动 | ❌ 未接入 |
| 版本清单解析 / 资源下载 | ❌ 未接入（计划复用 fclcore） |
| 游戏渲染（GL4ES / ANGLE / MobileGL） | ❌ 未接入 |

**这个版本装到手机上只能看到界面，点启动会提示"运行时未就位"。** 别当成能玩的版本。

## 路线图

1. **阶段一（当前）**：可编译的 SwiftUI 壳 + CI 绿。
2. **阶段二**：把上游 `com.tungsten.fclcore`（548 个纯 Java 文件，Android 依赖仅约 14 处）抽成独立 `java-library` 并脱 Android 化，产出 `fclcore.jar`。
3. **阶段三**：接入 iOS JRE + nativeloader（参考 PojavLauncher iOS 的 `JavaLauncher`），跑通"下载版本 → 启动 JVM → 进主菜单"。
4. **阶段四**：渲染后端与虚拟按键（FCL 的控制布局格式）。

## 构建

需要 macOS + Xcode 16.x + [XcodeGen](https://github.com/yonaskolb/XcodeGen)。

```bash
brew install xcodegen
xcodegen generate --spec project.yml
xcodebuild -project FCL.xcodeproj -scheme FCL \
  -configuration Debug -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO build
```

CI 在 `.github/workflows/build.yml`，跑在 `macos-15` 上（免费账号下唯一能分到 runner 的标签），每次 push 自动编译并上传未签名 `.app`。

## 目录

```
App/            Info.plist、Bridging-Header
Sources/App/    入口
Sources/Core/   状态与模型
Sources/UI/     首页、卡片、配色
.github/        CI
```

## 许可证

GPL-3.0。见 [LICENSE](LICENSE) 与 [NOTICE](NOTICE)。分发二进制时必须同时提供完整对应源码。
