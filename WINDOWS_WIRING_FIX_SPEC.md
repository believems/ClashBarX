# Windows 发货轨漏接线同族修复 实施方案（设计稿 r6・**全部完成：代码与验证双闭环，待 v1.3.1 发版令**）

> 状态：**设计三轮评审闭环 → 批 A~G 施工全合入（`45c67cf`＋`7a77df6`）→ 小Y 三项验证全过（回归抽验／
> V4⑥／S5 L2L3，#53018673/#53018675/#53018676）→ 协调席终核收口（三件环境偏差裁定全接受）——本件
> 全部完成，v1.3.1 发版闸门就绪待 BOSS 发版令**。闭环链见 §11～§14。
> **r4 修订（2026-12-18，施工呈报处置）**：①§2.3 补「通知缺口」修法（SyncLogLevel 只发 LogLevel 通知、
> 但 UI 绑 `SelectedLogLevelOption`，须补发该通知）；②§2.4 **纠正「正常退出路径是好的」错误定性**——
> Avalonia `Shutdown()`（force）不触发 `ShutdownRequested`，`Dispose` 从不执行 → **托盘退出同样泄漏系统代理**
> （v1.3.0 起既有缺陷，非本批引入），补 `TryShutdown()` 修法；③§6.9 iss「UTF-8 带 BOM」措辞纠正（实测无 BOM）。
> **r5 修订（2026-12-18，批 F 验收＋S5 处置）**：①批 F（S1/S2 补修 `2972cc8`＋`c55dfcb`）协调席抽验**全过**
> （修法逐条对稿／边界 5 文件／反转探针／真机 V3-L3・V4②⑦／零压制／用例增量一致）→ 批 A~F `--no-ff`
> 合入 integration＝**merge `45c67cf`**（GitHub CI 按 BOSS 口令不追，V7 终核＝施工席本机双套件实跑记档）；
> ②**S5 新发现**（#53011333）：代理页空态卡「启动内核」按钮无形态门控——核实**成立**（v1.3.0 起既有、
> 非本批引入、WPF 参考轨纯文本无按钮属实），修法裁定入 **§2.7**，派小T 补修（批 G）＋小Y 验证；
> ③**验证席换手**（BOSS 口令 #53011575）：后续验证（V4⑥／S5／合入后回归）一律小Y，小T 仅施工。
> **r6 修订（2026-12-18，终核收口）**：批 G（S5 门控）合入 `7a77df6`＋CHANGELOG 补条目 `2bbbe41`；
> 小Y 三项验证全过（#53018673/#53018675/#53018676）——三件环境偏差裁定**全接受**（源码构建替
> wiringtest 包／框架依赖 Release 替 AOT／自研 UIA 工装替脚本，见 §14 终核收口记档）；
> **本件全部完成，v1.3.1 发版闸门就绪待发版令**（里程碑届时再建、due_on 归 BOSS）。
> 立项：Gitee **IL3QGX**（主件，同族结果 #52993551、任务书初版 #52993700）／**IL3QKV**／**IL3QKX**／**IL3QKY**／**IL3QH3**
> 裁定链：BOSS 2026-12-17「缺陷当批修＋功能进 backlog」→ 同族勘察挖出漏接线全族 5 条 →
> BOSS 同日拍「**批4 两件都提前进 v1.3.1**」（推翻协调席「IL3QKY 维持批4」建议）→ **当批缺陷全族＝5 件**
> 里程碑：BOSS 拍「**发版令时再建**」——v1.3.1 里程碑暂不建，`due_on` 属发版目标日归 BOSS，协调席不自填
> 来源：第七轮上游巡检（五家零新增）→ 九项存量候选重核 → IL3QGX 触发「WPF→Avalonia 产品接线面全量对照」
> 协调席：小M　勘察：explore-worker 两路　评审：review-worker 第 1 轮（**抽验 12 处全真**）
> 纪律：零遗留、治本不治标＋同族全量查全量修、禁压制、用例数与断言强度不得下降
> 关联：`WPF_RETIREMENT_SPEC.md`（退役两阶段已完成，WPF 冻结只读）、`AVALONIA_TEST_TRANSLATION_SPEC.md`（247 平移已合入）
> **r2 修订摘要**：C1 Core API 已就位无需改／C2＋I3 两处不可执行验收口径改为可执行三层／I1 卸载残留由「记档」升级为**匹配清理治本**／
> I2 回环前置在方案阶段闭合不再下放／I4 新增 WPF 编译验收并**纠正评审「Core 无需改」推论**（WPF 确实调 `TestNodeAsync`）／4 Minor 全采纳。详见 §11。
> **r3 修订摘要（第 2 轮复核处置）**：**N1 `--cleanup-proxy` 匹配判据钉死**——改用**持久化「我最后写入的代理值」**做精确匹配
> （替代复核建议的「解析配置猜端口」：全仓无 YAML 解析器且禁第三方依赖、候选配置文件多个、强杀后 API 不可达），
> **远程目标裁定不清**（原口径只比端口会掐掉用户仍在用的远程代理＝自伤）＋fail-safe 写死；
> **N2 V11 判据改对**——`windows/ClashBarX.sln` 经退役阶段 1 已改造成 Core 专用、**不含 WPF App**，原判据是假闸，
> 改为直接 build `ClashBarX.App.csproj`；N3 补匹配逻辑表驱动单测闸；N4 点名 Inno 无超时旗标须用 PowerShell `Wait-Process -Timeout`。
> 另采纳复核两处建议（§5.0 补 L1 可行性实证、§8 点名抽验读码项）。详见 §12。

## 0. 背景与病根

**病根＝WPF→Avalonia 重写时「机制搬过来了、装配线没接」**。Avalonia 是独立重写不是逐行平移，
Core 服务与 VM 方法大多就位，但**产品装配根（`AppHost`）漏了若干订阅/流启动/CLI 通道**，
于是「代码在、测试绿、功能不通」。已随 v1.3.0 发货。

**同族勘察覆盖规模**（协调席抽验＋评审员独立抽验 12 处全真）：

| 面 | 覆盖 | 真漏接 |
|---|---|---|
| 流/端点 | 26 个 `MihomoEndpoint` 工厂逐个核消费点；WPF 4 条流 vs Avalonia 3 条 | 1（memory） |
| 零调用方法 | Avalonia 59 个 `.cs`、249 个 public/internal 方法全扫＋`.axaml` Command/Binding 复核 | 1（UpdateMemory，同 memory） |
| 定时器 | WPF 10 处 vs Avalonia 10 处，周期参数逐个对读 | **0（全量对齐）** |
| 事件订阅 | WPF `App.xaml.cs` 70+ 处 `+=` 全集逐条对齐 | 3（OnLog／LogLevelChanged／CLI 通道） |
| Core 服务消费 | 25 个 Core 服务类双轨消费计数 | **0** |

**⚠️ 本族最重要的验收教训：测试绿 ≠ 装配接线通。**
`MihomoProcessManager.OnLog` 在**测试侧有 4 处订阅**（`MihomoProcessManagerTests.cs:73/121/149/193`）
＋专门用例「子进程标准输出经OnLog转发」(:142) **且绿**，但**产品侧 `AppHost` 零订阅**。
与 IL3K8F 首修 Critical（单测直调 VM ≠ 真实 UI 点击路径）同族。

**但「必须走真实装配路径」不等于「必须构造 AppHost」**（r2 按 C2/I3 修正）：
现有基建**不支持**构造 `AppHost`（见 §5.0 基建事实），故本稿采用**三层可执行口径**：
①**装配逻辑提取为 internal 可测方法**，单测直接驱动它（测的就是接线本身）；
②**VM 级断言**消费端正确；③**真机验证**产品装配根真的调了它。
三层合起来覆盖病根，且每层都可执行——**不得写「走 AppHost 真实启动路径」这类无基建支撑的空口要求**。

## 1. 目标与非目标

**目标**：把 5 条漏接线在**Windows 发货轨**接通，行为对齐 WPF 参考源（语义等价，不要求代码同形），
并补齐**装配层**测试覆盖，使同类断链今后能被测试抓住。

**非目标**：
- **不改 macOS 侧任何文件**（`Sources/`、`Tests/`、`Scripts/` 零触碰）；
- **不改已冻结的 WPF 轨**（`windows/src/ClashBarX.App/**`、`windows/installer/**`、`windows/prototypes/**`、
  `windows/scripts/**`、`windows/tests/ClashBarX.App.Tests/**`）——只读作参考源，碰则触发 frozen-guard；
- 不新增用户可见功能、不做视觉改动（视觉轨 TL-01~112 已验收定稿）；
- 不引入第三方依赖（**含 Avalonia.Headless——BOSS 在 IL3HVE C1 已拍不引**）；
- **backlog 5 件不在本稿范围**（IL3QH9／IL3QHB／IL3QHH／IL3QHI／IL3QHM）——BOSS 拍进 backlog 待排期，勿顺手做。

## 2. 逐件现状实证与修法

> 全部行号对应 integration @ `cb4d897`（协调席亲核，评审员独立抽验 12 处全真）。
> **施工前须按「文件＋符号名」复核锚点，勿盲信行号**（行号会漂）。

### 2.1 IL3QGX：memory WS 流未启动 ＋ `UpdateMemory` 零调用方

**现状**：
- Avalonia `ViewModels/ProxyPageViewModel.cs:634` `public void UpdateMemory(long inuseBytes)` **产品侧零调用方**；
  唯一调用点在**退役轨** `windows/src/ClashBarX.App/App.xaml.cs:2269`。
- `AppHost.cs` 只启动三条流：`StartTrafficStream`(:1148/1150)、`StartConnectionsStream`(:3873/3876)、
  `StartLogsStream`(:4024/4046)；**无 memory 流**。WPF 四条（`App.xaml.cs:1132-1135`、`StartMemoryStream:2254-2269`）。
- Core `Mihomo/MihomoEndpoint.cs:100` `Memory()` 就绪但零消费。
- 消费端：`ProxyPageViewModel.cs:505` 与 `:653` 两处 `if (_memoryInuse is { } memory)` → 拼进
  `TrafficSummary`（键 `proxy.traffic.memory`）；`_memoryInuse` 只在 :614 声明、:636 赋值（赋值方即死回调）→ 永远 null。

**修法**：
1. `AppHost` 增 `StartMemoryStream()`，**与既有三条流同族**：走 `_streams!.Start(...)`（`StreamCoordinator`
   管重连去抖，**禁在 View/VM 层自建任务**），端点 `MihomoEndpoint.Memory()`；
2. **复用 Core 已有 `MemorySnapshot`**（r2 按 M2 闭合：`windows/src/ClashBarX.Core/Models/MemorySnapshot.cs:9`
   `record MemorySnapshot(long Inuse)`，且 `ClashBarJsonContext.cs:34` 已 `[JsonSerializable]` 登记——
   **评审员实证存在，施工方无需再查、不得另造类型、不得在 AppHost 内联手写 JSON 解析**）；
3. 回调 → `Dispatcher.UIThread.Post` → `_proxyPage?.UpdateMemory(snapshot.Inuse)`（对齐既有三条流投递口径）；
4. **启停生命周期**：与 traffic 流同生命周期（内核运行期常开、停核即停、切远程目标随既有流口径）。
   **不得照搬 Mac 的「仅面板打开且代理 tab 才启用」**——`TrafficSummary` 是状态栏/页脚汇总，
   面板关闭时也要有值。（评审员独立判断：**此论证充分**，memory WS 是极轻量整数推送、与 traffic 同形态，
   平台 UI 范式差异不构成矛盾，**保留不改**。）
5. **可测性（r2 按 I3 新增）**：把「memory payload → `UpdateMemory`」的转发接线提取为
   **internal 可测方法**（如 `AppHost` 内 `internal static void WireMemoryPayload(...)` 或独立
   `Services/MemoryStreamWire.cs`），使单测能直接驱动该接线而**无需构造 `AppHost`／无需替换 sealed 的 `StreamCoordinator`**。
   提取属**最小可测性改造**，不改行为；`AppHost.StartMemoryStream` 必须真的调它（由 V1③ 真机覆盖）。

**验收**：见 §5 V1。

### 2.2 IL3QKV-1：`MihomoProcessManager.OnLog` 产品侧未订阅

**现状**（**路径纠正**：该类**不在共享 Core**，两轨各一份）：
- 发货轨 `windows-avalonia/src/ClashBarX.Avalonia/Services/MihomoProcessManager.cs`：
  :48 声明 `public Action<string>? OnLog { get; set; }`；产出端 :185/:235（启动失败）、:222（job 兜底失败）、
  :246（started pid）、:279（stop）、:342/:346（exit code）、:400（stdout/stderr 逐行，**已过防洪门**见 :393 注释）；
  :386 自认注释「不得依赖『当前 OnLog 生产无订阅者』」。
- `AppHost.cs` 只有 `_processManager.OnTermination +=`(:160)，**无 OnLog 订阅**。
- WPF 参考：`App.xaml.cs:193-194` `_processManager.OnLog += line => PostUi(() => _logsPage?.QueueMihomoLog(MihomoLogDecoder.NormalizeLevel(line), line))`。

**修法**：
1. **把订阅接线提取为 internal 可测方法**（r2 按 C2 新增，如
   `internal static void WireProcessLogForwarding(MihomoProcessManager manager, LogsPageViewModel? logsPage, Action<Action> post)`
   或独立 `Services/ProcessLogWire.cs`），内部即
   `manager.OnLog += line => post(() => logsPage?.QueueMihomoLog(MihomoLogDecoder.NormalizeLevel(line), line));`
2. `AppHost.Initialize()`（:160 `OnTermination` 订阅附近）**调用该方法**，`post` 传 `Dispatcher.UIThread.Post`；
3. `MihomoLogDecoder.NormalizeLevel` 在共享 Core `Logging/MihomoLogDecoder.cs:99`（协调席＋评审员均已核存在）；
4. **与 WS 流口径区分**：WS 流走 `TryDecode`(:23)（`AppHost.cs:4057/4061`），进程日志走 `NormalizeLevel`——
   两条来源不同、API 不同，**勿混用**；
5. **产出端已过 `LogFloodGate`**（:393 注释），消费端**不得再套一层防洪门**（重复闸会误杀）；
6. 订阅须**先于内核启动**装好（否则启动失败那几行仍丢）——落点必须在 `Initialize()` 内、`StartAsync` 之前。

**用户影响（修复前）**：内核启动失败/秒退/意外退出时 mihomo 自身 stderr 完全不进日志页，
此时 API logs WS 流也无产出（内核没起来）→ **最该看日志时日志页空白**。

**验收**：见 §5 V2。

### 2.3 IL3QKV-2：日志级别**设置页→日志页**单向未接

**现状**（**定性精确化：单向断链，非双向全缺**）：

| 方向 | WPF | Avalonia |
|---|---|---|
| 日志页→设置页 | `App.xaml.cs:2360` | **已接** `AppHost.cs:3951` `_logsPage.LogLevelChanged += …` → :3953 `_settingsPage?.CoreSettings.SyncLogLevel(level)` |
| **设置页→日志页** | `App.xaml.cs:352` `_settingsPage.CoreSettings.LogLevelChanged += level => _logsPage?.SyncLogLevel(level)` | **缺**——`CoreSettingsViewModel.cs:92` 声明、:103 触发，**全仓无订阅者** |
| 启动 snapshot→日志页 | `App.xaml.cs:504` `_logsPage?.SyncLogLevel(snapshot.LogLevel ?? "info")` | **缺**（:1063 snapshot 段无此调用） |

**同名不同类陷阱**（勘察指出、协调席与评审员均复核成立）：`LogsPageViewModel.SyncLogLevel`(:198) **零调用方**；
`AppHost.cs:3953` 调的是 `CoreSettingsViewModel.SyncLogLevel`(:130)。**grep 同名方法易误判已接。**

**防回环——r2 按 I2 在方案阶段闭合，不再下放施工方**：
协调席已逐行读实现（评审员独立实证同结论）：
- `LogsPageViewModel.SyncLogLevel`(:198-202)：设 `_logLevel` → 只发 `PropertyChanged(nameof(LogLevel))`；
- `CoreSettingsViewModel.SyncLogLevel`(:130-134)：设 `_logLevel` → 只发 `PropertyChanged(nameof(LogLevel))`＋`PropertyChanged(nameof(SelectedLogLevelLabel))`；
- `LogLevelChanged` **只在 `LogLevel` 属性 setter 内触发**（`CoreSettingsViewModel.cs:103`／`LogsPageViewModel.cs:170`），
  两个 `SyncLogLevel` **都不走 setter、都不发 `LogLevelChanged`**。
→ **经 AppHost 双向订阅不会回环，已确证。施工方无需额外验证，不得以此为由加多余守卫。**

**修法**：
1. 装配处（:3951 附近，与反向订阅成对）补 `_settingsPage.CoreSettings.LogLevelChanged += level => Dispatcher.UIThread.Post(() => _logsPage?.SyncLogLevel(level));`
2. :1063 ApplySnapshot 段补 `_logsPage?.SyncLogLevel(snapshot.LogLevel ?? "info")`（默认值对齐 WPF）；
3. **通知缺口（r4 补——施工呈报 #53005804 抓出，协调席源码级复核成立）**：
   `LogsPageViewModel.SyncLogLevel` 只发 `PropertyChanged(nameof(LogLevel))`，而日志页 ComboBox 绑的是
   **`SelectedLogLevelOption`**（计算属性，`MainWindow.axaml:1065`，getter 从 `_logLevel` 算）——
   绑定按属性名通知，`LogLevel` 通知**不触发**该绑定重读 → **UI 显示不跟随**（真机 L3 实证：log-level=warning
   时设置页显 warning、日志页仍显 info）。对照 `CoreSettingsViewModel.SyncLogLevel` 发
   `LogLevel`＋`SelectedLogLevelLabel` **双通知**——这正是设置页侧正常的原因。
   **修法**：`LogsPageViewModel.SyncLogLevel` 补发 `PropertyChanged(nameof(SelectedLogLevelOption))`
   （镜像 CoreSettings 双通知形态）；**不发 `LogLevelChanged`**（上条回环确证不受影响）。
   L2 补一条「SyncLogLevel 后 `SelectedLogLevelOption` 的 PropertyChanged 通知到达」断言。
   **教训记档**：r3 对 SyncLogLevel 的读码事实（只发 LogLevel 通知）本身无误，**误在推定该通知足以刷新
   选择器**——未 cross-check AXAML 绑定的属性名。**「改 VM 发通知」类修法必须核 UI 绑定属性名。**

**用户影响（修复前）**：设置页改级别后 PATCH 生效但日志页选择器显示旧值；启动时日志页不显示内核实际级别。**显示缺失（轻）**。

**验收**：见 §5 V3。

### 2.4 IL3QKX：`--exit` 未接 → 卸载强杀绕过 Dispose → 系统代理残留断网

**现状（静态链五环，协调席逐环验过，评审员抽验 7/8 项证实）**：
1. Avalonia **无 `--exit`**：`windows-avalonia/src` grep `--exit`／`ExitListener` 零命中；`Program.cs` 仅 `SingleInstanceGuard`(:18-22)；
2. 安装器强杀：`windows-avalonia/installer/clashbarx.iss` `[UninstallRun]` 注释**自认**「Avalonia 轨无 WPF 的 --exit 参数」，
   执行 `Get-Process ClashBarX.Avalonia … | Where-Object { $_.Path.StartsWith('{app}\', …) } | Stop-Process -Force`，**`Flags: runhidden`（静默，用户看不到任何输出）**；
3. 关代理只在 Dispose：`AppHost.cs:4097-4102`，注释原文「内核随退出终结，系统代理必须一并关闭——**否则注册表指向死端口、用户断网**」；
4. Dispose 唯一产品调用点 `App.axaml.cs:45` `_host?.Dispose()`，在 **`OnShutdownRequested`** 内 → **强杀不走托管 Shutdown**；
5. WPF 原有温和路径：`App.xaml.cs:166-171` 注释「卸载器温和关闭（源：UninstallRun 的 --exit）」→ `TryNotifyExitToRunningInstance()`；
   监听端 `StartExitListener`(:2504-2530)，通道名 `ExitEventName = "ClashBarX.Exit"`(:2427)。
   **WPF 安装器 `windows/installer/*.iss:64` 只有 `--exit` 一步，无强杀兜底、无固定等待时长**（协调席已核，见 D2 超时值说明）。

**关键事实（r2 新增，协调席亲核，比评审建议更精确）**：
`Services/WindowsSystemProxyController.Disable()` **只翻 `ProxyEnable = 0`，保留 `ProxyServer`/`ProxyOverride`**
（注释原文「仅翻开关，保留 Server/Override 便于再次启用」）＋ `BroadcastChange()`（`InternetSetOption` 两次）。
→ **断网的直接原因是 `ProxyEnable` 仍为 1**，不是 `ProxyServer` 有值。
→ **治本动作只需把 `ProxyEnable` 翻 0（并广播），无需删改 `ProxyServer`**——这比评审建议的「清理代理键」范围更小、误伤风险更低，且与正常退出语义完全一致。

**缺陷边界（r4 推翻原定性，施工呈报 #53006693 抓出、协调席源码级复核成立）**：
~~原稿：「正常退出路径是好的——托盘/主窗 → RequestExit → OnShutdownRequested → Dispose → 关代理，只有卸载强杀绕过」。~~
**该定性运行时不成立**。真机实证（隔离安装版，断点留痕）＋Avalonia 11.3.23 源码实证：
- `MainWindow.RequestShutdown` 调 `desktop.Shutdown()`——**`Shutdown()` 传 `force=true`，跳过
  `ShutdownRequested` 事件**（源码 `ClassicDesktopStyleApplicationLifetime.cs`：`DoShutdown(e, true, true, exitCode)`，
  事件仅在 `if (!force)` 分支触发）；只有 `TryShutdown(exitCode)`（force=false）与**平台关闭请求**
  （OS 会话结束/macOS Quit 菜单）才触发；
- `App.axaml.cs` 把 `OnShutdownRequested`（**`Dispose` 唯一产品入口**）订在 `ShutdownRequested` 上
  → **托盘退出/主窗关闭/`--exit` 全部不触发事件 → `Dispose` 从不执行 → 系统代理从不关闭**；
- **定性修正：这是 Avalonia 壳自 v1.3.0 起的既有潜伏缺陷（非本批引入）——开着系统代理时任何一次主动退出
  都泄漏代理（比卸载强杀更高频）**；历轮未暴露因真机验证以 taskkill 清场、未走主动退出链；
  OS 关机/logout 是唯一能触发 Dispose 的既有路径（平台事件 force=false）。
**修法（并入本件，最小改动）**：`MainWindow.RequestShutdown` 改调 `desktop.TryShutdown()`——
`TryShutdown(int exitCode = 0)` 是 `IClassicDesktopStyleApplicationLifetime` 接口公开方法（源码实证），
force=false → 触发 `ShutdownRequested` → 既有 `OnShutdownRequested` → `Dispose` → 关代理。
**不新造第二条退出路径**（本稿 §2.4 约束不变）；`OnClosing` 的 `_allowExit` 放行语义不变；
事件处理器不设 `e.Cancel`（仅 Dispose），`TryShutdown` 返回 false 的取消分支不会出现。
**此修同时修复：托盘退出泄漏（V4⑥ 回归对象）＋`--exit` 温和关闭真正生效（V4②）**——
`--cleanup-proxy` 强杀兜底路径（V4③④⑤⑧）独立于此链，不受影响。

**修法**：
1. **实施 T19**：`--exit` 参数解析 ＋ 命名 `EventWaitHandle` 通知通道（对齐 WPF 语义）：
   - 带 `--exit` 的进程：通知运行实例后**自身立即退出**（不建窗/托盘/内核，避免抢 9090/7890）；
   - 运行实例：收到信号走**既有正常退出链**（`RequestExit` → `OnShutdownRequested` → Dispose），**不得新造第二条退出路径**；
2. **通道命名硬约束（协调席已核，防跨轨误触发）**：
   - WPF 用 `Global\ClashBarX.SingleInstance`、`ClashBarX.Exit`、`ClashBarX.ProxyGuard.Trigger`、`ClashBarX.ActivateInstance`（**无数据根后缀**）；
   - Avalonia `SingleInstanceGuard` 用 `Global\ClashBarX.Avalonia.Mutex` ＋ **`AppendDataRootSuffix`**（`Interop/SingleInstanceGuard.cs:15-20`）；
   - **新通道必须 `ClashBarX.Avalonia.*` 前缀＋沿用 `AppendDataRootSuffix` 同形态**——
     否则 ①与 WPF 实例互相误触发 ②绿色版/另安装（不同数据根）互相误杀。**须复用/提取 SingleInstanceGuard 的后缀函数，勿另写一套**；
   - 三个 CLI 动作（`--exit`／`--proxy-guard`／`--cleanup-proxy`）**都必须在单实例守卫之前处理**（否则短命 CLI 进程会被守卫挡掉）；
3. **安装器改温和关闭（r3 按 N4 点名实现形态）**：
   - **Inno `[UninstallRun]` 没有「等待上限」旗标**——`waituntilterminated` 是**无上限等待**，直接用会让卸载器挂死。
     故超时逻辑**必须在 PowerShell 段内实现**（协调席裁定：并入既有那段 PowerShell，不另开 `[Code]` 段）：
     `Start-Process {app}\{#ExeName} --exit -PassThru` → `Wait-Process -Timeout 10`（超时值见 D2）→
     **仍存活才**执行既有路径过滤强杀 → **强杀后**调 `{app}\{#ExeName} --cleanup-proxy`；
   - 保留既有注释里的全部坑位知识：`StartsWith` 字面前缀（`-like` 会把路径中 `[ ]` 当字符类）、
     `OrdinalIgnoreCase`、Inno 花括号转义（`{{ … }` 非对称形态）——**改脚本时不得破坏这些**。
     （**r4 措辞纠正，施工呈报核**：原列「UTF-8 带 BOM」系误入——BOM 坑位属 WPF 轨 `.ps1` 历史
     （PowerShell 5.1 无 BOM 按 ANSI 解码），**本 iss 实测（基线 blob 头 16 字节）无 BOM（UTF-8 无 BOM＋CRLF）**，
     施工口径＝**保持文件现状编码**：不新增也不删除 BOM；）
   - `Flags: runhidden` 保留（卸载静默是既有形态）；**正因静默，残留不能靠「输出提示」兜底**（I1 定性）。
4. **强杀兜底后的匹配清理（r2 按 I1 新增治本方向；r3 按 N1 把判据钉死）**：

   **新增第三个 CLI 动作 `--cleanup-proxy`**：短命进程、不依赖原实例响应、在单实例守卫之前处理，做完即退。

   **判据来源裁定（r3 关键改进，替代复核建议的「解析配置猜端口」）——持久化「我最后写入的代理值」**：
   - **为什么不用「读配置取端口」**（协调席实证三条硬障碍）：
     ①`AppSettings`（`Persistence/AppSettingsStore.cs:19-41`）**没有任何内核端口字段**（`CorpProxyPort` 是企业代理，不是内核 mixed-port）；
     ②运行期端口来自 **API** `ConfigSnapshot.MixedPort`（`AppHost.cs:1579-1592`），**强杀后内核已死、API 不可达**；
     ③本地候选配置文件多个（根 `config.yaml`／选中订阅配置／`state/merged`／`state/runtime`），**且全仓无 YAML 解析器**
     （运行期只读 API JSON），§6.8 禁第三方依赖 → 要手写 YAML 提取，脆且贵。
   - **改用**：`AppSettings` **新增一个字段 `SystemProxyLastServer`（string，默认 `""`）**，
     在**两个 Enable 调用点之后**写入 `target.ServerDisplay`：
     `AppHost.cs:1532`（退出状态恢复链）与 `:1592`（从内核配置启用）。
     - `ServerDisplay` 定义＝`Port > 0 ? $"{Host}:{Port}" : Host`（Core `SystemProxy/SystemProxyModels.cs:6`），
       **这就是写进注册表 `ProxyServer` 的原值**（`WindowsSystemProxyController.Enable` 直写 `target.ServerDisplay`）→ 可逐字比对；
     - **守护自愈无需额外记录**：`SystemProxyService.cs:108` 回写用的是 `_expected`（与最后一次 Enable 同值），值不变；
     - **`Disable` 清 `_expected` 但不清 `SystemProxyLastServer`（有意保留）**：匹配判据含 `ProxyEnable==1`，
       关代理后开关已 0 不会触发清理；留着反而能在「用户手动重开系统代理指向同一死端口」的极端场景下
       值相等＋开关 1＋host 本地 → 清＝恢复直连（该端口已死，指向它即断网，清是正确行为）；
     - `AppSettings` 是 **record 带默认值** → 新字段天然兼容旧 JSON；**旧版本升级用户该字段为空 → 不匹配 → 不动**（fail-safe）。
   - **匹配判据（六要素，施工不得自行发明）**：
     1. 读注册表 `ProxyServer` 现值（`Controller.Read()`，已有）；
     2. 读 `AppSettings.SystemProxyLastServer`；
     3. **两者逐字相等**（用户改过就不等 → 不动）；
     4. **且 host ∈ `{127.0.0.1, localhost}`**（大小写不敏感）——
        **远程目标裁定为「不匹配 → 不清」**：`AppHost.cs:1591` `proxyHost = _remoteStore?.ActiveMachine is { } machine ? machine.Host : "127.0.0.1"`，
        远程内核时 `ProxyServer` 指向**远程机 host**，而**远程内核很可能仍在跑**，翻开关等于掐掉用户仍在用的远程代理＝自伤。
        远程场景残留**记档为「用户侧处置」**（卸载本地应用不影响远程内核，用户可自行关代理），**不得静默清**；
     5. **且 `ProxyEnable == 1`**（已关则无需动）；
     6. **任一读取失败／字段缺失／文件不可读 → 一律不动**（显式 fail-safe，禁「读不到就当匹配」）。
   - **匹配成立才调既有 `Disable()`**（`Controller.Disable()`：只翻 `ProxyEnable=0`＋`BroadcastChange()`，
     复用已实现且已测逻辑——`tests/.../Core/WindowsSystemProxyControllerTests.cs` 已有 `Disable()` 用例），
     **零 PowerShell 重写注册表/广播逻辑**；
   - **为什么用 CLI 而不是 PowerShell 直改注册表**：后者要在 iss 里重写注册表读写＋`Add-Type` P/Invoke wininet 广播，
     复杂易错且撞 Inno 转义坑；前者复用应用内已测逻辑、**可单测**（`Controller` 构造支持注入 `registryPath`＋`broadcast`，
     `Services/WindowsSystemProxyController.cs:24-28`）、与 T18/T19 共用 CLI 解析基建；
   - **`ExpectedTarget` 不可用于此判断**（协调席已核：`SystemProxyService.cs:35` 是**内存态** `_expected`，不持久化，
     新进程读不到）——这正是要新增持久化字段的原因。

**验收**：见 §5 V4（**含真机卸载复现＋兜底路径复现，静态推断不算通过**）。

### 2.5 IL3QKY：`--proxy-guard` CLI 触发通道未接

**现状**：
- WPF：`App.xaml.cs:155-165` 解析 `ProxyGuardService.CliTriggerArgument`（Core `ProxyGuard/ProxyGuardService.cs:43` = `"--proxy-guard"`）；
  已有实例 → `TryTriggerRunningGuardInstance()` 通知后 `Shutdown()`；首实例 → 随启动触发（:2466 `Start(probeImmediately: _cliProxyGuardTrigger)`）；
  监听端 `StartGuardTriggerListener`(:2685-2729)，通道名 `ClashBarX.ProxyGuard.Trigger`(:2411)。
- Avalonia：grep `--proxy-guard`／`GuardTrigger` 零命中；`AppHost._proxyGuard.Start()` **无参**(:1896/1925)。

**修法（r2 按 C1 修正：Core API 已就位，无需改 Core）**：
1. 参数解析（**复用 Core 的 `CliTriggerArgument` 常量**，勿硬编码字面量）；
2. 已有实例 → 通知后自身退出（语义同 T19）；首实例 → 随启动触发；
3. **`ProxyGuardService.Start(bool probeImmediately = false)` 已存在**（Core `ProxyGuardService.cs:122`，
   含 XML 注释「为 CLI 触发的首启语义：先立即探一次再进入周期循环」——**评审员实证、协调席复核**）。
   → **Avalonia 侧只需 CLI 解析后传 `probeImmediately: true`，Core 零改动**。
   （r1 原写「Core 补可选参」是**事实错误**，已纠；照 r1 做会做无用功甚至引入冲突。）
4. 通道命名同 §2.4 第 2 条硬约束；与 T19 **共用同一套通道基建**（同批做——BOSS 拍两件都提前的理由）。

**用户影响（修复前）**：外部（计划任务等）无法即时唤起守护探测。**低频**——守护本身按周期正常运行。

**验收**：见 §5 V5。

### 2.6 IL3QH3：单节点测速失败显空白（与组测速语义不一致）

**现状（三态已查清，协调席亲核＋评审员抽验证实）**：

| 态 | 来源 | 显示 |
|---|---|---|
| **未测过** | `ProxyPageViewModel.cs:756` `FormatDelay(board.DelaySamples.GetValueOrDefault(nodeName))` → 无键得 null | **空串** |
| **测速失败** | Core `Proxies/ProxyBoardService.cs:229` 503/504 → `return null`（注释自称「记为超时」）→ `ApplyNodeTestResult`(:884-893) :890 `FormatDelay(null)` | **空串（撞车）** |
| 成功 | `measurement.Value` → `FormatDelay([v])` | `v>0` → `"{v} ms"`；`v==0` → `T("proxy.delay.timeout")` |
| **组测速失败** | 同 Core 文件 :196 全员失败记 **0** → :878 | **「超时」** |

**关键事实**：`TestNodeAsync` 的 `int?` 返回中，**null 只来自 503/504 失败**（group 不存在会 throw :215，
其他异常向上传播由 `TestNodeCoreAsync` catch 记日志）；`ApplyNodeTestResult` **唯一调用方**是 :951。
故 **null 不承载「未测过」语义**——「未测过」由 :756 的初值路径表达。**改 null→0 不会污染未测态。**
（同文件 :323 另一个 `return null` 属 `FindProviderContaining`，不同方法，不冲突——评审员已核。）

**修法（采 D1 裁定＝A 案）**：Core `TestNodeAsync` 失败分支 `return null` 改 **`return 0`**，
注释同步改为与实现一致（「失败记 0，与组测速同口径，显示为超时」）。
- **保留 `int?` 签名不变**（避免破坏调用方与既有测试）；
- `ApplyNodeTestResult` **不改**：`FormatDelay([0])` 自然得「超时」；
- **不写历史样本**：`ApplyNodeTestResult` 只改 `DelayText`/`SignalBars`，不动 `DelaySamples`（D6 边界）。

**⚠️ 连带影响（r2 按 I4 新增，评审员未查到此点）**：
**WPF 也调 `TestNodeAsync`**——`windows/src/ClashBarX.App/Core/ProxyPageViewModel.cs:738`，
形态与 Avalonia 完全一致（`int? delay = await _board.TestNodeAsync(...)` → `ApplyNodeTestResult`）。
故改 Core 会**同时改变 WPF 行为**（WPF 单节点失败也从空白变「超时」）。
- **签名不变 → 编译不破**；WPF 已退役不发货 → **无用户影响**；
- 但**必须验证编译不破**（WPF 已退出 CI，门禁拦文件改动不拦编译失败）→ 见 §5 **V11**；
- 须在施工回执与本稿记档此连带变化，**不得声称「Core 改动只影响 Avalonia」**。

**验收**：见 §5 V6 ＋ V11。

### 2.7 S5（r5 新增，#53011333 呈报核实）：代理页空态卡「启动内核」按钮无形态门控

**症状**：内核运行中＋配置无可显示分组（如直连无订阅）时，代理页空态卡显示「内核运行中，但当前配置
没有可显示的代理分组」文案，右侧**仍显示蓝色「启动内核」按钮**——运行中却引导启动，自相矛盾
（BOSS 真机截图抓出，隔离版 1.3.1-wiringtest 直连无分组配置暴露）。

**机制**（协调席源码级核实成立）：
- `MainWindow.axaml:607` 空态卡 `IsVisible="{Binding HasEmptyStateHint}"` **两形态共用**：内核未运行
  （`proxy.empty.core_not_running`）／运行中无分组（`proxy.empty.no_groups`）——`ProxyPageViewModel.EmptyStateHint`
  getter（:457-469）按 `!_coreRunning` 分形态；
- 卡内 `CoreGuideStartButton`（:616-622）**无任何 IsVisible 门控**——只要卡显示按钮就显示；
- **WPF 参考轨对照**（`windows/src/ClashBarX.App/MainWindow.xaml:632-640`）：空态为**纯 TextBlock 无按钮**；
  按钮系 Avalonia 平移 FR-P25 新增（blame：`f2aef619`/`6249d834`/`51e60d47`，三 commit 均 ∈ v1.3.0 tag），
  漏了「仅内核未运行形态显示」的状态门控；
- **定性**：v1.3.0 发货起既有，**非本批（A~F）引入**（批 A~F diff 未触碰 `MainWindow.axaml` 空态卡区块，
  实证＝全量 diff 该文件零命中）；触发条件＝内核运行中＋无可显示分组，有分组订阅的常规用户不触发。

**修法（最小）**：
- VM 补计算属性 `public bool ShowCoreGuideStart => !_coreRunning;`（语义＝仅「内核未运行」引导形态显示按钮）；
- `RaiseEmptyState()` 同发 `PropertyChanged(nameof(ShowCoreGuideStart))`——通知链既有（`ApplyCoreRunning`(:433)
  翻转 `_coreRunning` 与 Groups 变更点均走 `RaiseEmptyState()`，**无新增装配面**）；
- `MainWindow.axaml` `CoreGuideStartButton` 补 `IsVisible="{Binding ShowCoreGuideStart}"`，no_groups 形态只留文案；
- **不删按钮对齐 WPF**（按钮是 FR-P25 有意增强，删＝丢功能治标）；Avalonia `IsVisible=false` 不占布局，
  DockPanel 无残留占位坑。

**验收**：L2 两形态断言——`!_coreRunning` 形态 `ShowCoreGuideStart==true`、`_coreRunning`＋空分组形态
`ShowCoreGuideStart==false`，`ApplyCoreRunning` 翻转时通知到达；L3（小Y）真机两形态目检
（停核→按钮显示；开核直连无分组→按钮隐藏）。

## 3. 决策点与裁定状态

| # | 决策点 | 状态 | 理由 |
|---|---|---|---|
| D1 | IL3QH3 修法 A（Core 失败返 0）vs B（Avalonia 映射 null→超时） | **协调席裁：A**（评审员独立判断**正确**） | 治本在 Core、与同文件组测速同口径、注释与实现一致；已查清 null 不承载「未测过」故安全。B 只在消费端打补丁，Core 注释仍与实现不符。**连带 WPF 行为变化见 §2.6，须 V11 验编译** |
| D2 | 卸载温和关闭超时后的兜底强度 | **r2 改裁（原裁定被评审 I1 判为治标，采纳）：温和关闭等待上限 10s → 仍未退才路径过滤强杀 → 强杀后调 `--cleanup-proxy` 做「匹配才翻 `ProxyEnable=0`」清理** | 原裁定「不代清＋卸载器输出提示」**是治标**：iss `Flags: runhidden` 静默，用户看不到提示＝静默残留断网，违反零遗留。改为匹配清理治本；**只翻开关不动 `ProxyServer`**（与 `Disable()` 同语义，误伤风险最小）；不匹配一律不动。**10s 是协调席自定经验值，无 WPF 对照**（WPF iss 只 `--exit` 一步、无强杀无固定等待，Inno 默认等进程结束）——施工须实测 Dispose 收尾耗时，若 10s 不足则回报调整，**不得静默改数** |
| D3 | memory 流启用条件 | **协调席裁：内核运行期常开，与 traffic 流同生命周期**（评审员判**论证充分，保留**） | `TrafficSummary` 是状态栏/页脚汇总，面板关闭也要有值；memory WS 极轻量整数推送、与 traffic 同形态；**不照搬 Mac「仅代理 tab」**（平台 UI 范式差异） |
| D4 | OnLog 消费端是否再套防洪门 | **协调席裁：不套** | 产出端 :393 已过 `LogFloodGate`，重复闸会误杀 |
| D5 | 新 CLI 通道命名 | **协调席裁：`ClashBarX.Avalonia.*` 前缀＋复用 `AppendDataRootSuffix`**（评审员抽验证实两轨命名形态差异） | 防与 WPF 跨轨误触发、防不同数据根实例互相误杀 |
| D6 | 是否顺带对齐 Mac 的「测速失败记 0 入历史样本」 | **协调席裁：不做** | 超出本件范围（改历史样本语义会影响趋势显示），须另立件评估 |
| D7 | 施工顺序与批次划分 | **协调席裁（§4），呈 BOSS 知会**（评审员判**批 A 先行成立且最优**） | 工程执行细节不抛回 BOSS（先例 D7）；OnLog 是后续调试的诊断前提 |
| D8 | 本批是否含 backlog 5 件 | **不含**（BOSS 已拍进 backlog 待排期） | 塞功能会推后发版 |
| D9 | 装配层可测性改造范围（r2 新增，C2/I3 采纳） | **协调席裁：提取两处接线为 internal 可测方法（memory 转发、进程日志转发），不引 headless、不改 `StreamCoordinator`（sealed）** | 现有基建不支持构造 `AppHost`（§5.0）；提取是最小改造且测的就是病根（接线本身）；BOSS 在 IL3HVE C1 已拍不引 headless |
| D10 | 是否为卸载清理新增第三个 CLI 动作（r2 新增，I1 采纳） | **协调席裁：新增 `--cleanup-proxy`，属 IL3QKX 治本修法的一部分，不算新件**（第 2 轮复核独立判定**不超 BOSS 拍的范围**） | 复用应用内已测的 `Disable()`（含广播），避免在 iss 里重写注册表＋P/Invoke；与 T18/T19 共用 CLI 解析基建，边际成本低；是缺陷治本机制件而非新用户可见功能 |
| D11 | 匹配判据的端口/值来源（r3 新增，N1 采纳并改进修法） | **协调席裁：新增 `AppSettings.SystemProxyLastServer` 持久化「我最后写入的 `ServerDisplay`」，逐字比对＋host 白名单＋fail-safe**（**不采复核建议的「读配置取端口」**） | 复核指出判据欠钉成立，但其建议的读配置路径有三条硬障碍（settings 无端口字段／强杀后 API 不可达／多候选文件且全仓无 YAML 解析器＋禁依赖）；持久化自己写过的值是**更精确且零解析**的来源，用户改过即不匹配→零误伤，旧版本字段空→不动 |
| D12 | 远程内核目标场景的卸载残留（r3 新增，N1） | **协调席裁：host 非本地一律不清，残留记档为「用户侧处置」** | 远程内核在另一台机器上很可能仍在跑，翻本地 `ProxyEnable=0` 会掐掉用户仍在用的远程代理＝违反「自清不自伤」；卸载本地应用不影响远程内核，用户可自行关代理。**此为明示接受的边界，不是遗漏** |

## 4. 施工批次与顺序

| 批 | 内容 | 依赖 | 理由 |
|---|---|---|---|
| **批 A** | IL3QKV-1 OnLog 接线提取＋订阅 | 无 | **最先做**：后续批次的内核启动失败取证都依赖日志可见，否则调试盲区（评审员判最优） |
| **批 B** | IL3QGX memory 流＋接线提取＋接线 | 批 A | 独立面，先接通便于后续真机核验时看到完整状态栏 |
| **批 C** | IL3QKV-2 日志级别双向同步 | 批 A | 同日志面，紧随批 A |
| **批 D** | IL3QKX T19 `--exit` ＋ IL3QKY T18 `--proxy-guard` ＋ **`--cleanup-proxy`** ＋ **`AppSettings.SystemProxyLastServer` 持久化（两个 Enable 点 :1532/:1592）** ＋ iss 卸载段（PowerShell 超时形态） | 批 A | **三件共用通道与 CLI 解析基建，同批做**；iss 改动依赖 `--exit` 与 `--cleanup-proxy` 先就位；**持久化字段须先于 `--cleanup-proxy` 落地**（否则匹配无来源）。**本批产品改动面最大，回滚优先级见 §7** |
| **批 E** | IL3QH3 Core 失败返 0 | 无（**可真正独立并行**，评审员确认） | 单点语义修正；**须连带做 V11（WPF 编译验证）** |
| **批 F** | 全套复跑＋真机验收＋对照表/回执 | A~E | 收尾 |

**每批独立提交**，message 沿用仓库风格 `<emoji> <type>: <中文摘要>`。
**批 D 碰 `windows-avalonia/installer/` 不属冻结面**（冻结的是 `windows/installer/`），无需 `[unfreeze]`；
**批 E 碰 `windows/src/ClashBarX.Core/` 属 active 共享层，也不属冻结面**；
**任何批次都不得碰 `windows/src/ClashBarX.App/**` 等冻结路径**。

## 5. 验收口径（按件给，可执行，缺一不可）

### 5.0 基建事实（r2 新增，C2/I3 采纳——验收口径必须建立在此事实上）

协调席亲核＋评审员实证，**现有测试基建能力边界**：
- `AppTestHelper`（`windows-avalonia/tests/ClashBarX.Avalonia.Tests/TestInfrastructure/AppTestHelper.cs`）提供的是
  **假内核二进制工厂**（`CreateSleepCore`／`CreateEchoCore`／`CreateExitCore`／`CreateArgsEchoCore`／`CreateTreeCore`）
  ＋**进程级等待工具**（`WaitUntilAsync`／`WaitProcessExitedAsync`／`WaitForPidFileAsync`）＋`CleanupDirectory`；
  **没有构造 `AppHost` 的能力**。
- `AppHost` 依赖 `MainWindow`／tray／设置页／`StreamCoordinator` 等重对象，`Initialize()` 数千行；
  **项目不引 Avalonia.Headless**（BOSS IL3HVE C1 已拍不引）。
- `_streams` 是 `private StreamCoordinator?`，在 `AppHost.cs:1132` 直接 new，**无注入口**；
  `StreamCoordinator` 是 **`sealed class`（Core `Streams/StreamCoordinator.cs:10`），非接口 → 无法替身**。
- **L1 可行性已实证（r3 补，第 2 轮复核核实）**：`windows-avalonia/src/ClashBarX.Avalonia/AssemblyInfo.cs:5` 有
  `[assembly: InternalsVisibleTo("ClashBarX.Avalonia.Tests")]`，`AppHost` 是 `internal sealed`(:51)，
  测试工程已 ProjectReference → **提取的 internal 接线方法可被单测直接驱动，L1 落地无障碍**
  （接线方法须落在 Avalonia 程序集内，不得放到测试工程或 Core）。
- **匹配逻辑可单测（r3 补，N3）**：`WindowsSystemProxyController` 构造支持注入 `registryPath`＋`broadcast`
  （`Services/WindowsSystemProxyController.cs:24-28`）→ 可用隔离注册表子键＋临时配置目录做表驱动单测（见 V4b）。

**故本稿验收采用三层口径**（每层都可执行，合起来覆盖病根）：
- **L1 装配逻辑单测**：驱动 §2.1/§2.2 提取出的 internal 接线方法（测的就是接线本身）；
- **L2 VM 级断言**：消费端行为正确（`UpdateMemory`→`TrafficSummary`、`SyncLogLevel`→选择器）；
- **L3 真机验证**：产品装配根真的调了接线（状态栏有内存段、故障时日志页有 stderr）。

**禁止**：写「走 AppHost 真实启动路径」「注入假 payload」这类**无基建支撑的空口要求**（r1 曾犯，已纠）。

| 闸 | 件 | 判据（须留原始输出/截图/日志路径入回执） | 执行方 |
|---|---|---|---|
| **V1** | IL3QGX | **L1**：驱动提取出的 memory 接线方法，喂假 `MemorySnapshot` → 断言 `UpdateMemory` 被调且值正确；**L2**：直接调 `UpdateMemory(假字节数)` → `TrafficSummary` 含 `proxy.traffic.memory` 文案与格式化字节值（两个消费分支 :505/:653 各一条）；**L3 真机**：内核运行时状态栏/页脚出现内存段且随内核变化刷新（截图＋日志双证）；**④读码入回执**：给 `AppHost.StartMemoryStream` 真的 `Start` 了第四条流、回调真的投递到 `UpdateMemory` 的**文件＋符号＋行号**；⑤停核后流停止、无泄漏任务 | Windows 席 |
| **V2** | IL3QKV-1 | **L1**：用 `AppTestHelper.CreateExitCore`／`CreateEchoCore` 假内核驱动 `MihomoProcessManager`，**经提取出的 `WireProcessLogForwarding` 接线**（不是直接 `OnLog = logs.Add`）→ 断言 stderr/stdout 内容**进了 `LogsPageViewModel` 的队列**；**L2**：断言转发用的是 `NormalizeLevel` 而非 `TryDecode`，且**未重复套防洪门**（读码结论＋防洪行为断言）；**L3 真机**：制造内核启动失败（如端口占用/坏配置）→ **日志页能看到 mihomo 自身错误输出**（截图）；**④读码入回执**：`AppHost.Initialize()` 真的调了该接线方法、且**在 `StartAsync` 之前**（文件＋符号＋行号） | Windows 席 |
| **V3** | IL3QKV-2 | **L2**：`SyncLogLevel` 两向各一条（设置页→日志页、日志页→设置页）显示跟随；**L3 真机**：设置页改级别 → 日志页选择器跟随；反向亦然；启动 snapshot 带非默认级别 → 日志页显示该级别；**③不回环已由 §2.3 确证**，验收只需断言「两向各改一次，PATCH 只发一次」（不必再要求施工方自证不回环） | Windows 席 |
| **V4** | IL3QKX | ①`--exit` 通道单测（通知/自身退出/不建窗）；②**真机卸载复现（必须，静态推断不算）**：开系统代理 → 记录注册表 `ProxyEnable`/`ProxyServer` 现值 → 运行卸载器 → 核 **进程已退＋`ProxyEnable=0`＋网络连通正常**；③**兜底路径也验**：制造温和关闭超时（如挂起进程）→ 确认走强杀 **＋`--cleanup-proxy` 真的把 `ProxyEnable` 翻 0** ＋网络恢复；④**匹配清理的负向用例（必须）**：把 `ProxyServer` 改成**用户自设的其他代理** → 执行 `--cleanup-proxy` → 断言**注册表分毫未动**（自清不自伤）；⑤**并存场景（r3 按 N1 限定口径，原「另一份不受影响」过称）**：HKCU 键**全局共享**，同端口配置无法按安装源区分——须**分两种场景各验**：⑴**不同端口/不同数据根**：另一份不受影响；⑵**同端口**：如实记录「瞬时翻转＋运行中另一实例经 `SystemProxyService` 守护约 3s 内自愈回写（`NeedsRewrite`→`Enable`，Core `SystemProxyService.cs:106-108`）」，**不得声称零影响**；⑥**正常退出回归**：托盘退出/主窗关闭仍关代理；⑦**10s 超时实测**：给 Dispose 实际收尾耗时，不足须回报（D2）；⑧**远程目标场景（r3 新增，D12）**：切远程内核并开代理 → 卸载 → 断言 **`ProxyEnable` 与 `ProxyServer` 均未被动**（远程代理不被掐），残留记档 | Windows 席（真机） |
| **V4b** | IL3QKX（r3 新增，N3 采纳） | **匹配逻辑表驱动单测（L1 层，把负向语义提前）**：`WindowsSystemProxyController` 构造支持注入 `registryPath`＋`broadcast:false`（`Services/WindowsSystemProxyController.cs:24-28`，协调席已核），配置路径同样可注入临时目录 → 覆盖**六要素全组合**：①本应用值＋本地 host＋`ProxyEnable=1` → **清**；②值不等（用户改过）→ **不动**；③**远程 host** → **不动**；④`SystemProxyLastServer` 为空（旧版本升级）→ **不动**；⑤`ProxyEnable` 已 0 → **不动**；⑥配置/注册表读取失败 → **不动**（fail-safe）。**每条断言注册表前后逐字对比，不只看开关** | Windows 席 |
| **V5** | IL3QKY | ①参数解析＋通道单测；②**真机**：运行实例在跑时执行 `--proxy-guard` → 守护立即探测（日志时间戳证）＋该 CLI 进程自身退出；③首实例带 `--proxy-guard` 启动 → 随启动即探测（断言走 `Start(probeImmediately: true)`，**Core 零改动**）；④不与 WPF 实例互相误触发（机器上有 WPF 残留实例则验，无则记「环境不适用」） | Windows 席 |
| **V6** | IL3QH3 | ①**三态各一条用例**：未测过→空串／失败(503/504)→「超时」／成功→`"{v} ms"`；②**与组测速一致性断言**：同失败条件下单节点与组显示同为「超时」；③**反转探针**：把失败分支临时改回 `null` → **只跑 V6 的失败用例**（不必跑全量 CI）→ 必须挂 → **立即还原**；**严禁把突变态提交**（回执须附还原后 `git diff` 为零的证明）；④确认 `DelaySamples` 未被污染（D6 边界） | Windows 席 |
| **V7** | 全族 | **CI 全绿**：`windows-ci` 双 job（Core.Tests ＋ Avalonia sln）；**用例数只增不减**（当前基线 Core **539**＋Avalonia **276**，以 CI 实跑 `Passed:` 锁数不静态锁死）；`dotnet build` **0 warn 0 error**；**CI 注解 0 条** | CI，协调席核 job 级 |
| **V8** | 全族 | **零压制审计**：新增/改动面 grep `NoWarn`／`.editorconfig`／`ruleset`／`SuppressMessage`／丢弃式 `_=` **零命中**；无删用例、无放宽断言、无 `Assert.True(true)` | 协调席 |
| **V9** | 全族 | **边界审计**：`git diff --stat` 确认 **macOS `Sources/`／`Tests/`／`Scripts/` 零触碰**；**冻结路径零触碰**（frozen-guard 绿）；改动面只在 `windows-avalonia/**` ＋ `windows/src/ClashBarX.Core/**`（active 共享层） | 协调席 |
| **V10** | 全族 | **本地化**：若新增用户可见文案，`CoreL10n` zh/en **成对**（本稿预期不新增文案——memory/timeout 键均已存在；`--cleanup-proxy` 是 CLI 无 UI 文案；若施工发现需新增须回报） | 协调席 |
| **V11** | 批 E（r2 新增 I4；**r3 按 N2 改对判据**） | **WPF 编译不破验证（必须）**：本批改了 Core `TestNodeAsync` 返回值语义，而 **WPF `App/Core/ProxyPageViewModel.cs:738` 也调它**；WPF 已退出 CI，**frozen-guard 拦文件改动不拦编译失败**。<br>**⚠️ r1/r2 判据是假闸，已纠**：`windows/ClashBarX.sln` 经退役阶段 1 **已改造成「Core＋Core.Tests 专用」**（协调席实证该 sln 只含两个工程：`ClashBarX.Core`、`ClashBarX.Core.Tests`；见 `WPF_RETIREMENT_SPEC.md` §3.4／`windows/FROZEN.md` §2），**build 它一行 WPF App 都编译不到**，只会得到一份绿输出＝本稿 §5 末尾自禁的「形式主义造证」。<br>**正确判据**：Windows 席手动 **`dotnet build windows/src/ClashBarX.App/ClashBarX.App.csproj`**（`net8.0-windows`＋`UseWPF`，SDK 8 可建；该 csproj 经 ProjectReference 引 Core，是 WPF 产品编译的**唯一有效入口**），**构建输出入回执、0 error**；**NU1701 属 BOSS IL3HUY 知情接受的警告，不计 error**（记录在 `windows/MIGRATION-GUIDE.md` §9.1）。**不得依赖已冻结的 `ClashBarX.App.Tests` 作编译判据**。并记档「WPF 单节点失败显示连带从空白变超时，因已退役不发货故无用户影响」 | Windows 席 |

**跑挂回报机制**：任何闸跑挂须**原样回报输出**，不得自行放宽判据后签核；判据本身若不可执行须**停下呈报协调席**，禁形式主义造证。

## 6. 硬约束

1. **禁压制**：NoWarn／.editorconfig／ruleset／SuppressMessage／丢弃式 `_=` 一律不得用于消警告；
2. **用例数与断言强度不得下降**；新增测试须覆盖**装配层接线**（本族病根），不得只补单体类用例；
3. **macOS 侧零触碰**（`Sources/`、`Tests/`、`Scripts/`）；
4. **冻结面零触碰**（`windows/src/ClashBarX.App/**`、`windows/installer/**`、`windows/prototypes/**`、
   `windows/scripts/**`、`windows/tests/ClashBarX.App.Tests/**`）——只读作参考源；
5. **共享 Core 改动允许**（active 层），但**本批确实会改 Core**（批 E `TestNodeAsync` 返 0）——
   **签名不变故编译应不破，但必须按 V11 手动构建 `windows/src/ClashBarX.App/ClashBarX.App.csproj` 实证**
   （**不是 `windows/ClashBarX.sln`——该 sln 经退役阶段 1 已不含 WPF App，build 它是假闸**），
   不得以「WPF 已退役」为由跳过；**不得声称「Core 改动只影响 Avalonia」**（WPF :738 也调）；
6. **长连接统一走 `StreamCoordinator`**（sealed，无注入口），禁在 View/VM 自建任务；
   可测性靠**提取接线方法**（D9），**不得为此把 `StreamCoordinator` 改成接口或加注入构造**（扩大范围）；
7. **UI 线程投递统一 `Dispatcher.UIThread.Post`**，对齐既有三条流口径；
8. **不新增第三方依赖（含 Avalonia.Headless）**；**不做视觉改动**；
9. **iss 脚本既有坑位知识不得破坏**（`StartsWith` 字面前缀／`OrdinalIgnoreCase`／Inno `{{ … }` 转义／UTF-8 BOM）；
10. **锚点用「文件＋符号名」复核**，行号会漂（先例：IL3HVD M-1 锚点漂移 21 行）；
11. **三个 CLI 动作都必须在单实例守卫之前处理**，否则短命 CLI 进程被守卫挡掉（r2 新增）。

## 7. 回滚方案

- 每批独立提交 → 单批可 `git revert` 而不影响其他批；
- **批 D 风险最高**（改退出链＋安装器＋新增 CLI）：若真机卸载验收不过，**先 revert iss 改动回到强杀形态**
  （回到已知状态，虽然仍有断网缺陷但不引入新未知），再修 CLI 通道；
- 批 A/B/C 属加法接线＋方法提取，revert 即回到「不显示/不同步」的已知状态，无数据损坏风险；
- 批 E 单行语义修正，revert 即回空白显示（**注意 revert 会同时还原 WPF 行为**）。

## 8. 派工与边界

- **执行方＝Windows 席（小Y／小T）**——需真机 Windows 与 `dotnet`，**协调席本机无 dotnet SDK**
  （`which dotnet` → not found），不得写「本机跑 dotnet test」；协调席只核结果与读码抽验；
- 分支形态：`feature/win-wiring-fix`，基线 integration @ `cb4d897`，推 origin＋gitee 双仓同点；
- 回执须含：逐件签核表（**V1~V11＋V4b** 对应证据路径）、真机取证（截图/日志/注册表前后值）、
  **L1/L2/L3 三层各自的证据**、用例数前后对账、零压制审计输出、边界 diff 清单、
  **V11 的 `ClashBarX.App.csproj` 构建输出**、**V6③ 反转探针还原后净 diff 为零证明**、
  **V4⑤ 同端口场景的瞬时翻转＋守护自愈如实记录**、**V4⑧ 远程目标未被动证明**、跑挂与返工记录；
- **与其他席在途改动冲突先呈报**，不得自行合并；
- **协调席抽验清单须显式点名 V1④／V2④ 两项读码证据**（r3 采纳复核建议：这两项是「提取了接线但忘记调」
  的唯一书面防线，且为 Windows 席自报，**协调席必须自己按文件＋符号复核 `AppHost` 真的调了接线方法**，
  不采信回执自述）；另抽验 V4b 表驱动单测是否真覆盖六要素全组合、V11 构建的是否真是 App csproj；
- 协调席抽验后 `--no-ff` 合入 integration。

## 9. 基线事实锚点表（供评审抽验，协调席亲核 @ `cb4d897`；**第 1 轮评审已独立抽验 12 处全真**）

| 事实 | 锚点（文件＋符号） |
|---|---|
| Avalonia 三条流 | `AppHost.cs` `StartTrafficStream` / `StartConnectionsStream` / `StartLogsStream` |
| WPF 四条流 | `windows/src/ClashBarX.App/App.xaml.cs` 流启动段（含 `StartMemoryStream`） |
| memory 端点 | `windows/src/ClashBarX.Core/Mihomo/MihomoEndpoint.cs` `Memory()` |
| **memory 快照模型（已存在）** | `windows/src/ClashBarX.Core/Models/MemorySnapshot.cs` `record MemorySnapshot(long Inuse)`＋`windows/src/ClashBarX.Core/Json/ClashBarJsonContext.cs:34` `[JsonSerializable(typeof(MemorySnapshot))]`（r3 补全 `Json/` 子目录） |
| **L1 可行性（r3）** | `windows-avalonia/src/ClashBarX.Avalonia/AssemblyInfo.cs:5` `InternalsVisibleTo("ClashBarX.Avalonia.Tests")`；`AppHost.cs:51` `internal sealed class AppHost` |
| **sln 实际内容（r3，V11 判据依据）** | `windows/ClashBarX.sln` **只含 `ClashBarX.Core`(:8)＋`ClashBarX.Core.Tests`(:12)**，**无 WPF App**；`windows/` 下无其他 sln |
| **WPF 编译唯一入口（r3）** | `windows/src/ClashBarX.App/ClashBarX.App.csproj`（`net8.0-windows`＋`UseWPF`，ProjectReference 引 Core） |
| **代理写入值形态（r3，匹配判据）** | Core `SystemProxy/SystemProxyModels.cs:6` `ServerDisplay => Port > 0 ? $"{Host}:{Port}" : Host`；`Controller.Enable` 直写该值到 `ProxyServer` |
| **Enable 调用点（r3，持久化落点）** | `AppHost.cs:1532`（退出状态恢复链）／`:1592`（从内核配置启用）；Core `SystemProxyService.cs:47-49` 统一入口；守护自愈 `:106-108` 用 `_expected` 同值回写 |
| **远程 host 来源（r3，D12 依据）** | `AppHost.cs:1591` `proxyHost = _remoteStore?.ActiveMachine is { } machine ? machine.Host : "127.0.0.1"` |
| **Controller 可注入（r3，V4b 依据）** | `Services/WindowsSystemProxyController.cs:24-28` 构造 `(string? registryPath = null, bool broadcast = true)` |
| **AppSettings 无端口字段（r3，D11 依据）** | `Persistence/AppSettingsStore.cs:19-41`（`CorpProxyPort` 是企业代理非内核 mixed-port）；运行期端口来自 API `ConfigSnapshot.MixedPort` |
| **日志页绑定属性（r4，S1 依据）** | `MainWindow.axaml:1065` `SelectedItem="{Binding SelectedLogLevelOption}"`（计算属性 `LogsPageViewModel.cs:176-183`，getter 从 `_logLevel` 算）；设置页对照 `:1800` 绑 `SelectedLogLevelLabel`（CoreSettings 双通知故正常） |
| **退出链语义（r4，S2 依据）** | `MainWindow.axaml.cs` `RequestShutdown` 调 `desktop.Shutdown()`；Avalonia 11.3.23 `ClassicDesktopStyleApplicationLifetime.cs` 源码：`Shutdown()` 传 force=true **跳过** `ShutdownRequested`（事件仅在 `if (!force)` 分支，`TryShutdown()` 与平台关闭请求才触发）；`IClassicDesktopStyleApplicationLifetime` 接口含 `TryShutdown(int exitCode = 0)` 公开方法（`Shutdown` 承自父接口 `IControlledApplicationLifetime`） |
| **iss 无 BOM（r4，S3 依据）** | 基线 blob 头 16 字节＝`; ClashBarX Wind`（无 EF BB BF，UTF-8 无 BOM＋CRLF）；BOM 坑位属 WPF 轨 `.ps1` 历史 |
| 死回调 | `windows-avalonia/.../ViewModels/ProxyPageViewModel.cs` `UpdateMemory` |
| 内存消费端 | 同上 `TrafficSummary` 拼接处（两个 `_memoryInuse is { } memory` 分支） |
| OnLog 声明/产出 | `windows-avalonia/.../Services/MihomoProcessManager.cs` `OnLog`（**不在 Core**） |
| OnLog 测试侧订阅 | `windows-avalonia/tests/ClashBarX.Avalonia.Tests/Core/MihomoProcessManagerTests.cs`（4 处＋「子进程标准输出经OnLog转发」用例） |
| 日志 API | `windows/src/ClashBarX.Core/Logging/MihomoLogDecoder.cs` `NormalizeLevel` / `TryDecode` |
| 级别事件与同步 | `CoreSettingsViewModel.cs` `LogLevelChanged`／`SyncLogLevel`；`LogsPageViewModel.cs` `LogLevelChanged`／`SyncLogLevel`（**同名不同类；两个 SyncLogLevel 都只发 PropertyChanged**） |
| 退出链 | `MainWindow.axaml.cs` `RequestExit`；`App.axaml.cs` `OnShutdownRequested`；`AppHost.cs` `Dispose`（`_systemProxy.Disable()`） |
| **代理 Disable 语义** | `windows-avalonia/.../Services/WindowsSystemProxyController.cs` `Disable()`（**只翻 `ProxyEnable=0`，保留 Server/Override**）＋`BroadcastChange()` |
| **ExpectedTarget 不持久化** | `windows/src/ClashBarX.Core/SystemProxy/SystemProxyService.cs` `ExpectedTarget`（内存态 `_expected`） |
| 安装器（Avalonia） | `windows-avalonia/installer/clashbarx.iss` `[UninstallRun]`（强杀＋`runhidden`）／`[UninstallDelete]`（只清 `{app}`，保留 `%APPDATA%`） |
| 安装器（WPF 对照） | `windows/installer/*.iss` `[UninstallRun]`（**只 `--exit`，无强杀无固定等待**） |
| 单实例命名 | `windows-avalonia/.../Interop/SingleInstanceGuard.cs` `MutexNameBase`／`AppendDataRootSuffix` |
| WPF 通道名 | `App.xaml.cs` `ExitEventName`／`GuardTriggerEventName`／`ActivateEventName`／`SingleInstanceMutexName`（**均裸名无后缀**） |
| CLI 常量 | `windows/src/ClashBarX.Core/ProxyGuard/ProxyGuardService.cs` `CliTriggerArgument` |
| **守护 Start 可选参（已存在）** | 同上 `Start(bool probeImmediately = false)`（**Core 无需改**） |
| 测速失败映射 | `windows/src/ClashBarX.Core/Proxies/ProxyBoardService.cs` `TestNodeAsync`（null）／组测速分支（记 0） |
| 测速消费端（双轨） | Avalonia `ProxyPageViewModel.cs` `ApplyNodeTestResult`／`FormatDelay`／`TestNodeCoreAsync`；**WPF `App/Core/ProxyPageViewModel.cs:738` 同样调 `TestNodeAsync`** |
| 测试基建能力 | `AppTestHelper.cs`（假内核工厂＋进程等待，**无 AppHost 构造**）；`StreamCoordinator` **sealed 无注入口** |
| 批4 规划记录 | `windows-avalonia/BATCH3_CHECKLIST.md` T17/T18/T19 段 |

## 10. 未确证项（诚实记档；r2 已闭合 2 项）

1. **卸载断网未实机复现**——静态链五环完整（评审员抽验证实），但未在真机执行卸载验证。V4 要求施工方补真机复现；
   **若真机验不出断网（如另有清理机制），须回报并重新定性，不得按本稿推断强行签核**。
2. **批4 T18/T19 是否已在别处派工**——仓库内只见规划记录与安装器规避注释，未见实施单/验收记录。
   施工前须确认无重复派工（协调席已查 Gitee 无在途件，但别席本地分支无法从仓库证据确认）。
3. ~~两个 `SyncLogLevel` 是否互相触发~~ → **r2 已闭合（I2）**：协调席逐行读＋评审员独立实证，
   两者都只发 `PropertyChanged`、不发 `LogLevelChanged`，**不回环**，已写入 §2.3，不再下放施工方。
4. ~~memory payload 解析模型是否已在 Core~~ → **r2 已闭合（M2）**：`MemorySnapshot` record 已存在且已登记
   `JsonSerializable`（评审员实证），§2.1 直接写复用。
5. **10s 温和关闭超时是否足够**（r2 新增，M3）——协调席自定经验值，**无 WPF 对照**（WPF iss 只 `--exit`、
   Inno 默认等进程结束、无固定时长）。V4⑦ 要求施工实测 Dispose 收尾耗时，不足则回报调整，**不得静默改数**。
6. **fail-safe 的代价：存量升级用户首次卸载仍可能残留**（r3 新增，D11 的明示边界）——
   `SystemProxyLastServer` 是本版新增字段，**从旧版本升级上来且升级后未再触发过 Enable 的用户**，该字段为空
   → 匹配不成立 → `--cleanup-proxy` 不动 → 若此时走的是强杀兜底路径，代理仍残留。
   **这是 fail-safe 的必然代价（宁可不判也不误清），协调席明示接受**；
   缓解：`--exit` 温和关闭是主路径（成功即经 Dispose 正常关代理，与本字段无关），强杀只是兜底。
   **须在 CHANGELOG／文档「已知限制」如实写出，不得声称「卸载断网已彻底根治」**；
   施工回执须记此边界，V4 不要求覆盖该场景为「通过」（属明示接受而非漏修）。

## 11. 第 1 轮评审意见逐条处置表（2026-12-17，review-worker，verdict `With fixes`）

评审员独立抽验 **12 处全真**（仅行号少量漂移，在本稿自述容忍范围内）；2 Critical＋4 Important＋4 Minor。
**协调席按 receiving-code-review 纪律：先验证再改，全部意见先自己复核事实再处置。**

| # | 级别 | 意见 | 处置 | 落点 |
|---|---|---|---|---|
| **C1** | Critical | §2.5 写「Core 补 `probeImmediately` 可选参」是事实错误——`ProxyGuardService.Start(bool probeImmediately = false)` 已存在 | **采纳（协调席复核证实 :122 含 XML 注释「为 CLI 触发的首启语义」）**：改为「Avalonia 侧 CLI 解析后传 `probeImmediately: true`，**Core 零改动**」；§4 批 D 与 §6 第 5 条的 Core 改动边界同步修正（本批 Core 改动只剩批 E） | §2.5 第 3 条、§4、§6.5、§9 |
| **C2** | Critical | V2②「假内核走 AppHost 真实启动路径」可行性未验证，等同把设计漏洞下放施工方 | **采纳（协调席核实基建：`AppTestHelper` 只有假内核工厂＋进程等待、无 AppHost 构造；`StreamCoordinator` sealed 无注入口；不引 headless）**：新增 §5.0 基建事实＋**三层口径 L1/L2/L3**；修法改为**提取接线为 internal 可测方法**（D9），L1 驱动它、L3 真机验装配根真的调它。**不采用评审建议的 (a) 纯降级**——降级会丢掉「装配逻辑本身正确」的证明，提取法既覆盖病根又可执行 | §0、§2.2 修法 1-2、§5.0、V2、D9 |
| **I1** | Important | D2「强杀后不代清＋卸载器输出提示」是治标：iss `runhidden` 静默，用户看不到提示＝静默残留断网，违反零遗留 | **采纳并强化（协调席核出比评审建议更精确的事实）**：`Disable()` **只翻 `ProxyEnable=0`、保留 Server/Override** → 治本动作只需翻开关，**比评审建议的「清理代理键」范围更小、误伤更低**。新增 **`--cleanup-proxy`** 短命 CLI（D10），**匹配本应用端口才调既有 `Disable()`**（复用已测逻辑含广播，零 PowerShell 重写）；不匹配一律不动。**并核出 `ExpectedTarget` 不持久化**，故匹配判据必须是「注册表现值 vs 配置端口」而非 `ExpectedTarget` | §2.4 关键事实＋修法 4、D2、D10、V4③④ |
| **I2** | Important | §10 第 3 项「要求施工方读码判断是否回环」＝下放设计漏洞，该事实方案阶段即可闭合 | **采纳（协调席逐行读实现复核，与评审员同结论）**：两个 `SyncLogLevel` 都只发 `PropertyChanged`，`LogLevelChanged` 只在 `LogLevel` setter 内触发 → **不回环，已确证**。§2.3 写入确证结论、删防回环前置；§10 第 3 项标闭合；V3 不再要求施工方自证 | §2.3、§10.3、V3 |
| **I3** | Important | V1②「注入假 payload」空洞——没说怎么注入，现有代码是否支持可测性未核 | **采纳（协调席核实 `_streams` 私有直接 new、`StreamCoordinator` sealed 无替身可能）**：改为 **L1 驱动提取出的接线方法＋L2 VM 级断言（两个消费分支各一条）＋L3 真机＋④读码行号入回执**，删除模糊的「注入假 payload」 | §2.1 修法 5、V1、D9 |
| **I4** | Important | Core 改动可能破坏 WPF 编译而 CI 不可见（WPF 已退出 CI，frozen-guard 拦文件不拦编译） | **采纳，但纠正评审一处推论**：评审称「C1 已证本批 Core 实际无需改，此项可能自动消除」——**不成立**：批 E 的 IL3QH3 A 案**确实改 Core `TestNodeAsync`**，且**协调席查出 WPF `App/Core/ProxyPageViewModel.cs:738` 也调它**（评审未查此点）。故新增 **V11**（手动构建 WPF 产品工程、输出入回执）＋§6.5 强化＋§2.6 记档连带行为变化，**明禁「Core 改动只影响 Avalonia」的声称**。<br>**⚠️ r2 当时把 V11 判据写成 `dotnet build windows/ClashBarX.sln` 是错的**（该 sln 已不含 WPF App），第 2 轮复核 N2 抓出、**r3 已改为 build `ClashBarX.App.csproj`**，见 §12 N2 | §2.6 连带影响、V11、§6.5、§9 |
| **M1** | Minor | §9 建议附「已核 N 处」增强追溯 | **采纳**：§9 表头注明「第 1 轮评审已独立抽验 12 处全真」 | §9 |
| **M2** | Minor | §2.1「若 Core 已有则复用」应直接写已存在（`MemorySnapshot` 评审已实证） | **采纳**：§2.1 第 2 条直接写复用 `Models/MemorySnapshot.cs:9`＋`JsonSerializable` 已登记，**施工方无需再查、不得另造类型**；§10 第 4 项标闭合 | §2.1、§9、§10.4 |
| **M3** | Minor | 10s 超时无推导来源 | **采纳并诚实标注**：协调席核 WPF iss **只 `--exit` 一步、无强杀无固定等待**（Inno 默认等进程结束）→ **10s 是协调席自定经验值、无 WPF 对照**，不虚构先例；V4⑦ 要求实测 Dispose 耗时，不足须回报不得静默改数 | D2、§10.5、V4⑦ |
| **M4** | Minor | V6③ 反转探针须注明只跑该用例、即还原，防提交突变态 | **采纳**：V6③ 明写「只跑 V6 失败用例、不必全量 CI、立即还原、**严禁提交突变态**、回执附还原后净 diff 为零证明」 | V6③ |

**评审员独立判断中被采纳为「保留不改」的两处**（避免过度修改）：
- **D3 memory 常开论证充分**（memory WS 极轻量、与 traffic 同形态、平台 UI 范式差异不构成矛盾）→ 保留；
- **批 A 先行成立且最优**（OnLog 是后续调试诊断前提）、**批 E 可真正独立并行** → 保留。

**本轮无技术反驳**：C1/C2/I1/I2/I3/I4 问题定性**全部成立**，协调席复核后采纳。
唯一纠正的是评审 I4 里「Core 无需改故此项可能自动消除」的**推论**（附反证：WPF :738 调 `TestNodeAsync`），
**不影响 I4 问题定性本身成立**，且该纠正使 I4 更必须做。

## 12. 第 2 轮快速复核意见逐条处置表（2026-12-17，review-worker，verdict `With fixes`）

复核结论：第 1 轮 **10 条中 9 条真修、1 条部分修**（I4 分析纠正成立但 V11 判据本身错）；
新增 **2 Important＋2 Minor**，全部为**改稿级**（重钉判据文字），无返工级改动。
复核员并独立证实：**I4 反驳成立**、**L1 可行**（`InternalsVisibleTo`）、**D10 不超范围**、**D9 防漏够用**。

| # | 级别 | 意见 | 处置 | 落点 |
|---|---|---|---|---|
| **N1** | Important | **`--cleanup-proxy` 匹配判据欠钉＋远程会误清**：①「配置」指哪个文件没钉（`AppSettings` 无端口字段、运行期端口来自 API 而强杀后 API 不可达、本地候选文件多个）②全仓无 YAML 解析器＋禁依赖 ③**远程目标只比端口会命中 → 掐掉用户仍在用的远程代理＝自伤** ④V4⑤「另一份不受影响」过称（HKCU 全局共享、同端口无法区分安装源、守护约 3s 自愈） | **采纳问题定性（协调席逐条复核证实），但修法改进并附证据**：复核建议「读配置取端口」有三条硬障碍（无端口字段／API 不可达／无 YAML 解析器＋禁依赖＋多候选文件）→ **改为持久化「我最后写入的 `ServerDisplay`」做逐字匹配**（新增 `AppSettings.SystemProxyLastServer`，两个 Enable 点 :1532/:1592 后写；守护自愈用 `_expected` 同值故无需额外记录；record 带默认值兼容旧 JSON、旧版本字段空→不动）。**判据六要素钉死**（值逐字相等＋host ∈ {127.0.0.1, localhost}＋`ProxyEnable==1`＋任一读取失败一律不动）。**远程裁定不清**（D12，残留记档用户侧处置）。V4⑤ 拆两场景并要求如实记录瞬时翻转＋守护自愈；新增 V4⑧ 远程场景断言未被动 | §2.4 修法 4、D11、D12、V4⑤⑧、§9 |
| **N2** | Important | **V11 判据落空**：`windows/ClashBarX.sln` 经退役阶段 1 已改造成 Core＋Core.Tests 专用，**不含 WPF App** → build 它只编译 Core（CI 早已双覆盖），「WPF 编译不破验证」完全落空，回执会是绿输出但 WPF 一行没编译＝本稿自禁的形式主义造证 | **采纳（协调席实证 sln 只含 :8 Core／:12 Core.Tests，WPF App csproj 独立存在）**：V11 判据改为 **`dotnet build windows/src/ClashBarX.App/ClashBarX.App.csproj`**（唯一有效编译入口，ProjectReference 引 Core），注明 NU1701 属 BOSS IL3HUY 知情接受不计 error、不得依赖已冻结的 App.Tests 作判据；§6.5 同步改并明写「不是 sln，sln 已不含 WPF App」。**此错系协调席写 V11 时未核 sln 现状，已在 r2 主动交出请复核员核，被证实** | V11、§6.5、§9 |
| **N3** | Minor | V4 缺匹配逻辑本身的单测闸（③④只走真机）；`Controller` 构造已支持注入隔离子键，可单测 | **采纳**：新增 **V4b 表驱动单测**，覆盖六要素全组合（本应用值→清／值不等→不动／远程 host→不动／字段空→不动／已关→不动／读取失败→不动），每条断言注册表前后逐字对比；§5.0 补可注入事实 | V4b、§5.0 |
| **N4** | Minor | **Inno 无「等待上限 10s」旗标**——`waituntilterminated` 是无上限等待，直接用会让卸载器挂死；超时须在 PowerShell 或 `[Code]` 段实现 | **采纳**：§2.4 修法 3 点名实现形态——并入既有 PowerShell 段：`Start-Process --exit -PassThru` → `Wait-Process -Timeout 10` → 仍活才路径过滤强杀 → 再 `--cleanup-proxy`；**不另开 `[Code]` 段**（协调席裁，减少 iss 复杂度） | §2.4 修法 3 |
| **N5** | 建议 | D9「提取了但忘记调」唯一薄弱点是 V1④/V2④ 为 Windows 席自报，建议 §8 显式点名抽验 | **采纳**：§8 明写协调席抽验清单**必须点名 V1④／V2④**，自己按文件＋符号复核 `AppHost` 真调了接线方法，**不采信回执自述**；另点名抽验 V4b 六要素覆盖与 V11 构建对象 | §8 |
| **N6** | 瑕疵 | §9 锚点 `ClashBarJsonContext.cs` 未写 `Json/` 子目录（复核员注明「无害瑕疵，不单列」） | **采纳顺手补全** | §9 |

**复核员判定「保留不改」而协调席采纳的四处**（避免过度修改）：
- **I4 反驳成立**（WPF :738 确实调 `TestNodeAsync`、签名不变编译不破、连带行为变化记档属实）→ §2.6 保留；
- **L1 落地无障碍**（`InternalsVisibleTo` 已配、`AppHost` internal sealed、测试工程已引用）→ D9 提取法保留，**不改用 headless**；
- **D10 不超 BOSS 拍的范围**（是缺陷治本机制件非新功能；BATCH3_CHECKLIST 的「批4」旧标注被 BOSS「两件提前」新裁定覆盖）→ 保留；
- **D9 防漏三重覆盖够用**（读码入回执＋L3 真机＋协调席抽验）→ 只按 N5 加强抽验点名，不加额外机制。

**本轮技术反驳一处（附证据，问题定性仍采纳）**：N1 的**问题定性完全成立**（判据欠钉、远程误清、V4⑤ 过称），
但复核建议的修法「读配置取端口」协调席**不采**，改为持久化自己写过的值——
反证：①`AppSettingsStore.cs:19-41` 无内核端口字段；②端口来自 API `ConfigSnapshot.MixedPort`（`AppHost.cs:1579-1592`）而强杀后内核已死；
③全仓无 YAML 解析器（运行期只读 API JSON）＋§6.8 禁第三方依赖＋候选配置文件多个。
**持久化方案更精确（逐字匹配自己写过的值，用户改过即不动）、零解析、天然 fail-safe**，且远程边界由 host 白名单一并解决。

**闭环状态**：两轮共 **2 Critical＋6 Important＋6 Minor＋2 建议** 全处置。
r3 待最终确认后即可定稿派工（复核员明示「修完问题 1/2＋顺手落 3/4 即可放行，无需再走全量评审」）。

## 13. 第 3 轮：协调席亲核记档（2026-12-17，子代理通道中断后代核）

**背景（如实记档）**：第 3 轮聚焦确认子代理因**用户级 Token 月度配额耗尽而中断**（使用量 1001.7M／限制 1000M，
该通道 2027-01-01 前不可用）。按「协调席能自核的事不派（子代理）」纪律，**协调席亲自核完该轮全部待核点**。

### 核 1：source-gen 序列化登记（r3 曾担心的新 Critical）——**无漏洞**

`Persistence/AppSettingsStore.cs:11-13`：`AppSettingsJsonContext` 是 `[JsonSerializable(typeof(AppSettings))]`
的 source-gen 上下文——**登记的是类型，不是逐字段**（source-gen 没有逐字段登记模型），record 的全部 public
属性（含 positional 构造参数）**编译期自动纳入生成代码** → 新增 `SystemProxyLastServer` 参数后重新编译即自动支持，
**不存在「字段未登记」的故障形态**。既有注释明写两条约定（:7-10）：①「新字段带默认值以兼容旧 JSON」
（:15 record 声明处同款约定）——旧 JSON 缺字段时反序列化用默认值；②Load/Save **双向都走
`AppSettingsJsonContext.Default.AppSettings` 的 TypeInfo 重载**（:66-67/:92），不走无 options 的反射调用
（NativeAOT 下会抛 `PlatformNotSupportedException`）。**施工只须加参数带默认值，不改序列化基建。**

### 核 2：`_expected` 恒等性（「守护自愈同值故无需记录」的推断）——**成立**

Core `SystemProxy/SystemProxyService.cs` 全类逐一核：
- `_expected` 唯一置值点＝`Enable(target)` 的 `:52`；唯一清空点＝`Disable()` 的 `:67`（`_expected = null`）；
- 守护自愈 `:106-108` 用 `_expected` **原值**回写，不改 `_expected`；`NotifyRegistryChanged`/`RefreshState` 均不改；
- Avalonia 全仓 `SystemProxyTarget(` 构造＋`Enable(` 调用**只有** `AppHost.cs:1532`／`:1592` 两处（协调席全仓 grep 复核）。
→ **`_expected` 恒等于最后一次 `Enable` 的 target**；持久化落点 :1532/:1592 覆盖全部写入路径，无失配路径。
`Disable` 清 `_expected` 但**不清** `SystemProxyLastServer` 的边界定性已补进 §2.4（有意保留，判据里的
`ProxyEnable==1` 保证关代理后不触发）。

### 核 3：host 白名单完备性——**对应用自己的写入完备**

本地写入恒为 `"127.0.0.1"`（`AppHost.cs:1591` 三元的 else 分支，无其他本地形态）；远程写入
`machine.Host`（用户配置）。白名单 `{127.0.0.1, localhost}` **覆盖应用自己写入的全部本地值**；
`::1`／`0.0.0.0`／机器名**从未被应用写入**——且匹配还要求与持久化值**逐字相等**（双保险），
即使白名单有漏也翻不过相等判据。**退化场景记档**：用户把「远程机」Host 配成 `localhost` → 命中白名单 →
会清（该场景下「远程内核」实际跑在本机，属 V4⑤ 同端口多实例同族边界，概率极低，记档接受）。

### 核 4：V11 判据（N2 改后）——**正确**

`windows/src/ClashBarX.App/ClashBarX.App.csproj` 实读：`TargetFramework=net8.0-windows`＋`UseWPF=true`＋
`ProjectReference` 引 `ClashBarX.Core` ✓；NU1701 注释与 `windows/MIGRATION-GUIDE.md` §9.1 的
BOSS IL3HUY 裁定口径一致（知情接受、禁 NoWarn）✓。**是 WPF 产品编译的唯一有效入口**，V11 判据成立。

### 结论

**三处疑点＋N2 全部闭合，无新 Critical/Important。**
两轮评审意见（2C＋6I＋6M＋2建议）＋聚焦确认的三处疑点**全部处置完毕，评审-修复闭环完成**。
**本稿 r3 定稿，可派工**（受 §8 边界与 §5 验收口径约束，协调席抽验点名清单生效）。

## 14. 施工呈报处置表（批 A~G＋S1~S5，2026-12-18，协调席源码级复核与验收）

施工：小T（接手小Y，换手核验＝双仓零分支零回执、全新开工，#53004002）。
分支 `feature/win-wiring-fix` @ **`a9f062f`**（基线 15be8e9，五批独立提交：
批 A `8d835eb` OnLog／批 B `8830402` memory 流／批 C `a0f95f1` 日志级别／批 D `a71e478` CLI 三通道＋
卸载段／批 E `a9f062f` 测速返 0）。小T 按「有异议先呈报」纪律报三处，协调席逐处源码级复核：

| # | 呈报 | 复核结论 | 处置 |
|---|---|---|---|
| **S1**（#53005804） | V3 通知缺口：SyncLogLevel 只发 `LogLevel` 通知，但日志页 ComboBox 绑 `SelectedLogLevelOption` → 显示不跟随 | **成立**（协调席基线读码实证：`MainWindow.axaml:1065` 绑 `SelectedLogLevelOption`、`LogsPageViewModel.SyncLogLevel:198` 只发 `PropertyChanged(nameof(LogLevel))`；设置页正常正因 CoreSettings 侧**双通知**） | **采纳拟最小修**：SyncLogLevel 补发 `PropertyChanged(nameof(SelectedLogLevelOption))`（镜像双通知，不发 `LogLevelChanged` 不回环）＋L2 补通知断言。§2.3 已回写（含教训：改 VM 发通知须核 UI 绑定属性名） |
| **S2**（#53006693） | 正常退出链断链：`Shutdown()` force 不触发 `ShutdownRequested` → `Dispose` 从不跑 → **主动退出也泄漏代理** | **成立**（协调席核 **Avalonia 11.3.23 源码**：`Shutdown()`→`DoShutdown(e,true,true,…)` 跳过事件，事件仅在 `if (!force)` 分支；`TryShutdown()`→force=false 触发；接口 `IClassicDesktopStyleApplicationLifetime` 有 `TryShutdown` 公开方法；平台关闭请求（OS 关机）force=false 也触发——历轮 taskkill 清场故未暴露） | **采纳拟最小修**：`RequestShutdown` 改调 `desktop.TryShutdown()`（不新造第二条退出路径、`_allowExit` 不变、处理器不设 Cancel）。§2.4 缺陷边界已改写＋此修同时治**托盘退出泄漏（V4⑥）与 `--exit` 生效（V4②）**。**定性升级：主动退出泄漏代理是 v1.3.0 起既有缺陷（比卸载强杀更高频），随本件治** |
| **S3**（#53005114） | iss「UTF-8 带 BOM」与实测不符（无 BOM） | **成立**（协调席核基线 blob 头 16 字节＝`; ClashBarX Wind`，无 EF BB BF） | **回写措辞**（§6.9）：BOM 坑位属 WPF 轨 .ps1 历史，本 iss 无 BOM，施工口径＝保持现状编码不增不删 |
| **S4**（#53005114 预告） | 实现形态裁定：`Wait-Process -Timeout 10` 等的是**路径过滤后的运行实例**（先捕获 targets）而非 `--exit` CLI 进程自身 | **成立且正确**（CLI 通知后即退、等它等于没等，会架空 D2 预算） | **采纳**：与 D2 语义完全对齐（等温和关闭的对象是运行实例），不算偏离 N4 字面。iss 已照此实现，协调席抽验读全文确认（含 `CloseApplications=no` 防 Inno 自带关闭抢先杀进程绕过温和关闭——合理新增） |
| **S5**（#53011333，r5） | 新发现（非本批引入）：代理页空态卡「启动内核」按钮无形态门控，内核运行中无分组形态显示「启动内核」与运行态自相矛盾（BOSS 真机截图抓出） | **成立**（协调席核实：按钮 `MainWindow.axaml:616-622` 无 IsVisible 门控、两形态共用一卡（:607 绑 `HasEmptyStateHint`）；WPF 参考轨 `MainWindow.xaml:632-640` 纯文本无按钮属实；blame 三引入 commit `f2aef619`/`6249d834`/`51e60d47` 均 ∈ v1.3.0 tag；批 A~F 全量 diff 未触碰空态卡） | **修法裁定入 §2.7**（VM 补 `ShowCoreGuideStart` 计算属性＋`RaiseEmptyState` 同发通知＋按钮补 `IsVisible` 绑定；**不删按钮**——FR-P25 有意增强）→ 派小T 补修（批 G）＋小Y 验证（L2＋L3） |

### 阶段交付抽验结论（协调席读码，§8 点名项）

| 项 | 结论 | 证据 |
|---|---|---|
| **V1④** | **真** | `AppHost.cs` `StartMemoryStream`(:1165) 真 Start 第四条流（`MihomoEndpoint.Memory()` :1169），回调 `MemoryStreamWire.HandleMemoryPayload`→`Dispatcher.UIThread.Post`→`_proxyPage` getter 晚绑定＋`SetStatusMisc`；在 `SetupProxyPage` 内 `StartTrafficStream()` 后调用(:1145) |
| **V2④** | **真** | `Initialize()` 内 `:177 ProcessLogWire.WireProcessLogForwarding` 在 `:162 OnTermination` 订阅后、`:224 StartCoreAtStartupAsync()` **之前**（先于内核启动 ✓）；getter 晚绑定 `_logsPage`（接线点未装配、消费时已就绪，对齐 WPF PostUi） |
| **V4b** | **真** | `SystemProxyCleanupTests.cs` 166 行 `TheoryData<string>` 10 例（六要素全组合＋`settings_unreadable`＋localhost 大小写＋尾随空格逐字＋null 字段）；**clean 用例断言三值**（开关翻 0／Server 保留／Override 保留 :150-153），**untouched 断言 `Assert.Equal(before, after)` 整对象逐字**(:158) |
| **V11** | **真** | 构建对象＝`windows/src/ClashBarX.App/ClashBarX.App.csproj`（**非 sln**）；0 error、3 warning 全 NU1701（BOSS IL3HUY 知情接受） |
| **边界** | **真** | 18 文件全在 `windows-avalonia/**`＋`windows/src/ClashBarX.Core/**`＋`windows/tests/ClashBarX.Core.Tests/**`（active，非冻结五路径）；macOS `Sources/`/`Tests/`/`Scripts` 零触碰 |
| **零压制** | **真** | 全 diff grep NoWarn/SuppressMessage/.editorconfig/ruleset **零命中**；丢弃式 `_ =` 新增零命中 |
| **三 CLI 先于守卫** | **真** | `Program.cs` :22/:28/:34 三 CLI 分支均在 `SingleInstanceGuard.TryAcquire()`(:42) 之前（§6.11） |
| **用例数** | 以 CI 实跑为准 | 小T 本机口径 Core **543**（539＋4）＋Avalonia **318**（276＋42）；静态数 Theory 展开不可靠（TheoryData 多行），**以合入后 GitHub CI 实跑 `Passed:` 终核**（V7） |

### 批 F 补修验收（协调席抽验，2026-12-18——S1/S2 修法逐条对稿核，回执 #53011472）

| 项 | 结论 | 证据（协调席读码/diff） |
|---|---|---|
| **S1 修法** | **过** | `2972cc8`：`SyncLogLevel` 补发 `PropertyChanged(nameof(SelectedLogLevelOption))` 镜像双通知、不发 `LogLevelChanged` 不回环；既有精确通知列表断言扩为 `[LogLevel, SelectedLogLevelOption]`（只紧不松）＋新例「SyncLogLevel后SelectedLogLevelOption通知到达_选择器绑定可重读」 |
| **S2 修法** | **过** | `c55dfcb`：`RequestShutdown` 改调 internal static 接缝 `ShutdownViaEventPath`→`desktop.TryShutdown()`（D9 同型可测提取；不新造第二条退出路径、`_allowExit` 不变、处理器不设 Cancel）；`RequestExit` 注释同步 |
| **S2 新单测** | **过** | `ShutdownEventPathTests` 三例（真实 `ClassicDesktopStyleApplicationLifetime`）：走接缝事件触发一次（回退 `Shutdown()` 即挂＝**反转守卫**）／强制 Shutdown 不触发（根因语义对照）／无窗无取消返回 true 且 Exit 可达 |
| **真机补验** | **过（V4⑥ 另行）** | V3-L3 选择器跟随＋内核 log-level=debug 实证／V4② `--exit` 1052ms 退、ProxyEnable 1→0、Server/Override 逐字保留、mihomo 全退、直连 200／V4⑦ 含 Dispose 全程 1.05s（10s 预算内，原 2.6s 链断口径作废重测）；**V4⑥ 待小Y 补验**（须 BOSS 同意开代理窗口，三出口同链已由 V4② 同链实证＋L1 覆盖） |
| **反转探针** | **过** | 突变接缝 `TryShutdown→Shutdown` 挂 1 例→还原复绿→还原 diff 仅意图行（回执附 s2-probe-* 三件证据） |
| **TEMP-DIAG 还原** | **过** | 协调席独立 grep 分支全树：产品/测试代码 **0 命中**（唯一命中＝本稿记档文字，属预期）；工作树全净 |
| **批 F 边界** | **过** | `4e4bfbd..c55dfcb` 仅 5 文件：`windows-avalonia/**`×4（MainWindow.axaml.cs／LogsPageViewModel／两测试）＋`CHANGELOG.md`（r4 待办 4 明示授权）；冻结五路径与 macOS 零触碰 |
| **零压制** | **过** | 批 F diff grep NoWarn/SuppressMessage/ruleset/.editorconfig/丢弃式 `_ =` 全 **0** |
| **用例数** | **增量一致** | 批 F ＋4 Fact（方法数＝用例数，无 Theory 展开）；总量＝小T 本机实跑 Core **543**（不变，批 F 零 Core 改动）＋Avalonia **322**（318＋4）；**GitHub CI 按 BOSS 2026-12-18 口令不追**，V7 终核＝施工席本机 CI 同口径双套件实跑（Release 0warn 含 AOT 分析器）记档 |
| **CHANGELOG** | **过** | Unreleased 🐞 三条（五件漏接线／主动退出泄漏代理 v1.3.0 既有／已知限制明示接受），§14 待办 4 与 §10.6 措辞照办不声称彻底根治；docs 解析器实跑 7 releases 通过 |

**合入记录**：批 A~F 七笔（`7fb2537`→`c55dfcb`，变基基线 e7f0187）`--no-ff` 合入 integration＝
**merge `45c67cf`**（22 文件＋1403/−14；冻结轨零触碰，`windows/` 下唯一路径＝`windows/tests/ClashBarX.Core.Tests` 新测试，active 面）。
**V4⑥ 与 V7 未决项不阻塞合入**（V4⑥ 三出口同链已有 V4② 同链实证＋L1 覆盖，真机「不缺席只延后」；
V7 以施工席本机双套件实跑为终核口径记档）。

### 待办（合入后，验证席＝小Y，BOSS 口令 #53011575）

1. **S5 补修（批 G，小T 施工）**：按 §2.7 修法（`ShowCoreGuideStart` 门控＋`RaiseEmptyState` 同发通知＋
   按钮 `IsVisible` 绑定）＋L2 两形态断言；新分支基线＝合入后 integration HEAD，边界仅 `windows-avalonia/**`，
   推 gitee（origin 照口令不推）、回执发本件；
2. **V4⑥ 真机补验（小Y）**：托盘右键「退出」→核 ProxyEnable 1→0＋Server/Override 逐字保留；
   **开系统代理前必须先获 BOSS 明确同意**（内网＋直连模式 mihomo 接管代理断 BOSS 整机公网，2026-12-18 小T
   实证事故）；验完走 `--exit` 温和链清场并核 ProxyEnable=0＋mihomo 全退，**勿 taskkill 收尾**；
3. **S5 验证（小Y）**：L3 两形态目检（停核→按钮显示；开核直连无分组→按钮隐藏）＋批 G L2 复跑；
4. **合入后回归抽验（小Y）**：隔离包 `windows-avalonia/dist/ClashBarX-1.3.1-wiringtest-setup.exe`
   （SHA256 `FF2959…ADD98F`，含批 F）静默装隔离目录（`/DIR`＋`/MERGETASKS=!desktopicon`）＋
   `CLASHBARX_DATA_ROOT` 独立数据根（`.wiring-evidence/l3/root-a`，AutoEnableSystemProxyOnLaunch=false），
   V3-L3/V4② 抽验不回归；现成脚本 `s1s2-v4-exit.ps1`／`s1s2-relaunch-show.ps1`；
5. S5 批 G 回执后：协调席复验 → `--no-ff` 合入 → V4⑥＋S5 验收收口 → **v1.3.1 发版闸门呈 BOSS**。
   小Y 补验证据另存自目录、回执发本件；冻结五路径与 macOS 零触碰、零压制纪律照旧。
   → **已完成（r6）**：批 G 合入 `7a77df6`（CHANGELOG 补条目 `2bbbe41`）；小Y 三项验证全过；收口见下节。

**纪律评价：小T 严格执行「有异议先呈报、不自行改方案」——两处呈报都是真问题，其一（S2）把稿的缺陷边界
定性错了抓了出来（该缺陷 v1.3.0 起就在发货，历轮真机清场方式掩盖了它）。呈报-核实-回写-补修闭环执行到位。
r5 追记：批 F 按 r4 修法逐条施工（探针/边界/措辞全照办）；S5 呈报是第三次「不自行改方案」纪律执行到位。
验证席换手后责任矩阵：**施工＝小T、验证＝小Y、终核与合入＝协调席**。r6 追记：小Y 三件环境偏差全部先记档
后施工（不静默替代）、机器复原「如初」原则执行到位（注册表回写原值＋正式实例拉回＋零残留）——
验证席纪律同样执行到位。**

### 终核收口记档（r6，2026-12-18 傍晚，协调席）

**三项验证终核全过**（不采信自述，逐项交叉核）：
- 任务① V3-L3＋V4② 不回归（回执 #53018673）：UIA 真实点击路径改 warning→debug、内核 GET /configs
  落地、日志页 ComboBox=[debug]；`--exit` 退出链 376ms、注册表前后 JSON 逐字比对（ProxyEnable 1→0、
  Server/Override 保留）、直连恢复 204；附带托盘 tooltip「内存 27.2MB」段＝批 B memory 流合入态真机活。
- 任务② V4⑥ 托盘退出 PASS（#53018675）：真实托盘右键「退出」路径、退出链 2599ms（10s 预算内）、
  注册表同口径；记档的「退出记忆自动恢复」行为与源码机制**逐字对上**——`SystemProxyLaunchRestore.
  ShouldPendRestore(autoEnableOnLaunch, quitStateWasEnabled)`（Core `SystemProxyLaunchRestore.cs:6-8`）＋
  `NoteCoreBootstrapCompleted→ApplyRestore`（`AppHost.cs:1505`），协调席本机读码核。
- 任务③ S5 L2 3/3＋L3 两形态（#53018676）：形态A 停核→「启动内核」按钮显示；形态B 开核＋直连无分组→
  no_groups 文案在、全窗启动按钮零存在——**与源码两处门控核成立**：批 G guide 按钮
  `IsVisible="{Binding ShowCoreGuideStart}"`＋页头既有 `StartCoreButton.IsVisible = !running`
  （`MainWindow.axaml.cs:321`）。
- **验证基座自证**：版本串 `1.3.1-vfy.2bbbe41+2bbbe41a208ea0f7a2985541a7cbfccd48b2cc36` 与
  integration@2bbbe41 sha **逐字匹配**（协调席本机 rev-parse 对核）；独立 worktree 干净检出、主仓零触碰。

**三件环境偏差裁定＝全部接受**：
1. wiringtest 包/s1s2 脚本不在验证机（小T 机器路径）→ 2bbbe41 源码构建——任务书两可口径之一，且比
   不含批 G 的 wiringtest 包覆盖更全；
2. 空闲内存 3.03GB 低于 ilc AOT 阈值→框架依赖 Release——被验面＝行为/退出链/UIA 断言，与编译形态无关；
   AOT 编译面由批 G `IsAotCompatible` 构建 0warn 承担（施工席），**分工口径成立**；
3. 自研 UIA＋Win32 工装替代 s1s2 脚本——工装是手段非判据（注册表前后值/AX dump/退出耗时/直连恢复
   判据全部落地），含溢出区 `Shell_NotifyIconGetRect` 真实路径处理。

**V7 用例数终核**：按 §14 既定口径由批 G 回执承担＝Core **543**（不变）＋Avalonia **325**（322＋3）
双套件 Release 全绿＋IsAotCompatible 0warn（施工席本机实跑记档；GitHub CI 照 BOSS 口令不追）。

**本件状态＝全部完成**：漏接线全族 5 件＋S1/S2＋S5 代码链与验证链双闭环，CHANGELOG Unreleased 条目齐
（含 §10.6 已知限制明示接受）。**v1.3.1 发版闸门就绪，待 BOSS 发版令**（里程碑届时再建、due_on 归 BOSS；
随发版关件清单＝IL3QGX 主件＋IL3QKV/IL3QKX/IL3QKY/IL3QH3 同族四件）。
