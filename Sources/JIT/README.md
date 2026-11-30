# Sources/JIT — 参考资料与结论

> 本目录的 JIT 实现**全部重写**，不复制、不参考旧的 CraftLauncher 实现。
> 只依据下面两份上游资料 + 本机实测。

## 资料位置

| 资料 | 路径 | 用途 |
|---|---|---|
| StikDebug 源码 | `E:\deepseek\StikDebug-src`（2026-11-30 浅克隆） | 深链解析的真实参数名与行为 |
| StikJIT 官方集成指南 | `E:\deepseek\StikJIT_INTEGRATION.md`（22 KB） | 官方推荐的三种 JIT 方式与前置条件 |

## 从源码确认的事实

### 1. 深链协议（`StikDebug/Views/HomeView.swift` → `handleExternalURL`）

```
stikdebug://enable-jit?bundle-id=<bundle>&pid=<pid>[&script-name=universal.js]
```

- scheme：`stikdebug`（另有 `stikjit`）
- host 只认三个：`enable-jit` / `kill-process` / `launch-app`
- `enable-jit` 的参数（大小写都认）：
  - `pid`
  - `bundle-id` / `bundleID` / `bundle_id` / `bundleId`
  - `script-data` / `scriptData` / `script_data`（base64）
  - `script-name` / `scriptName` / `script_name`
- **没有回调参数**。打开 URL 只代表 iOS 接受了请求；成败必须自己回到前台重新探测。

### 2. 前置条件（官方 INTEGRATION.md）

- 目标进程必须带 `get-task-allow`，否则 attach 后也无法打开可执行页。
- `Info.plist` 必须声明 `LSApplicationQueriesSchemes = ["stikdebug"]`，否则 `canOpenURL` 恒为 false。
- TXM/SPTM 存在的机型（iOS 26 + 新硬件），仅 debugger attach 不够，还需要脚本按 breakpoint 协议准备每一段可执行内存；第一版可以只在「TXM 不存在」的机型上跑通。
- 三种方式互斥：Wait for Debugger / StikDebug URL / Built-in StikJIT。本分支只用第二种。

### 3. 我们自己的判定方式

- JIT 是否可用：`mmap(RW)` → `mprotect(RWX)`，连续 3 次成功才算 true。
- 是否带 `get-task-allow`：`SecTaskCopyValueForEntitlement` 读自身 entitlements。
- TXM/SPTM：版本判断，26+ 记为 unknown（按 present 处理，发送脚本参数）。

## 失败分类（UI 上要给用户看）

| 原因 | 判据 | 给用户的动作 |
|---|---|---|
| 未安装 StikDebug | `canOpenURL` false | 去装 StikDebug |
| 未连隧道 / 未挂 DDI | 深链返回后仍 probe 失败，且 StikDebug 已装 | 打开 StikDebug 连设备、挂载 DDI |
| 无 get-task-allow | `SecTaskCopyValueForEntitlement` false | 用 TrollStore / 带 get-task-allow 的签名重装 |
| 系统不支持 | 版本低于 17.4 | 说明需要 17.4+ |
| 超时 | 回前台 15 s 内 3 次探测均失败 | 手动再试一次 |
