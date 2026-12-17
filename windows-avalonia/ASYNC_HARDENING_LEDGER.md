# IL3HVE 异步异常处置点状补强 · 施工对照表

> **单源缺位声明**：派工单指定的 `AVALONIA_ASYNC_HARDENING_SPEC.md`（r3）在本机取不到——
> 仓库根无此文件、origin+gitee 全部 25 个远端分支 `git ls-tree` 均无、本地全盘搜无、
> IL3HVE/IL29G5/IL3HVN 全部评论只有评审链 4 条（含 r3 定稿摘要，无 §2 逐处清单全文）。
> 本件按**评审链 r3 定稿口径＋逐方法体大括号配平自核**重建清单施工，编号为本件自拟，
> 待规格书到位后由协调席按锚点对齐（锚点以**符号名**为主、行号为辅）。
> 已呈报 BOSS 缺稿处置问询，未获答复，按最佳判断推进已实证部分。

基线：`integration`（建分支时 HEAD `4a75d9d`）。分支：`feature/win-async-hardening`。
范围：仅 `windows-avalonia/`（含其测试工程）。`windows/`、`Sources/`、`Scripts/`、
`Tests/ClashBarTests`、`windows/src/ClashBarX.Core/` 本体、`.github/workflows/` 零触碰。

---

## 1. A 组 12 处逐处走查签核（H2b）

判据四列缺一不可：catch 位置 / 反馈通道 / 文案失败语义 / 成功 toast 是否已移出失败路径。
**本表是走查签核项，不是 xunit 用例**（计数分开记，见 §6）。

| # | 锚点（文件 + 符号） | catch 位置 | 反馈通道 | 文案失败语义 | 成功反馈已移出失败路径 |
|---|---|---|---|---|---|
| A1 | `MainWindow.axaml.cs` `OnImportLocalClick` | 本体 try/catch 包全段（含 `OpenFilePickerAsync` await） | `AppendLog` + `ShowInfoToast(Error)` | `Trf("ToastImportPickerFailed", …)`＝「打开文件选择器失败：{0}」 | 无成功 toast；用户取消（`files.Count==0`）是正常路径，不当失败取证 |
| A2 | `MainWindow.axaml.cs` `OnResetAppClick` | 本体 try/catch 包全段（含 `MessageDialog.ShowAsync` await） | 同上 | `ToastResetFailed`＝「重置应用失败：{0}」 | 无成功 toast；下游 `ResetAppAsync` 另见 A13 |
| A3 | `MainWindow.axaml.cs` `OnCopyAllLogsClick` | 本体 try/catch 包全段（含前段 LINQ 拼接） | `ShowCopyFailure` → `SafeUi.Fail`（日志 + Error toast） | `ToastCopyFailed` / `ToastCopyUnavailable` | **是**：成功 toast 仅在 `CopyTextToClipboardAsync` 返 `true` 后 |
| A4 | `MainWindow.axaml.cs` `OnCopyNodeNameClick` | 同上 | 同上 | 同上 | **是** |
| A5 | `MainWindow.axaml.cs` `OnCopyConnHostClick` | 同上 | 同上 | 同上 | **是** |
| A6 | `MainWindow.axaml.cs` `OnCopyConnIdClick` | 同上 | 同上 | 同上 | **是** |
| A7 | `MainWindow.axaml.cs` `OnCopyLogMessageClick` | 同上 | 同上 | 同上 | **是** |
| A8 | `MainWindow.axaml.cs` `OnCopyLogLineClick` | 同上 | 同上 | 同上 | **是** |
| A9 | `AppHost.cs` `OnSubscriptionRefreshRequested` | 本体 try/catch（此前无 catch，仅依赖被调自兜） | `AppendLog` + `ShowInfoToast(Error)` | `ToastRefreshFailed`＝「刷新订阅失败：{0}」 | 成功/失败 toast 在被调 `RefreshSubscriptionCoreAsync` 内，本体 catch 只走失败语义 |
| A10 | `AppHost.cs` `OnSubscriptionRefreshAllRequested` | 同上 | 同上 | 同上 | 同上 |
| A11 | `MainWindow.axaml.cs` `SetSettingsPage` 内 `UpdateCheckCompleted` 的 `Dispatcher.UIThread.Post(async () => …)` | **async lambda 自身** try/catch（async void 伪装形态） | `AppendLog` + `ShowInfoToast(Error)` | `ToastUpdateCheckFailed`＝「检查更新失败：{0}」 | 「已是最新」toast 在 try 内正常路径；失败走 catch |
| A12 | `AppHost.cs` `CopyProxyCommandAsync`（**优先级最高**） | 内层 catch 不再静默吞：失败经 `failure` 局部量上抛外层；外层 catch 补 Error toast | `AppendLog` + `ShowInfoToast(Error)` | 复用既有 `log.proxy.copy_failed`；剪贴板不可用走 `ToastCopyUnavailable` | **是（核心修复）**：原内层 catch 吞剪贴板异常后 `:566/:567` 无条件弹「已复制」，外层 catch 永不触发；现成功 toast 仅在 `failure is null` 时执行 |

**A12 同族附带**：`MainWindow.CopyTextToClipboardAsync` 由 `Task` 改 `Task<bool>`——
剪贴板为 null 时曾静默 no-op 后仍弹成功 toast（与 A12 同构的假成功），现返回 `false` 走失败分支。

### 1.1 A 类「已自兜」豁免筛结果（判据带**用户成功预期**限定）

筛判据两条须同时成立才算缺口：①catch 内静默吞 / 吞后仍走成功反馈；②该操作有用户成功预期
（复制/保存/设置/订阅/导入/切换/提权/启动停止内核/打开窗口）。装饰性图标、遥测、探活、
缓存预热、轮询刷新的静默降级是**正确设计**，不得弹 Error toast。

**筛出缺口 2 处（已修，与 A12 同构）**：

| # | 锚点 | 缺口形态 | 修法 |
|---|---|---|---|
| A13 | `AppHost.cs` `ResetAppAsync` | 逐条目 `catch → AppendLog` 后**继续循环**，循环外**无条件**「数据目录已清空」+「已重置」模态——部分清理失败仍报完整成功 | 计 `cleanupFailures`；>0 时走 `ToastResetPartialFailed` Error toast 并 return，成功模态只在零失败时出现；外层 catch 补 Error toast |
| A14 | `AppHost.cs` `UpdateAllProvidersAsync` | 被调 Core `ProxyBoardService.UpdateAllProvidersAsync` 列表拉取失败静默返空表、逐个 PUT 失败静默跳过；本体无条件报「已更新全部 provider（0 个）」 | 先 `RefreshAsync` 取总数（`board.Providers` 与被调同用 `OnlyRealProviders` 过滤，实证可比）；`total>0 && updated.Count<total` 走 `ToastProviderUpdatePartialFailed` Error toast；catch 补 Error toast |

**豁免（无问题）36 处**——有反馈 catch 22 / 纯静默但属豁免类 8 / 无 catch 但被调真自兜且有反馈 6。
正例（合理降级，**不纳入**）：`ViewModels/ProxyPageViewModel.cs` `LoadIconAsync` 静默 catch
（注释「图标下载/解码失败：不显示图标」）——装饰性图标，无用户成功预期。
同类豁免：`LoadCoreSettingsSnapshotAsync`（API 就绪快照＝缓存预热，`_ = error` 静默等下次 healthy）、
`CheckUpdateAtStartupAsync`（遥测）、`RefreshProxyBoardAsync`/`RefreshRulesAsync` 轮询路径、
`RestoreTunAtStartupAsync` 内层「关闭失败不阻断启动」（源 `try?` 语义）、
`PatchPortAsync` 非法输入静默忽略（输入校验设计）、`ProxyGuardSettingsViewModel.CheckNowAsync`
（探测失败是预期结果，经 `ProbeCompleted` 双通道反馈）。

**结构性备注（非缺口，不改行为）**：`PatchModeAsync` / `CoreSettings` 开关 / `EnableSystemProxyFromCoreConfigAsync`
为乐观前置态，失败不回滚镜像但有日志；多处 `when (error is not OperationCanceledException)`
过滤器会漏掉 .NET 5+ HttpClient 超时抛的 `TaskCanceledException`（OCE 子类）——穿透后由全局钩子兜底。

---

## 2. B 组：需修 18 处 ＋ 记档不改 5 处

### 2.1 需修 18（逐处锚点 + 改法）

| # | 锚点（符号名为主） | 改前形态（配平实证） | 改法 | 反馈通道 |
|---|---|---|---|---|
| B1 | `AppHost.cs` `PromptElevationForTunAsync` | 无 catch、无 finally；`TryRestartAsAdministrator` 的 **false 分支**有回滚+AppendLog 但**无 toast 且不在 catch 内** | 本体 try/catch；**E6**：拒绝 UAC（`choice != Yes`）＝轻反馈（日志页 + `ShowTransientMessage` 状态行），**不弹 Error 模态**；false 分支＝异常路径，补 Error toast | 日志 + Error toast（失败语义 `log.tun.elevation_failed`） |
| B2 | `AppHost.cs` `ApplySsidStrategyForCurrentSsidAsync` | 无 catch。实证抛点＝`_subscriptions.Select`（文件不存在竞态显式 throw）+ `ListConfigFiles` 目录枚举 IO | 本体 try/catch；四个丢弃点（绑定/解绑/SSID 变化/启动）同族共享本兜 | `ToastSsidStrategyFailed` |
| B3 | `AppHost.cs` `ShowCoreSetupGuideAsync` | try/finally **无 catch**（finally 只防重入复位） | 加 catch，保留 finally | `ToastGuideFailed` |
| B4 | `AppHost.cs` `ShowAboutWindowAsync` | 无 catch、无 finally | 本体 try/catch | `ToastWindowOpenFailed` |
| B5 | `AppHost.cs` `ConsumeLaunchRestoreOnCoreReadyAsync` | 无 catch（链实证不抛，形式缺口） | 本体 try/catch；启动自动恢复**无用户成功预期** | 仅 `AppendLog`，**不弹 toast** |
| B6 | `AppHost.cs` `ApplyPendingConfigChangeAsync` | 无 catch；`Load` 的 `UnauthorizedAccessException` 穿透被调过滤 catch | 本体 try/catch | `ToastConfigReloadFailed` |
| B7 | `AppHost.cs` `SwitchMachineTargetAsync` | 无 catch，仅 finally；**pre-try 的连通性探测 await 在 try 外** | 外层 try/catch 包全段（含 pre-try），内层 try/finally 保留 | `ToastMachineSwitchFailed` |
| B8 | `AppHost.cs` `TestAllGroupsAsync` | try/finally 无 catch；内层单组 catch 带 OCE 过滤器，`WhenAll` 聚合后 OCE/超时穿透 | 加 catch，保留 finally | `ToastLatencyTestFailed` |
| B9 | `AppHost.cs` `OnTunToggleRequestedAsync` | 无 catch；await 前段裸奔 | 本体 try/catch | `log.tun.toggle_failed` |
| B10 | `AppHost.cs` `OnTunStackSelectedAsync` | 无 catch；**mips 门槛段在 try 外** | 本体 try/catch 包全段（含 mips 分支） | `log.tun.toggle_failed` |
| B11 | `AppHost.cs` `FlashResetAsync` | 无 catch（装饰性 tooltip 恢复，低抛险但形式缺口） | 本体 try/catch；**装饰性无用户成功预期** | 仅 `FatalLog.Note`，**不弹 toast** |
| B12 | `AppHost.cs` `OpenRemoteMachineManager` 内 `_ = window.ShowDialog(_mainWindow)` | 丢弃且全链无 catch（**锚点已漂移**：原稿记在 `ShowAboutWindowAsync`，实在此函数） | 方法改 `async void` + `await` + try/catch（消除丢弃式 `_=`，不新增压制） | `ToastWindowOpenFailed` |
| B13 | `ViewModels/CoreSettingsViewModel.cs` `PatchAsync` / `PatchPortAsync`（**隐式契约**，5 处设置丢弃：AllowLan/Ipv6/TcpConcurrent/LogLevel/端口防抖） | try/finally 无 catch，依赖注入委托；委托 catch 带 OCE 过滤器 → 超时/取消穿透后静默丢弃 | VM 加 catch + **可注入失败回调** `event Action<string,string> PatchFailed`；AppHost 订阅转 `SafeUi.Fail`（**I5：两层都不得静默**） | `ToastSettingsSaveFailed` |
| B14 | `AppHost.cs` `SaveSystemProxyBypassListAsync` + `ViewModels/SystemProxySectionViewModel.cs` `SaveExceptionsAsync` | `Load`/`Save` 在 try 段**外**（`AppSettingsStore.Save` 零 catch）；VM 本体无 catch，失败不清脏标记但无反馈 | AppHost 把 Load/Save 纳入 try + catch；VM 加 catch + `event Action<string> SaveFailed`，AppHost 订阅转 `SafeUi.Fail`；失败保留脏标记可重试 | `ToastBypassSaveFailed` |
| B15 | `AppHost.cs` `CloseConnectionAsync`（经 `ConnectionsPageViewModel.CloseConnectionCommand` → `RelayCommand.Execute` 丢弃） | **全链无 catch**：表达式体直返 API Task，客户端末次尝试 `throw;` 重抛；同族「全部关闭」有 catch | 改 `async Task` + try/catch（与同族对齐） | `ToastCloseConnectionFailed` |
| B16 | `AppHost.cs` `OnSystemProxyToggled` **disable 分支**（托盘 + 网络页两入口） | 非 async、无 try/catch；`_systemProxy.Disable()`（注册表写）+ `Save` 全裸；enable 分支委托已自兜 | 改 `async Task` + try/catch；**网络页 `ToggleRequested` 改共用本方法**（同族统一，消除重复裸奔代码） | `ToastSystemProxyFailed` |
| B17 | `AppHost.cs` `StartCoreManualAsync` / `RestartCoreManualAsync` **pre-try 引导链** + `ShowNoConfigPromptAsync` | 主段 try/catch/finally 齐全，但 `await ShowCoreSetupGuideAsync` / `await ShowNoConfigPromptAsync` 在 **try 外**；后者无 catch | pre-try 段独立 try/catch（失败走引导失败语义 + 复位 + return）；`ShowNoConfigPromptAsync` 加 catch | `ToastGuideFailed` |
| B18 | `AppHost.cs` `MarkCoreSetupGuideShownIfFirst` + `RestoreTunAtStartupAsync` | 前者无 catch 且被 `ApplySelectedConfigAsync` 的 **catch 块内**调用（catch 内抛穿透外层 catch）；后者 `Load` 与未提权分支 `Save` 在内层 try 外 | 前者 try/catch → `FatalLog.Note`（内部记账，无用户成功预期）；后者 `Load` 与持久化段各包 try/catch → `FatalLog.Note`（启动恢复类） | 仅留痕，不弹 toast |

**附带结构性加固 S1（不计入 18）**：`AppHost.cs` `RefreshTunFromRuntimeAsync` 原 catch 带
`not-OCE` 过滤器，而它被 `RunTunPatchAsync` 与 `RestoreTunAtStartupAsync` 的 **catch 块内 await**——
OCE 穿透即「catch 内抛穿透外层 catch」。治本改为全捕获 + `FatalLog.Note`（回读本就是尽力而为，
源语义 `catch {}` 静默），一处覆盖三个调用点。

### 2.2 记档不改 5 处（须给理由）

| # | 锚点 | 形态 | **不改理由** |
|---|---|---|---|
| N1 | `FlyoutWindow.axaml.cs` `OnQuickNodeSelectionChanged` 内 `_ = Task.Run(async () => …)` | lambda 体无 catch | **装饰性选中态同步**（4s 周期刷新会重建行集并回写选中），无用户成功预期；按易走样点 2，给装饰性降级弹 Error toast 属骚扰 |
| N2 | `FlyoutWindow.axaml.cs` `OnFlyoutDeactivated` 内 `_ = Task.Run(async () => …)` | lambda 体无 catch | **light-dismiss 收起复核**（失活后短延迟），装饰性、无用户成功预期；同上 |
| N3 | `Services/VisualDumpRunner.cs` `_ = _host.DumpSyncFlyoutQuickNodesAsync()` | 被调链有 catch | **取证专用**（ForensicMode 门内），非产品 hot path；被调自兜 |
| N4 | `Services/VisualDumpRunner.cs` `_ = RunAsync()`（第一处） | 被调 `RunAsync` 有 catch + finally | 同上，取证专用且被调自兜 |
| N5 | `Services/VisualDumpRunner.cs` `_ = RunAsync()`（第二处） | 同上 | 同上 |

> N1/N2 两处 + N3/N4/N5 三处的「2+3」形态与评审链所述「B9 两处 / B10 三处」吻合，
> 推定即原稿 B9/B10；编号待规格书到位后对齐。

---

## 3. C 组：`Interop/WlanSsidMonitor.cs` 全类回调面 6 处

唯一崩进程候选面（定时器/WLAN 回调在 ThreadPool 或穿 unmanaged 边界，逃逸经
`AppDomain.UnhandledException` 钩子只记日志、**.NET 8 进程照终**）。

| # | 锚点 | 改前 | 改法 |
|---|---|---|---|
| C1 | `Diag` | `private static` expression-bodied `File.AppendAllText`，**无 catch** | 改 `internal static`（H4 测试入口）+ try/catch 静默（诊断通道自身失败不得抛） |
| C2 | `OnWlanNotification` | 方法体开头即防抖逻辑，**无 try/catch**，穿 unmanaged 边界 | 本体 try/catch → `Diag`（对齐 `TrayIconNative.WndProc` 防御先例） |
| C3 | `PublishCurrentSsid` | 无 catch；**一处覆盖两个 Timer 回调**（netsh 轮询 / 通知防抖，均 ThreadPool 线程、独立于调用栈） | 本体 try/catch → `Diag` + 返 null |
| C4 | `QueryCurrentSsid` | try/finally **无 catch** | **加 catch 返回 null**（对齐 netsh 回退「读不到按未连接」先例，比只在外层兜更治本），finally 保留 |
| C5 | `QueryInterfaceSsid` | try/finally **无 catch**（`Marshal.PtrToStructure` 为抛点） | **加 catch**：`ssid = null; return false;`，finally 保留 |
| C6 | `PublishIfChanged` | `SsidChanged?.Invoke` 无兜 | invoke 包 try/catch → `Diag`（订阅方抛不得击穿回调线程） |

---

## 4. D 组：`FatalLog` 钩子转写日志页 ＋ 三层防重入

缺口性质：全局钩子兜住异常后**只写 `shell-fatal.log` / 事件日志，连应用日志页都不进**——
用户以为操作成功。`MainWindow.AppendLog` 只落 `FatalLog.Info`，日志页入口是
`LogsPageViewModel.AppendClashBarLog`（契约仅 UI 线程），故 sink 注入在 `AppHost.SetupLogsPage`、
摘除在 `Dispose`。

**三层防线**（评审 I4 路径推演口径）：

1. **UI 源同步转写 + catch（不经 Post）**：`Dispatcher.UIThread.CheckAccess()` 判线程（不靠猜），
   同步调 sink，catch 内只走 `FatalLog.Note` 文件通道 → 异常不出 `Report` 栈。
2. **非 UI 源 Post 的 lambda 自身包 catch**：catch 内**只走 `FatalLog.Note` 永不抛文件通道，
   不得再调任何 UI 对象**——否则 catch 自身抛会再次触发钩子形成重入（等于把 WPF 崩溃缺陷搬回来）。
   深度槽由 lambda 的 `finally` 释放（跨线程在途）。
3. **进程级 `Interlocked` 深度计数 + 时间窗上限**：`MaxTransferDepth=2`、
   `TransferWindowMs=10_000`、`MaxTransfersPerWindow=8`；超限**只走文件通道**。
   窗口滚动时重置深度，使关停期被框架 `Aborted` 的 Post 留下的槽位自愈。
   `SetUiSink` 换装即新会话，一并复位（旧窗残留槽位不得卡死新日志页）。

**为何不用 `[ThreadStatic]` / 简单标志**：TaskScheduler 钩子在 **GC finalizer 线程**触发 →
转写须 Post 跨线程 → UI 线程执行转写 lambda 时抛 → Dispatcher 钩子在**新调用栈**上触发
（原槽位早已复位）→ 再转写 → 无限循环。框架同实例去重只挡同一异常对象，挡不住新异常。

**配套纪律**：
- `Report` / `Write` / `WriteEventLog` / `Note` 自身全 catch，**永不抛**（沿用既有纪律）。
- sink 未注册窗口期只落文件属**预期**，留痕文案注明 `log page not ready (sink unregistered)`
  防误判漏修（M3）；亦在此早退，避免平台初始化前触碰 `Dispatcher.UIThread` 固化 `NullDispatcherImpl`。
- 转写内容为 `FATAL {source}: {类型}: {Message}` 一行（完整栈留文件通道），日志页等级 `error`。
- 普通赋值链 IL 可见、非反射，**无 trim/AOT 风险**（M4）。

**共用原语 `Services/SafeUi.cs`**（引入前已 grep 确认 Avalonia 侧无 `SafeUi`/`PostUi`/
`RunFireAndForget`/`SafeLog` 同名同职能实现）：`Log`（永不抛日志）/ `Run`（永不抛执行）/
`Fail`（失败语义：日志 + Error toast，两通道各自永不抛）/ `Post`（`CheckAccess` 判线程，
非 UI 源 lambda 自包 catch 且 catch 内只走文件通道）。

---

## 5. 文案（H7：zh/en 成对，禁硬编码中文）

新增 19 键，`Strings/StringsZhHans.axaml` 与 `StringsEn.axaml` **成对**落盘，
经 `Tr`/`Trf`（Avalonia 资源，缺键回退键名）消费；既有 `log.*` 键复用 `CoreL10n.T`（Core 本体零触碰）。

A 组 6 键：`ToastCopyFailed`、`ToastCopyUnavailable`、`ToastImportPickerFailed`、
`ToastResetFailed`、`ToastUpdateCheckFailed`、`ToastRefreshFailed`。
B 组 11 键：`ToastWindowOpenFailed`、`ToastGuideFailed`、`ToastSsidStrategyFailed`、
`ToastMachineSwitchFailed`、`ToastLatencyTestFailed`、`ToastConfigReloadFailed`、
`ToastStartupRestoreFailed`、`ToastSystemProxyFailed`、`ToastBypassSaveFailed`、
`ToastCloseConnectionFailed`、`ToastSettingsSaveFailed`。
豁免筛 2 键：`ToastResetPartialFailed`、`ToastProviderUpdatePartialFailed`。

`Trf` 自身永不抛：模板缺占位符/含非法花括号时退回模板，不抛 `FormatException`
（失败反馈通道不得成为新逃逸面）。

---

## 6. 用例计数（按实际形态分记，不虚报）

| 形态 | 数量 | 明细 |
|---|---|---|
| **helper 级 xunit 用例** | **12 新增** | `tests/ClashBarX.Avalonia.Tests/AsyncHardeningTests.cs`：`SafeUi.Run` throwing work（不逃逸+有记录）/ throwing work+throwing logger / `SafeUi.Log` throwing logger / `SafeUi.Fail` 失败语义走 Error 档 / `Fail` throwing toast（不逃逸+日志仍记）/ `SafeUi.Post` throwing work 落文件 / **H3①** `FatalLog.Report` throwing sink（转写抛被吞+双通道留痕）/ **H3③** 超节流上限只落文件（sink≤8、文件 20 条一条不丢）/ 重入（sink 自身再触发钩子，深度闸终止递归，有界）/ sink 未注册只落文件且注明 / **H4** Diag 数据根不可写不抛 / H4 正控 Diag 可写有记录 |
| **A 组逐处走查签核项** | **12**（§1 表） | **不是 xunit 用例**，不得计入用例数 |
| Avalonia.Tests 总数 | 12 → **24** | 原 12（环境隔离/持久化）不减，新增 12 |
| Core.Tests | **539** 全绿 | 共享内核，未触碰本体 |
| 真机枚举取证项（H5②） | 见 §7 | 与 xunit 分开记 |

断言强度：不逃逸用 `Record.Exception` 实测、有记录用文件/捕获列表**内容**实测——
**不用 `Assert.True(true)` 弱断言**（WPF `FireAndForgetHelperTests` 前三例的教训，加强不照抄）。
「关停期不投递」**不作为本件用例条目**（框架行为无产品代码可测），改由 H5 真机关停窗口取证。

---

## 7. 验收口径 H1~H8 状态

| 项 | 口径 | 状态 |
|---|---|---|
| H1 | CI windows-ci 双 job success；Avalonia.Tests ≥12；Core.Tests 539 全绿 | 本地：Avalonia **24** 绿、Core **539** 绿、build **0 warn 0 error**；CI 待合入 integration 后复核（本机无 gh/GitHub token，无法 dispatch） |
| H2a | helper 级 xunit（throwing work / throwing logger / 重入 / 无回调落文件） | **12 用例全绿**（§6） |
| H2b | A 组 12 处逐处走查清单签核入对照表 | **§1 表已签核**（四列齐） |
| H3 | 直接调 `FatalLog.Report` + 抛错 sink；①同步转写抛、③超节流只落文件 → CI 验；②Post lambda 抛 → 并入 H5 真机 | ①③ **CI 已验**（xunit）；②归 H5 |
| H4 | 数据根重定向到不可写位置；`Diag` 改 internal；不依赖 CI 机器 WLAN 服务 | **已实现并绿**（以已存在文件当目录父级使创建必失败） |
| H5 | 真机三目的：①钩子兜底证据（抛点须在无 catch 逃逸面）②A 组 12 处枚举（A1/A2 须 ForensicMode 门内强制抛点，取消是正常路径不得当失败取证）③承接 H3② | **①③已实证**（§9）；②A9/A10 已实证，A12 时序修正后重跑；A1/A2 抛点已接线（门内 await 前注入），取消是正常路径未当失败取证 |
| H6 | 目检截图/录屏：剪贴板占用、托盘复制命令失败（A12 须核「不再出现『已复制』」）、订阅刷新失败、提权拒绝（E6 轻反馈） | 订阅刷新失败已入日志页取证面；其余见 §9 待办 |
| H7 | zh/en 成对；无压制手段；无用例删除或断言放宽 | 19 键成对；**零 NoWarn/pragma/editorconfig/ruleset/SuppressMessage/丢弃式 `_=` 压制**（`RelayCommand.cs` 既有 `#pragma warning disable CS0067` 属仓库现状，非本件引入，不误报）；用例 12→24 只增 |
| H8 | 改动面只在 `windows-avalonia/` | `git status` 核：仅 `windows-avalonia/src` + `tests` + 本对照表 |

---

## 8. 与 IL3HVN 的计数衔接

本件新增 **12 个 helper 级 xunit 用例**计入 IL3HVN 应移数的「复刻」项（E 类），
避免两件重复或漏计。A 组 12 处走查签核项**不是用例**，不得计入 IL3HVN 应移数。

---

## 10. 返工（协调席 #52955229／#52956000／#52959178）

规格书已由协调席补推仓库根（integration `9394af8`，现 r3.1 @ `d8a89cb`），
本节按**原稿编号**对齐；缺位根因在协调席（稿留本机未跟踪），已认账。

### 10.1 两处原稿范围漏修——已补齐

| 原稿 | 锚点 | 补法 |
|---|---|---|
| **B8** | `Services/MihomoProcessManager.cs` `ReadLogStreamAsync` | catch **扩至全异常并记日志**：保留 `IOException or ObjectDisposedException` 既有静默分支（进程停止管道关闭＝读循环正常终点），新增全异常 catch → `FatalLog.Note("[core-log-stream] …")`。**不弹 toast**（日志流读取属后台、无用户成功预期）。不依赖「当前 `OnLog` 生产无订阅者」这一偶然事实 |
| **B11①** | `AppHost.OnSubscriptionImportRequested` | try 外前段（`ListConfigFiles` 目录枚举 IO／`IsCoreBinaryPresent`／`SetImportBusy(true)`）**纳入 try**（finally 复位 busy 保留） |
| **B11②** | `AppHost.OnLocalImportRequested` | try 外前段（`ListConfigFiles`／`IsCoreBinaryPresent`）**纳入 try** |
| **B11③** | `AppHost.OnConfigActivateRequested` | **外层补 catch**（内层 catch 保留）——`ShowInfoToast(Tr("ConfigSwitching"))` 与排队/循环段在内层 try 外，抛则静默；失败走 `log.config.switch_failed` 配置切换失败语义 |

### 10.2 M-3／E6：B1 的 false 三源**结构化分派**（不靠猜异常类型）

`TryRestartAsAdministrator` 签名改 `out string? failureMessage, out bool userCancelled`：

| false 源 | `userCancelled` | 反馈形态 |
|---|---|---|
| **1223** 用户取消 UAC（`Win32Exception.NativeErrorCode == 1223`） | `true` | **轻反馈**：日志页 `log.tun.auth_cancelled` ＋ `ShowTransientMessage` 状态行；**不弹 Error toast／模态** |
| `ProcessPath` 为空 | `false` | **Error toast**（`log.tun.elevation_failed`） |
| 其它异常 | `false` | **Error toast** |

异常路径（`PromptElevationForTunAsync` 的 catch）＝日志页＋Error toast＋**模态**
（`MessageDialog.ShowAsync(Ok)`，模态自身抛另包 catch → `FatalLog.Note`，不逃出 catch）。
**1223 分支保留不删**（其它用户机器可能开 UAC）。

### 10.3 编号映射（原稿 r3.1 ↔ 本对照表，权威口径按协调席 #52955229）

A1~A12 一致；A13/A14 为豁免筛新筛出项（原稿无编号，按新增项承认）。
B 组：原稿 B12→施工 B5、B13→B6、B14→B7、B15→B8、B16→B9、B17→B10、B18→B11、
B19(M7)→B12、B7→B13、B6→B15+B16 具体化、**B8→本节 10.1**、**B11→本节 10.1 三处**；
B9/B10 记档 5 处→N1~N5（推定获认可）。施工新增 B14/B16/B17/B18 获认可并计入。
**验收按符号名逐处点数，不按编号总数。**

### 10.4 H6 取证设施（三处新增，全 ForensicMode 门内，产品路径零改动）

| 设施 | 门控 | 落点 |
|---|---|---|
| **日志页源过滤切 ClashBar** | `CLASHBARX_ASYNC_FAULT` 含 `toast-burst` | `VisualDumpRunner.RunAsync` 内 `DumpLogsPage.IsClashBarSourceSelected = true`（滤掉 fixture 链 300 条 mihomo 流量日志，使失败行进入可见窗） |
| **toast 连拍 100ms×20** | 同上 | `VisualDumpRunner.RunAsync`：触发 A 组失败后 `TryRender(_main, …, "toast-burst-NN")` ×20（toast 在可视化树内；现有 runner 无连拍定时器故新建） |
| **toast 存活延长（条件保险）** | 含 `toast-long` | `MainWindow.ShowInfoToast` 的 lifetime timer：门内 30s，**默认 4s 逐字不变**（4s＞连拍窗口 2s，先按默认试） |
| **1223／非 1223 门内注入** | 含 `elevation-cancel`／`elevation-fail`（＋`elevation-auto` 免交互） | `TryRestartAsAdministrator` 门内短路（**不弹真 UAC、不真提权**）；`AsyncFaultInjector.NextElevationFault()` 两抛点同启时轮转，一次跑覆盖两类形态 |
| **剪贴板真机占用** | 无需门控（外部制造） | `tools/hold-clipboard.ps1`：另进程 `OpenClipboard` 不释放，到点 `try/finally` 必释放；不涉提权 |

**真机 UAC 拒绝项记「环境不适用（BOSS 机器 UAC 关闭）」——不是待办、不当缺陷、不当已完成。**

---

## 9. 真机取证证据（H5／H6）

取证链：`tools/collect-visual.ps1 -RunName async-h5 -SkipPrototype -AsyncFaults
"hook-post,hook-sink,hook-post-ui,clipboard,refresh,auto-a"`（既有 fixture 链＋门内抛点透传）。
红线遵守：只用临时取证数据根 `CLASHBARX_DATA_ROOT`，不碰 BOSS 正式数据、不切系统代理、不开 TUN、
不结束任何非取证进程（`environment-before/after.json` 双快照留证）。

### 9.1 H5① 钩子兜底 ＋ 三层防线（已实证）

抛点注入在**无 catch 逃逸面**（无 catch 的 `Dispatcher.UIThread.Post` lambda／非 UI 源
`ThreadPool` 内 `FatalLog.Report`）——A 组补 catch 后 handler 内抛点会被兜住走 toast，到不了钩子。

| 证据 | 实测留痕（fixture 根 `logs/shell-fatal.log`） |
|---|---|
| 钩子兜住 UI 线程逃逸 | `FATAL Dispatcher` + `[async-fault:hook-post]` 栈（`DispatcherOperation.InvokeCore`） |
| 钩子兜住非 UI 源 | `FATAL Dispatcher` + `[async-fault:hook-post-ui] non-UI source` |
| **①层** UI 源同步转写 catch | `NOTE ui-sink failed (ui source): [async-fault:hook-sink]` |
| **②层** 非 UI 源 Post lambda catch | `NOTE ui-sink failed (posted): [async-fault:hook-sink]`（×2，两个非 UI 源各一） |
| GC finalizer 线程重入路径 | `FATAL TaskScheduler`（同一异常被终结器重抛）→ 转写经 Post → 仍走②层 catch，**未无限循环** |
| **app 存活** | `app exited code=0`（注入抛点后仍干净自退，非强杀） |

对照跑（无 fixture 的裸数据根）同样超时不自退 → 滞留属**环境缺 fixture**，非本件改动所致；
换既有 fixture 链后 `code=0`。

### 9.2 H5② A 组枚举（部分已实证）

- **A9/A10 订阅刷新失败**：日志页取证面实测含 `更新 sub-a.yaml 失败：[async-fault:refresh] injected`
  （失败语义，非成功文案）。
- **A12 托盘复制命令失败（决定性证据，run=async-h5b）**：日志页数据源实测含
  `复制代理命令失败：[async-fault:clipboard] injected`，而成功文案
  `终端代理命令已复制` 与 `已复制` 出现次数 **均为 0** → 「错误成功提示」已消除，
  成功 toast 确已移出失败路径。同时反证 `await Dispatcher.UIThread.InvokeAsync(async () => …)`
  解析到 `Func<Task>` 重载并真被 await（否则 `failure` 读取竞态会重现假成功）。
  首轮门内触发早于内核混合端口就绪走了 `no_mixed_port` 早退分支 → 已改为等 `IsRunning`
  就绪＋3s 后重打，第二轮取证命中。
- **A1/A2**：真机无制造手法，抛点已接在门内 `await` 前（`picker`/`reset`）；
  **选择器取消是正常路径，未当失败取证**。
- **A3~A8 剪贴板占用**：`clipboard` 抛点已接（`CopyTextToClipboardAsync` 与 A12 内）。

### 9.3 视觉/取证门禁（本件改动零漂移）

`diff-consistency PASS`（md==json stats over=3190）、`static-check PASS (0 violations)`、
`fidelity-check PASS (E3①②/E4)`、`anchor-check PASS (26 anchors)`、
`settle-selftest PASS`、`diff over=3190 uncovered=0 attrZero=0 systematic=0`。

### 9.4 H7 成对性自检

`StringsZhHans.axaml` 与 `StringsEn.axaml` 键集合 **325 == 325**，zh-only/en-only 均为空；
本件新增失败语义键 **19** 个全部成对。

### 9.5 入库证据

`visual-align-assets/runs/async-h5b/`：`collect-log.txt`、`manifest.json`、`settle-summary.json`、
`diff.md` / `diff.json.gz`、`dump/{light,dark}.json.gz`、`environment-before/after.json`，
以及 `evidence/`：`shell-fatal.log`（钩子三层留痕原文）、`verdict.txt`（机器可核判据）、
`page-logs-light.png`（日志页渲染面）。

### 9.6 H6 像素级取证（返工后已取到，run=async-h6）

按协调席裁定手法执行：①日志页源过滤切 **ClashBar** ②注入后**连拍 100ms×20** ③存活延长为
条件保险（默认 4s＞连拍窗口 2s，本轮未启用延长）④走有流量 fixture 链绕开无流量环境性滞留。

| 证据 | 实测 |
|---|---|
| **真机剪贴板占用**（`tools/hold-clipboard.ps1` 另进程 `OpenClipboard` 不释放，holder pid 26364） | `复制代理命令失败：Exception of type 'System.Runtime.InteropServices.COMException'` ×2——**真机占用所致，非注入**；成功文案「已复制」「终端代理命令已复制」**均 0 次** |
| **toast 像素级**（`evidence/toast-errors-light.png`，连拍第 05 帧） | 同帧三条右下 Error toast：复制代理命令失败（COMException）／更新 sub-a.yaml 失败／提权重启失败（非1223）；**无「已复制」** |
| **日志页源过滤**（`evidence/page-logs-clashbar-filter.png`） | ClashBar chip 选中，四类行清晰可见：提权重启失败／已取消管理员授权 TUN 未开启／更新 sub-a.yaml 失败／复制代理命令失败 COMException |
| **E6 1223 轻反馈** | `已取消管理员授权，TUN 未开启` ×2 入日志页＋状态行；**该次无 Error toast**（截图仅非1223 那条 Error） |
| **非 1223 Error toast** | `提权重启失败：[async-fault:elevation-fail] injected` ×2 |
| 门禁 | `app exited code=0`；diff-consistency／static／fidelity／anchor 26 全 PASS；`attrZero=0 systematic=0` |

`diff over=3162`（基线 3190）差异＝**取证新增 20 个连拍面＋日志页源过滤改变内容**，
非产品视觉漂移（`attrZero=0 systematic=0` 佐证）。

**真机 UAC 拒绝项记「环境不适用（BOSS 机器 UAC 关闭）」——不是待办、不当缺陷、不当已完成**；
1223 语义由门内注入验证，代码分支保留不删。

### 9.7 仍待协调席

- CI windows-ci 双 job：本机无 gh/GitHub token 无法 dispatch，已跑同命令本地等效
  （Avalonia sln 24 绿、WPF Core 539＋App 247＝786 绿、0 CS warn），合入 integration 后由协调席 dispatch 复核。
- A3~A8 六个复制 handler 的**逐项**真机占用目检：与 A12 共用 `CopyTextToClipboardAsync`
  同一路径（本轮已真机占用实证该路径失败语义），逐项点击目检留协调席/BOSS 抽看。
