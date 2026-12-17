# ClashBarX Windows 版迁移指南

> ⚠️ **本册已冻结保留（历史文档）**——WPF 保底轨于 2026-12-17 正式退役
> （BOSS 拍板，Gitee **IL3HVD**，见 `windows/FROZEN.md`）。本文是 **WPF 期**的开工规格，
> **不代表当前 Windows 形态**。现行形态为 Avalonia + NativeAOT，规格见
> `windows-avalonia/`、`AVALONIA_UI_DESIGN_SPEC.md`、`AVALONIA_FR_BASELINE.md`。
>
> **本册不删除的理由**：①§1/§8 的分层红线仍是 `windows/tests/ClashBarX.Core.Tests/LayeringGuardTests.cs:5`
> 的引用源头（**共享内核 Core 仍在，红线依然为真**）；②§9「已知接受项」是 BOSS 拍板的
> NU1701 知情裁定记录，继续有效。除这两处外，其余内容按历史文档看待。

> 定稿：2026-11-26。本文是 Windows 版（WPF 期）的唯一开工规格（BOSS 已拍板技术选型，
> 见仓库根 `PLATFORM-ROADMAP.md`）。执行人：小T（Windows 机）；
> 协调席：小M（Gitee ⇄ GitHub 双向同步、代码评审、CI、发版）。

## 0. 角色与环境

- **你（小T）**：Windows 10/11 机器，开发主属。仓库经 Gitee 镜像获取（GitHub 内网不可达）；
- 工具链：.NET 8 SDK + Visual Studio 2022（或 VS Code + C# Dev Kit）+ Git；
- **小M**：你推 Gitee 后经 BOSS 转达，小M 拉取、评审、同步 GitHub、跑 CI。

## 1. 技术选型（已定档，不再议）

- **C# / .NET 8 + WPF**（系统原生渲染、声明式 XAML、托盘/服务/注册表原生方案齐全）；
- 分层（严格遵守）：
  - `windows/src/ClashBarX.Core`：业务层——mihomo API 客户端、订阅、配置事务、代理守护。
    **纯 .NET，禁止 P/Invoke / Win32 / WPF 依赖**（为将来 Linux 版预留复用）；
  - `windows/src/ClashBarX.App`：WPF UI 层——托盘、面板、系统集成（注册表/服务/开机自启）全部隔离于此；
- monorepo：代码放 `windows/` 目录，macOS Swift 线（`Sources/`）不受任何影响。

## 2. 仓库与协作流

```sh
git clone https://gitee.com/folowind/clashbarx.git    # 或 git@gitee.com:folowind/clashbarx.git
cd clashbarx && git switch -c feature/win-m1 origin/integration
```

- 开发分支 `feature/win-*`，完成后推 Gitee 并请 BOSS 通知小M 评审合入 `integration`；
- Swift 源码是**行为规格参考**（只读，勿改）：协议、算法、超时、重连语义都以它为准；
- 验证纪律：`dotnet test` 全绿才提交；提交信息中文，格式 `<emoji> <type>: <摘要>`。

## 3. mihomo 协议层规格（HTTP）

基底 URL：`http://{controller}`（如 `127.0.0.1:9090`），认证头 `Authorization: Bearer {secret}`。
成功判定 2xx；GET 请求失败自动重试至多 3 次，其余方法不重试。
下表为全部 26 个端点（源：`Sources/ClashBar/Services/MihomoAPIService.swift`）：

| 端点 | Method | Path | Query | Body | 超时 |
|---|---|---|---|---|---|
| version | GET | `/version` | — | — | 2s |
| traffic | GET | `/traffic` | — | — | WS |
| memory | GET | `/memory` | — | — | WS |
| logs | GET | `/logs` | `level={info\|warning\|error}` | — | WS |
| getConfigs | GET | `/configs` | — | — | 5s |
| putConfigs | PUT | `/configs` | `force=true`（可选） | `{"path":...}` 或 `{"payload":...}` | 30s |
| patchConfigs | PATCH | `/configs` | — | `{任意配置字段}` | 5s |
| groupDelay | GET | `/group/{name}/delay` | `url`、`timeout`(ms) | — | `max(5, timeout/1000+2)s` |
| proxies | GET | `/proxies` | — | — | 5s |
| proxyDelay | GET | `/proxies/{name}/delay` | `url`、`timeout`(ms) | — | 同上 |
| switchProxy | PUT | `/proxies/{name}` | — | `{"name": target}` | **10s**（死节点会被内核同步复测至多 5s 才应答） |
| proxyProviders | GET | `/providers/proxies` | — | — | 5s |
| proxyProvider | GET | `/providers/proxies/{name}` | — | — | 5s |
| updateProxyProvider | PUT | `/providers/proxies/{name}` | — | — | 30s |
| proxyProviderHealthcheck | GET | `/providers/proxies/{name}/healthcheck` | `url`、`timeout` | — | **180s** |
| proxyProviderProxyHealthcheck | GET | `/providers/proxies/{provider}/{proxy}/healthcheck` | 同上 | — | 同上 |
| rules | GET | `/rules` | — | — | 5s |
| ruleProviders | GET | `/providers/rules` | — | — | 5s |
| updateRuleProvider | PUT | `/providers/rules/{name}` | — | — | 30s |
| connections | GET | `/connections` | `interval={毫秒}` | — | WS |
| closeAllConnections | DELETE | `/connections` | — | — | 2s |
| closeConnection | DELETE | `/connections/{id}` | — | — | 2s |
| flushFakeIPCache | POST | `/cache/fakeip/flush` | — | — | 2s |
| flushDNSCache | POST | `/cache/dns/flush` | — | — | 2s |
| upgradeCore | POST | `/upgrade` | — | 同上 | 60s |
| upgradeGeo | POST | `/upgrade/geo` | — | 同上 | 60s |

路径参数需 URL 转义。模型字段命名遵循 mihomo 原始 JSON（camelCase），
参考 Swift 模型 `Sources/ClashBar/Models/Runtime.swift` / `Connection.swift`。

## 4. WebSocket 流规格

四条流（traffic / memory / connections / logs）共用基底 URL，ws 或 http 均可（升级握手）。
**单条消息上限 4 MB**。重连去抖算法（源：`StreamCoordinator.swift`）：

```
延迟 = min(2^min(attempt, 3), 8) 秒 × random(0.85, 1.15)
attempt 收到有效 payload 时重置为 0；连续失败计数封顶 8
payload 为空串 / "null" / "{}" 时视为噪声丢弃（不重置计数、不广播）
```

各流 payload：
- `/traffic`：`{"up":int,"down":int}`（字节/秒），约每秒一条；
- `/memory`：`{"inuse":int}`；
- `/connections`：`{"downloadTotal":int,"uploadTotal":int,"connections":[…],"memory":int}`，按 `interval`（毫秒，Swift 实证传 1000）轮询；
- `/logs`：`{"type":"info|warning|error","payload":"…"}`。

## 5. 系统集成对照（macOS → Windows）

| 功能 | macOS 实现 | Windows 实现 |
|---|---|---|
| 系统代理 | networksetup + PrivilegedHelper + XPC 特权链 | **注册表** `HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings`：`ProxyEnable=1`、`ProxyServer=127.0.0.1:{mixedPort}`、`ProxyOverride=<绕过列表>`；改后调 `InternetSetOption(INTERNET_OPTION_SETTINGS_CHANGED)` 广播。**用户级，无需管理员** |
| 代理守护（防篡改） | SystemProxyMonitor | `RegistryWatcher` 监听上述键，被外部修改后按开关回写 |
| TUN | utun + Helper | wintun.dll + 系统服务模式（SCM，管理员安装一次；参考 Clash Verge Rev 的服务方案） |
| 开机自启 | SMAppService | `HKCU\…\Run` 键（或计划任务） |
| 内核进程管理 | Process + XPC | `System.Diagnostics.Process`；MVP 用户态启动即可，TUN 阶段再上服务 |
| 数据目录 | `~/.config/clashbar` | `%APPDATA%\ClashBarX`（配置/订阅/状态；内核与 Geo 资源放其 `core/` 子目录） |
| mihomo 内核 | 官方 darwin 产物 | **官方 Windows 产物**（releases `mihomo-windows-amd64-vX.Y.Z.zip`），no-core 策略：首启引导用户放置内核 |

## 6. MVP 里程碑（4-6 周）

| 里程碑 | 内容 | 验收 |
|---|---|---|
| **M1 骨架** | 解决方案 + Core/App 分层 + 托盘常驻 + 内核 sidecar 启停 + §3 全部端点客户端 + WS 四流 | Core 层单测（mock HttpClient）覆盖 26 端点与重连算法 |
| **M2 代理可用** | 系统代理开关 + 订阅导入/管理 + 代理组/节点列表 + 节点切换 + 延迟测速 | 真机：系统代理开关节点切流量走通 |
| **M3 守护闭环** | 连接页 + 日志页 + **自动代理守护**（算法见 `AppViewModel+ProxyGuard.swift`：HEAD 204 经混合端口探测 → 连续 3 次失败 → 组内测速切换 → 全挂则更新全部订阅自愈）+ CLI `--proxy-guard` 触发 | 断网模拟验证自愈 |
| **M4 收尾** | 规则页 + 覆写页 + 设置页（对应 v1.0.0 六 tab 结构）+ 安装器（MSIX/Inno）+ 发版流水线（小M 建 GitHub Actions windows job） | 端到端 + v1.1.0 双平台同 tag 发版 |

## 7. 行为规格参考文件（Swift，只读）

| 关注点 | 文件 |
|---|---|
| 协议层全规格 | `Sources/ClashBar/Services/MihomoAPIService.swift` |
| WS 重连去抖 | `Sources/ClashBar/Services/StreamCoordinator.swift` |
| 守护算法 | `Sources/ClashBar/ViewModels/AppViewModel+ProxyGuard.swift` |
| 数据模型 | `Sources/ClashBar/Models/Runtime.swift` 等 `Models/` 全目录 |
| 配置/订阅管理 | `Sources/ClashBar/Services/ConfigService.swift` |
| 系统代理链路 | `Sources/ClashBar/ViewModels/AppViewModel+SystemProxy.swift` |
| 面板信息架构（六 tab） | `Sources/ClashBar/Views/MenuBar/`（v1.0.0 已定型，照此组织） |

## 8. 纪律红线

1. Core 层零 Win32 依赖（CI 会跑 Linux 单测验证可移植性）；
2. `dotnet test` 全绿才可提交；合并前小M 评审；
3. GPL-3.0：参考 Clash Verge Rev（同为 GPL）的 wintun/服务方案合法，但**代码自写**；
4. 勿动 `Sources/`（Swift 线）、`Scripts/`、`.github/workflows/release-dmg*.yml`；
5. 版本号跟主仓库统一线（v1.1.0 起双平台同 tag）。

## 9. 已知接受项（知情裁定，不是压制）

本节记录**经勘察后明确接受、暂不修**的告警。每条都要有根因、代价对比、影响面与复核触发条件。
**禁止用 `NoWarn` / `.editorconfig` / ruleset / `SuppressMessage` / 丢弃式 `_=` 把这里的告警消掉**——
信号必须保持可见，本节是「知道并接受」，不是「让它闭嘴」。新增接受项须经 BOSS 拍板。

### 9.1 NU1701：`H.NotifyIcon.Wpf` 2.4.1 在 net8 上走 .NETFramework 兼容回退

- **议题**：Gitee `IL3HUY`（chore / v1.3.0）。**裁定**：BOSS 2026-12-17 拍板「接受并记录」（选项 B）。
- **现象**：`dotnet restore` 报 NU1701——包用 `.NETFramework,Version=v4.6.2` 资产还原到
  `net8.0-windows` 目标。是告警不是错误，restore / build / test 均正常通过。
- **根因**（NuGet flatcontainer 解包实证，2026-12-17）：`H.NotifyIcon.Wpf` 2.4.1 的 `lib/` 只有
  `net10.0-windows7.0` 与 `net462` 两个目标，**没有 net8 资产**；NuGet 取最近的兼容目标 `net462`
  回退，于是发出 NU1701。本仓 WPF 轨目标框架是 `net8.0-windows`。
- **三条修路的勘察代价**（都不划算，故接受）：

  | 路线 | 勘察结论 | 代价 |
  |---|---|---|
  | A1 升级包版本 | 2.4.1 **已是最新稳定版**（94 个稳定版，2025-12-01）；最新 prerelease `2.5.0-beta.3`（2026-09-12）`lib/` 同样只有 net10 + net462 | 升级不解决，无 net8 资产可选 |
  | A2 换 `Hardcodet.NotifyIcon.Wpf` 2.0.1 | 该包（2024-10-16）**有** `net8.0-windows7.0` 资产，但 XML 文档里**没有 `ForceCreate`**（H fork 专有 API，本仓 `Core/TrayIconService.cs:182` 在用，无窗应用注册托盘必需）；命名空间也不同（`Hardcodet.Wpf.TaskbarNotification` vs `H.NotifyIcon`）；上游两年未更新 | 要改托盘创建链并丢掉 `ForceCreate` 语义，风险大于收益 |
  | A3 WPF 轨升 `net10.0-windows` | 包原生资产直接命中，告警自然消失 | 全 sln 目标框架 + CI runner SDK + 安装器 + 与 Avalonia 轨对齐，面远超本件范围 |

- **影响面**：仅 **WPF 保底轨**。Avalonia 轨用自己的托盘实现，不引用该包，不受影响。
  net462 资产经兼容垫片在 net8 上运行，托盘功能已随 v1.3.0 真机验证正常。
- **仓内触点**（将来换包/升级的改动面）：`windows/src/ClashBarX.App/Core/TrayIconService.cs`
  共 9 处（`:29` 字段、`:171` 构造、`:176` `TrayLeftMouseUp`、`:177`/`:236` `Icon`、
  `:182` `ForceCreate`、`:198` `ToolTipText`、`:358`/`:359` `Dispose`）；`App.xaml.cs` 仅注释提及。
  **零 XAML 引用**，故换包不涉及视图层。
- **复核触发条件**（任一成立即重开评估，勿让本记录变成永久豁免）：
  1. WPF 轨目标框架升到 `net10.0-windows`（A3 落地，告警应随之消失，届时删掉本节）；
  2. `H.NotifyIcon.Wpf` 发布了含 net8/net9 资产的版本（稳定或 prerelease 都算）；
  3. 托盘出现疑似兼容垫片引起的运行时故障——**先怀疑本项**再排查其它；
  4. 决定弃用 `ForceCreate` 语义或整体更换托盘方案（A2 的前提变化）。

> **退役补注（2026-12-17，IL3HVD）**：WPF 保底轨已正式退役冻结（见 `windows/FROZEN.md`），
> 本记录**留档不删**（与冻结共存亡）。冻结期内：
> - **复核触发条件 1（WPF 升 net10）失效**——冻结代码不再演进，不会升目标框架；
> - 条件 2/3/4 **仅在解冻后才可能触发**；
> - 阶段 1 过渡期内 App.Tests 仍会构建 WPF App，故 NU1701 在 CI 仍可见，
>   按 IL3HVD **豁免口径**不进零遗留清债（**豁免≠压制**：信号保留、不 NoWarn、有期限至阶段 2）；
> - 阶段 2 摘掉 App.Tests 步后，NU1701 从 CI 面消失（本地 restore WPF 工程仍可见）。
