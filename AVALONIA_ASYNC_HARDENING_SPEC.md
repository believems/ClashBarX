# Avalonia 发货轨异步异常处置 点状补强方案（设计稿 r3.1・**已定稿**）

> 状态：**评审闭环完成，已定稿，可派工**
> **r3.1 修订（2026-12-17，BOSS 指出环境事实）**：BOSS 真机 **UAC 关闭** → E6 取证口径改为
> 「门内注入 1223 验轻反馈＋真机项记环境不适用」，H6 补 toast 像素级取证手法与剪贴板占用制造法，
> **BOSS 无需为取证点任何弹窗**；E6 说明块置于 §8 表格**之后**（表体连续——pandoc GFM 渲染实证
> E7 落在 `<td>` 内、无 `<p>|` 散行；**首次修复曾留空行致 E7 仍散行，复核抓出后已真修**）。
> **补强改法与计数零变更**；取证手法新增三处 ForensicMode 门内设施（1223 短路、toast 存活延长、toast 连拍），
> 遵循 H5 门内纪律、**产品路径零改动**。修订块快速复核 verdict **With fixes**（2 Important＋6 Minor）
> **已逐条处置闭环**（I-1 真修＋渲染复验、I-2 经 BOSS 追认闭环），见 §12。
> 闭环链：第 1 轮 **With fixes**（1 Critical＋7 Important＋6 Minor）→ 逐条处置（C1 呈 BOSS 拍板）
> → **复验 Yes（放行定稿派工）**：评审员逐处亲核 B12~B18／A12／C 组全类锚点全部与代码一致、
> **三层防重入经路径推演确认成立**、18 处计数闭合；余 6 条 Minor（M7~M12）已顺手收进本稿
> 立项：Gitee **IL3HVE**（BOSS 2026-12-17 拍板「先只读勘察后定修」）
> **C1 取舍 BOSS 已拍：方案 a「拆两层」**（helper 级 xunit ＋ 11 处走查清单并入真机枚举取证）
> 协调席：小M　勘察：explore-worker（含 Avalonia 11.3.23 框架源码实证）＋协调席抽验与计数纠正
> 关联：**IL3HVN**（全量平移 247，**本件先做**）、IL3HVD（WPF 退役，已定稿 **r5.1**、阶段 1 已提交验收）
> 纪律：零遗留、治本不治标＋同族全量查全量修、禁压制、用例数与断言强度不得下降

## 0. 背景与勘察结论（已核实）

**无 Critical 崩溃缺口（框架结构性免疫）**：13 处 async void 全在 UI 线程；逃逸经
`AvaloniaSynchronizationContext.Post` → Dispatcher 操作（`Post` 两重载均传 `throwOnUiThread: true`，
**协调席独立拉 GitHub tag 11.3.23 原文复核**）→ `TryCatchWhen` → `FatalLog` 钩子 `e.Handled = true`
（`FatalLog.cs:44-48`）；`Report`/`Write`(:64-78)/`WriteEventLog`(:82-105) 自身全 catch **永不抛**。
关停期框架 `InvokeAsyncImpl` 拒入队并 `Aborted` → WPF 那批 app 侧关停守卫**无需复刻**。

**真缺口＝Important「操作静默失败、用户以为成功」**：钩子吞异常后只写 `shell-fatal.log`/事件日志，
**连应用日志页都不进**，UI 零反馈。

**唯一崩进程候选**：`Interop/WlanSsidMonitor.cs` 非 UI 线程未兜面（**范围已按评审 I2 扩为全类回调面**，见 §2.3）。

> **评审带来的口径修正（重要，写进纪律）**：**「有 catch ≠ 无静默失败缺口」**。
> `CopyProxyCommandAsync` 有外层 catch，但内层 catch 静默吞剪贴板异常后**无条件弹成功 toast**
> → 用户 100% 收到**错误的成功提示**，比「toast 不出现」更恶劣。故原「A 类 49 处已自兜一律不碰」
> 的豁免口径**不成立**，须加一道筛：**凡 catch 内静默吞、或吞后仍走成功反馈路径的，一律纳入本件**（§2.1 A12）。

## 1. 目标与非目标

**目标**
1. 消除「操作静默失败无反馈」，含**「错误成功提示」**这一更恶劣形态。
2. 堵掉崩进程候选（`WlanSsidMonitor` **全类定时器/回调面**，不只两处）。
3. 全局钩子兜住的异常**在应用日志页可见**，且钩子永不抛、**不重入**（三层防线，§2.4）。
4. 补异步失败路径回归：**helper 级 xunit ＋ 12 处真机枚举取证**（C1 裁定，§5 H2/H5；
   口径统一为 **12**＝原 11 处＋A12，评审 M8）。

**非目标（附理由）**
- **不做 WPF IL3HFP 同款全量改造**（65 处真 Task 丢弃全量封装）：无崩溃缺口、全局兜底实证有效。
  **但裁剪口径已修正**——A 类 49 处「已自兜」须先过 §2.1 的「静默吞/错误成功提示」筛，
  筛出者纳入（已筛出 A12），**不是无条件豁免**。
- **不引入 `Avalonia.Headless.XUnit`、不做 UI 依赖注入重构**（BOSS C1 裁定方案 a）：
  8 处 MainWindow handler 依赖真实 `StorageProvider`/`Clipboard`/`MessageDialog`，
  要每处 xunit 失败用例就得引 headless 或重构注入点，**超出「点状补强」范围**；
  改以「走查清单逐处验收 ＋ 真机强制抛点按 **12 处**枚举取证」承载（§5）。
- 不复刻 WPF 的 Dispatcher 关停守卫（框架已免疫）。**「关停期不投递」不作为本件用例条目**
  （Avalonia 无对应产品代码可测，属框架行为，由 H5 真机关停窗口取证）。
- 不动 `windows/`（WPF 已冻结）、Mac 线、共享 Core 本体。
- 不在本件做 VM/Services 全量补测（属 IL3HVN；本件新增用例计入其「复刻」项）。

## 2. 范围清单（**计数与清单经方法体配平核算钉死**）

### 2.1 A 组：12 处（原 11 处 ＋ 评审 I3 新增 A12）

| # | 锚点 | 符号 | 失败场景 | 反馈通道（改后） |
|---|---|---|---|---|
| A1 | `MainWindow.axaml.cs:699` | `OnImportLocalClick` | `OpenFilePickerAsync` 抛 → 选择器不开、点按钮无响应 | Error toast ＋ 日志页 |
| A2 | `MainWindow.axaml.cs:760` | `OnResetAppClick` | `MessageDialog.ShowAsync` 抛 → 确认框不出、重置静默不发生 | Error toast ＋ 日志页 |
| A3 | `MainWindow.axaml.cs:1090` | `OnCopyAllLogsClick` | 剪贴板抛 → **toast 在 await 之后才弹故不出现，用户以为复制了** | Error toast（失败语义）＋ 日志页 |
| A4 | `MainWindow.axaml.cs:1107` | `OnCopyNodeNameClick` | 同 A3 | 同 A3 |
| A5 | `MainWindow.axaml.cs:1117` | `OnCopyConnHostClick` | 同 A3 | 同 A3 |
| A6 | `MainWindow.axaml.cs:1127` | `OnCopyConnIdClick` | 同 A3 | 同 A3 |
| A7 | `MainWindow.axaml.cs:1137` | `OnCopyLogMessageClick` | 同 A3 | 同 A3 |
| A8 | `MainWindow.axaml.cs:1147` | `OnCopyLogLineClick` | 同 A3 | 同 A3 |
| A9 | `AppHost.cs:2228` | `OnSubscriptionRefreshRequested` | 本体段 :2230 `List()` IO 抛（被调 :2248 已自兜） | 日志页 ＋ Error toast |
| A10 | `AppHost.cs:2240` | `OnSubscriptionRefreshAllRequested` | 本体段 :2242 `List().ToList()` | 同 A9 |
| A11 | `MainWindow.axaml.cs:902` | `UpdateCheckCompleted` 的 `Post(async () => …)`（**async void 伪装**，grep 数不到） | `await MessageDialog.ShowAsync` 抛 → 更新提示静默不出 | Error toast ＋ 日志页 |
| **A12** | **`AppHost.cs:536-572`** | **`CopyProxyCommandAsync`（评审 I3，协调席亲核成立）** | **内层 catch(:561-564) 静默吞剪贴板异常（注释自认「剪贴板被占用时静默」），随后 :566 `AppendLog` 成功日志、:567 无条件 `ShowInfoToast(成功, Success)`；外层 catch(:569) 永不触发 → 用户 100% 收到「已复制」** | **内层 catch 改走失败反馈（Error toast「复制失败」＋失败日志），并把成功 toast 移进 try 内成功路径**（或删内层 catch 交外层处理并去掉无条件成功 toast）。**这是「错误成功提示」，优先级高于 A3~A8** |

**A 类豁免筛（新增纪律，判据已按评审 M9 加限定防误伤）**：其余 49 处「被调自兜」丢弃点，
施工前须逐处过筛，**纳入条件＝「catch 内静默吞／吞后仍走成功反馈」**且**「该操作有用户成功预期」**
（复制／保存／设置／订阅／导入／切换／提权等——用户点了就期望它成功）。
筛出者按 A12 同款处置，**不得无条件豁免**；筛的结果（含「已核无问题」）须入对照表。

> **合理降级正例（不得误伤，评审 M9）**：`ViewModels/ProxyPageViewModel.cs:102-104` `LoadIconAsync`
> 的 catch 静默吞，注释「图标下载/解码失败：不显示图标（分组头回退无图标形态）」——
> **装饰性图标无用户成功预期**，静默回退是正确设计，给它弹 Error toast 属骚扰、方向错误。
> 同类：遥测、探活、缓存预热等无成功预期的后台动作，**记「无问题」不纳入**。

**已自兜、不改**：`AppHost.cs:2058`/`:2110`/`:2156`（三处有 try/catch）——
**但其 try 外前段与 :2156 外层属同族残留，见 B11**。

### 2.2 B 组：**17 处需修 ＋ 5 处记档不改**（评审 I1：原「约 10 处」不闭合，现钉死）

**关键四处（协调席已亲核）**

| # | 锚点 | 符号 | 核实 | 改法 |
|---|---|---|---|---|
| B1 | `AppHost.cs:2950` | `PromptElevationForTunAsync`（41 行，catch=无 finally=无） | ✅ | **须区分两类失败（评审 I6）**：①**异常路径** → catch → 日志页 ＋ Error toast ＋ 模态；②**用户拒绝 UAC 的 false 分支**（:2973-2979，现有回滚＋`AppendLog`＋`RollbackTunSelection`，**无 toast 且不在 catch 内**）→ 补 catch **覆盖不到它**，须单独裁定反馈形态（见 §8 E6）。**原稿「与既有 TUN 失败反馈同款」措辞失实已撤**——`RunTunPatchAsync` 失败 catch(:3025) 只 `AppendLog` 无 toast，不存在「同款」。**③false 分支须再按 1223／非 1223 分派（E6 修正口径③，复核 M3 采纳）**：`TryRestartAsAdministrator`(:3198) 的 false 有三源——1223 用户取消(:3218-3222，failureMessage＝「已取消管理员授权」)→**轻反馈**；`ProcessPath` 为空(:3201-3204)／其它异常(:3224-3227)→**Error toast**。实现区分依据＝**failureMessage 文案或改结构化返回值**（不得靠猜异常类型），取证按 E6 门内注入 1223＋真机只验非 1223 分支 |
| B2 | `AppHost.cs:1535` | `ApplySsidStrategyForCurrentSsidAsync`（37 行，catch=无） | ✅ | 补 catch → 日志页 ＋ Error toast |
| B3 | `AppHost.cs:723` | `ShowCoreSetupGuideAsync`（23 行，try/**finally 无 catch**） | ✅ | 补 catch → 日志页 ＋ Error toast |
| B4 | `AppHost.cs:709` | `ShowAboutWindowAsync`（10 行，catch=无） | ✅ | 补 catch → 日志页 ＋ Error toast |

**评审补出、协调席已逐方法配平核实七处（全部 catch=False）**

| # | 锚点 | 符号 | 行数 | catch/finally | 丢弃点 | 裁定 |
|---|---|---|---|---|---|---|
| B12 | `AppHost.cs:1338` | `ConsumeLaunchRestoreOnCoreReadyAsync` | 17 | 无/无 | :913 | **补**（启动恢复链失败静默＝用户以为系统代理已恢复） |
| B13 | `AppHost.cs:2793` | `ApplyPendingConfigChangeAsync` | 16 | 无/无 | :2782 | **补**（配置变更失败静默＝以为已生效） |
| B14 | `AppHost.cs:2670` | `SwitchMachineTargetAsync` | 67 | 无/**有 finally** | :272/:704 | **补**；另 :2685 `RefreshConnectivityAsync` 在 try 外，一并纳入 |
| B15 | `AppHost.cs:1170` | `TestAllGroupsAsync` | 19 | 无/**有 finally** | :1007 | **补**（OCE 逃逸面；catch 须过滤 `OperationCanceledException`，对齐既有 `PatchModeAsync` 先例） |
| B16 | `AppHost.cs:2893` | `OnTunToggleRequestedAsync` | 16 | 无/无 | :365/:369 | **补** |
| B17 | `AppHost.cs:2911` | `OnTunStackSelectedAsync` | 33 | 无/无 | :2859/:2860 | **补**；mips 分支 :2921-2923 的 `AppendLog`/`ShowTransientMessage`/`RollbackTunSelection` 无兜，一并纳入 |
| B18 | `AppHost.cs:623` | `FlashResetAsync` | 11 | 无/无 | :606 | **补**（勘察归 D 类平凡，但补 catch 成本趋零；为免「同族残留」争议统一走 helper，**不再裁 D**） |

**隐式契约与范围三处**

| # | 锚点 | 现状 | 改法（评审 I5：反馈通道须定义） |
|---|---|---|---|
| B6 | `ViewModels/RelayCommand.cs:23` | `Execute => _ = _execute(parameter)`，依赖注入委托 | 走 §3 helper 兜底。**反馈通道＝helper 内 `FatalLog.Report` ＋ 经注入的失败回调进日志页**；无回调时至少落文件（不得静默）。**另更正勘察陈述（评审 M2）**：生产接线并非「三委托均自兜」——`OnSystemProxyToggled`(:1400-1408) 的 disable 分支 `_settingsStore.Save` 无兜，helper 兜底恰好覆盖它 |
| B7 | `ViewModels/CoreSettingsViewModel.cs:253` `PatchAsync`（try/finally 无 catch；调用点 :50/:62/:74/:104/:282） | VM 层无 catch，靠生产委托 `AppHost.cs:1798-1809` 的 catch 兜 | **补 VM 层 catch，但反馈不得劣化（评审 I5）**：VM 无 `AppendLog`/toast 通道，若 catch 静默则现状「失败进日志页」退化为「无任何痕迹」。**裁定：VM catch 后经可注入失败回调上抛给 AppHost（→ `AppendLog` ＋ Error toast）**；生产委托既有 catch 保留作第二层，**两层都不得静默** |
| B8 | `Services/MihomoProcessManager.cs:358` `ReadLogStreamAsync`（catch 仅 `IOException or ObjectDisposedException`） | 其余异常逃逸 → unobserved | **扩 catch 至全异常并记日志**（不依赖「当前 `OnLog` 无订阅者」这一偶然事实） |

**同族残留（B11，不得单点修留残留）**：`AppHost.cs:2058` try 外前段（:2073 `ListConfigFiles`、
:2075 `SetImportBusy`）、`:2110` try 外前段（:2117 `ListConfigFiles`）、
`:2156` **外层 while 只有 finally 无 catch**（:2176 `ShowInfoToast` 在内层 try 外）——**一并补兜**。

**记档不改（须给理由入对照表，防被当漏修）**
- B9：`FlyoutWindow.axaml.cs:150/:174`（`Task.Run` ＋ `Task.Delay` ＋ 空 UI 更新，异常面趋零）——D 类平凡。
- B10：`Services/VisualDumpRunner.cs:111/:132/:139`（取证专用，`RunAsync:143` 有 catch，
  仅 `ForensicMode.IsVisualDump` 运行）——非发货路径。

**B19（评审 M7 复验补出，协调席亲核成立）**：`AppHost.cs:705` `_ = window.ShowDialog(_mainWindow);`
——`Window.ShowDialog` 返回 Task 被丢弃、框架方法无自兜，失败逃逸 unobserved；与 B14 同函数
（:704 已列、:705 上轮同漏，因粗查脚本按 `Async` 后缀提取的边界）。
**裁定：补**（走 helper）——远程机器管理窗打不开＝用户点菜单无响应，**有用户成功预期**，
不属 B9/B10 那类可记档的平凡面。

**精确计数**：需修 **18 处**＝关键 4（B1~B4）＋补出 7（B12~B18）＋**M7 补 1（B19）**
＋隐式契约 3（B6/B7/B8）＋同族残留 3（B11 的三处）；记档不改 **5 处**（B9 两处＋B10 三处）。
（原稿「约 10 处」作废；B5 `RunTunPatchAsync:2993` 已自兜不改，仅作对照。）

> **对表口径（评审 M12）**：上表「行数」列与实测有 ±1~3 出入（是否含签名行等），
> **不影响任何裁定与验收**；后续对表**以行号＋符号名为锚，勿以行数为锚**。

### 2.3 C 组：崩进程候选——**扩为 `WlanSsidMonitor` 全类定时器/回调面**（评审 I2）

原稿只堵 `Diag` ＋ `OnWlanNotification` **不够**：`OnWlanNotification` 内创建的防抖 Timer
回调**独立于该方法调用栈**运行，Timer 线程上的 Marshal 异常照样终进程。

| 锚点 | 现状（协调席亲核） | 改法 |
|---|---|---|
| `Interop/WlanSsidMonitor.cs:193-195` `Diag` | expression-bodied `File.AppendAllText`，**无 catch**（**评审 M1 更正行号：原稿写 :192-194**）；调用点 :63/:135/:233/:262（**:63 原稿漏列**） | 包 try/catch，**catch 内不做任何可能再抛的事**（对齐 `FatalLog.Write:74-77` 静默先例）。诊断落盘失败属可接受损失 |
| `:201` `OnWlanNotification` | 原生回调，**无 try/catch**，抛则穿 unmanaged 边界 | 全体包 try/catch，catch 走永不抛路径。对齐先例 `Interop/TrayIconNative.cs:286-287`「WndProc 抛异常会击穿 unmanaged 边界」 |
| **`:72` 与 `:216` 两个 `Timer` 回调** | `_ => PublishCurrentSsid()`，**ThreadPool 线程**，无兜 | **`PublishCurrentSsid`（:166）本体包 try/catch**（一处覆盖两个回调），catch 走 `FatalLog.Report` 或静默 |
| **`:132-163` `QueryCurrentSsid`** | **try/finally 无 catch** | **加 catch 返回 null**（语义与既有 netsh 回退一致，:293/:328 有 catch 先例「读不到按未连接」）——比只在外层兜更治本 |
| **`:246-283` `QueryInterfaceSsid`** | **try/finally 无 catch**；:266 `Marshal.PtrToStructure<WlanConnectionAttributes>` 为抛点 | 同上，加 catch 返回 false/null |
| **`:186-189` `PublishIfChanged`** | `SsidChanged?.Invoke` 无兜（订阅者抛会穿到 Timer 线程） | 包 try/catch（订阅者异常不得终进程） |

### 2.4 D 组：全局钩子转写日志页——**防重入三层防线**（评审 I4：原两候选都挡不住）

现状：`FatalLog.cs:44-48` 钩子只 `Report`（文件＋事件日志）＋`e.Handled = true`，**日志页看不到**。

**原稿的 `[ThreadStatic]` / `Interlocked` 简单标志方案作废**——主重入路径是：
TaskScheduler 钩子在 **GC finalizer 线程**触发 → 转写须 `Dispatcher.UIThread.Post` 跨线程入队 →
**UI 线程执行转写 lambda 时抛** → Dispatcher 钩子在**新调用栈**上被触发（原线程槽位早已复位、
标志早已释放）→ 再转写 → 再 Post → **无限循环**。`Dispatcher.Exceptions.cs:47-60` 的同实例去重
只挡同一异常对象，**挡不住转写抛出的新异常**。

**改后三层（缺一即可能把 WPF 崩溃缺陷族搬回 Avalonia）**：
1. **UI 线程源（Dispatcher 钩子）**：转写**同步执行** ＋ try/catch（不经 Post，少一层入队）。
2. **非 UI 线程源（TaskScheduler / AppDomain 钩子）**：转写经 `Post`，
   **Post 的 lambda 自身必须包 try/catch**（UI 侧兜底，异常不再次触发钩子）——这是关键一层。
3. **进程级节流闸**：`Interlocked` 深度计数 ＋ 时间窗口上限（如 1 秒内最多 N 条转写），
   **超限只走文件通道**，作最后防线，防「日志页自身异常反复入队」。

**实现约束两句（评审 M12，防施工走样，派工单须显式复制）**：
- sink 内线程分派用 **`Dispatcher.UIThread.CheckAccess()`** 判定是否已在 UI 线程，不靠猜。
- 非 UI 源 Post lambda 的 **catch 内只走 `FatalLog.Write` 永不抛路径**，**不得再调任何 UI 对象**
  （否则 catch 自身抛 → 再次触发钩子 → 重入）。

其余约束不变：
- **静态回调注入**：`FatalLog` 增 `internal static Action<string>? UiLogSink`，由 `AppHost` 注册；
  `FatalLog` 不反向依赖 UI 类型（保持可单测、AOT 友好）。
- **永不抛**：sink 调用包 try/catch 且 catch 内静默（沿用 `Report` 纪律）。
- **分级文案**：标明来源（`Dispatcher`/`TaskScheduler`/`AppDomain`），区分「UI 线程已兜住」与
  「非 UI 线程进程将终」。**sink 未注册窗口期**（`Attach()` 后至 `AppHost` 初始化前）只落文件，
  文案须注明「日志页尚未可用」，**属预期不是漏修**（评审 M3）。
- **AOT/trim（评审 M4 疑虑消除）**：静态 `Action<string>` 经 `AppHost` 普通赋值链在 NativeAOT 下
  IL 可见、非反射加载，**无 trim 风险**；闭包经 static 字段持有，生命周期与 `_host` 一致。

## 3. 统一改法模式

引入最小共用 helper（建议 `Services/SafeUi.cs`；**施工前须 grep 确认无同名同职能实现**，避免重造）：
- `SafeUi.Run(Func<Task> work, string context, Action<string>? reportError = null)`：
  try/catch → 记日志（永不抛）＋ 经回调给用户反馈。
- **永不抛纪律**：catch 内日志调用本身再包一层（WPF `SafeLogCore` 返工教训）。
- **反馈通道必须显式**（评审 I5）：有 `reportError` 走日志页＋Error toast；无回调时至少
  `FatalLog.Report` 落文件，**不得静默**。B6/B7 按 §2.2 各自的通道裁定。
- **只用于本件清单内的点**；其余 A 类丢弃点须先过 §2.1 的「静默吞/错误成功提示」筛。
- 文案走既有多语言机制（`CoreL10n.T`/`Tr`），**zh/en 成对新增**，禁硬编码中文。
- 失败 toast 须明确失败语义，**不得沿用成功文案**。

## 4. 与 IL3HVN / IL3HVD 的关系与顺序

- **本件先做，IL3HVN 平移后做**（IL3HVD §4.2 已定）：先平移会对着未补强行为写断言 → 双重返工。
- 两件同处 `windows-avalonia/src/`，**不得并行写同一文件**，冲突先呈报协调席。
- 本件新增用例**计入 IL3HVN 应移数的「复刻」项**（E 类 4 例）。**计数按 C1 裁定后的实际形态记**：
  helper 级 xunit 用例数 ＋ **12 处**真机枚举取证项，**不得把走查项虚报为 xunit 用例数**。
- 与 IL3HVD 退役施工面（`.github/workflows/`、`windows/`、文档）**零重叠**。

## 5. 验证口径（**按 C1 裁定拆两层，触发口径钉死**）

| # | 验证项 | 判据 | 执行方 |
|---|---|---|---|
| H1 | 编译与既有用例不退化 | CI `windows-ci` 双 job success；Avalonia.Tests **≥12**（只增不减）；Core.Tests 539 全绿 | CI |
| **H2a** | **helper 级 xunit（可单测层）** | `SafeUi` 的 throwing work／throwing logger／**重入**（注册自身会抛的 sink）／无回调时落文件，断言**不逃逸＋有记录**；复刻 WPF `FireAndForgetHelperTests` 的**断言意图**但**加强**（WPF 前三例是 `Assert.True(true)` 弱断言，本件须真断言日志侧收到记录）。**不含「关停期不投递」条目**（框架行为，无产品代码可测） | 施工席写，CI 跑 |
| **H2b** | **11＋1 处走查清单（不可单测层）** | A 组 12 处（含 A12）逐处「改法走查验收」：catch 位置、反馈通道、文案失败语义、成功 toast 是否已移出失败路径。**清单入对照表，逐处签核**，不得以「已看过」代替 | 施工席自查＋协调席抽验 |
| H3 | 钩子永不抛＋防重入 | **触发方式钉死（评审 I7）**：测试进程无 Avalonia 平台初始化，`Dispatcher.UIThread` 是 NullDispatcherImpl，**不能靠触发真实钩子**——改为**直接调 `FatalLog.Report("Dispatcher", ex)`** 并注册自身会抛的 `UiLogSink`，断言不逃逸、不无限递归、文件通道仍落盘。**三层防线的验证载体（评审 M11 钉死）**：①同步转写抛、③超节流上限只落文件——**CI 可验**；②**Post lambda 抛——CI 无 UI 环境时 `Dispatcher.UIThread` 是 NullDispatcherImpl，lambda 无法入队，故并入 H5 真机验**（H5 已含「Post lambda 内 UI 操作」逃逸面注入项，意图已覆盖）。**不得把②写成「CI 跑」** | CI（①③）＋Windows 席（②） |
| H4 | 崩点已堵 | **触发方式钉死（评审 I7）**：`DiagLogPath` 是**只读计算属性**（:198-199），不能直接赋值——改为**数据根重定向到不可写位置**（如指向一个已存在文件的子路径）；`Diag` 是 `private static`，**须改 internal 或加 internal 测试入口**（属最小可测性改造，随本件评审）。断言 `Diag` 不抛、SSID 功能不受影响。**不依赖 CI 机器 WLAN 服务可用性**（`WlanOpenHandle` 失败时 :52 早退不经 Diag，判据会不稳） | 同上 |
| **H5** | **真机强制抛点（框架结论落地证据 ＋ A 组 12 处枚举取证）** | **抛点位置钉死（评审 I7）**：A 组补 catch 后 handler 内抛点会被新 catch 兜住走 toast，**到不了钩子**——要产出 `FATAL Dispatcher` 行，抛点必须注入在**无 catch 的逃逸面**（如 `UiLogSink` 抛、Post lambda 内 UI 操作）。故 H5 分两目的：①**钩子兜底证据**：在无 catch 逃逸面注入 → app 不退出 ＋ `shell-fatal.log` 出现 `FATAL Dispatcher`/`FATAL TaskScheduler` ＋ **日志页可见该条**；②**A 组 12 处枚举**（**失败制造手法分类，评审 M10 钉死**）：
**A1/A2 类（`OpenFilePickerAsync`／`MessageDialog.ShowAsync` 抛）真机无「真实制造」手法**——
注意**选择器取消是正常路径**（`files.Count == 0` 无操作），**不是失败场景**，不得当失败取证；
这两处须在 **ForensicMode 门内强制抛点**（handler 内 await 前注入抛）。
其余（**剪贴板占用／订阅 IO 失败／托盘复制命令失败**）可真实制造。
逐处断言 **Error toast 出现且文案为失败语义**（A12 须特别核「**不再出现『已复制』**」）。
③**H3 的②层（Post lambda 抛）在此验**：注入 Post lambda 内 UI 操作抛 → 断言不重入、不崩、只落文件。**抛点钩子限定在 `ForensicMode`/显式环境变量门内**（先例 `VisualDumpRunner.cs:178` 的 `CLASHBARX_SETTLE_SELFTEST`），**不得在产品 hot path 夹带测试口** | 小Y／小T |
| H6 | 用户可感知（目检） | 真机场景：剪贴板占用（另进程 `OpenClipboard` 不释放制造，不涉提权）、**托盘复制命令失败（A12，须核「已复制」0 次）**、订阅刷新失败——截图/录屏为证，Error 反馈文案须失败语义。**toast 像素级取证手法**：①日志页源过滤切 ClashBar（滤掉 fixture 链 300 条 mihomo 流量日志使失败行进入可见窗）②注入后连拍 100ms×20 取含 toast 帧 ③若存活期短于连拍窗口，ForensicMode 门内延长 toast 存活（仅取证生效、产品路径零改动，对照表记明门控）。**提权拒绝项按 E6 修正口径**：门内注入 1223 验轻反馈；真机 UAC 拒绝记「环境不适用（BOSS 机器 UAC 关闭）」，**不列为待办** | 小Y／小T（BOSS 无需为取证点任何弹窗） |
| H7 | 本地化与禁压制 | zh/en 新增 key 成对；无 NoWarn／editorconfig／ruleset／SuppressMessage／丢弃式 `_=` 压制；无用例删除或断言放宽。**判据仅针对本件新增**（评审 M6：`RelayCommand.cs:17-19` 既有 `#pragma warning disable CS0067` 属仓库现状，非本件引入，不得误报） | 协调席 |
| H8 | 施工面边界 | 改动只在 `windows-avalonia/`（＋其测试工程）；`windows/`、`Sources/`、共享 Core 本体零触碰 | 协调席 |

**本机限制**：协调席 ARM Mac 且**无 dotnet SDK**（`which dotnet` → not found），
H2a/H3/H4 **须 CI 或 Windows 席执行**，不得写成「小M 本机跑 dotnet test」。H5/H6 必须 Windows 真机。

**未实证项（不得当结论用）**：框架源码为**线上拉取核读**（非本地二进制反编译），
「async void 逃逸被兜住」「unobserved task 不崩进程」的**运行时行为未在 Windows 实测**——H5 补这条证据。
**评审席本地无 Avalonia 源码副本，未独立复核框架结论，采信协调席双源复核**（评审 M5，记档）。

## 6. 施工边界与派工

- 改动面：`windows-avalonia/src/ClashBarX.Avalonia/`（A/B/C/D 组清单内文件＋helper＋本地化资源
  ＋`Diag` 可测性最小改造）、`windows-avalonia/tests/ClashBarX.Avalonia.Tests/`（新增用例）。
- 零触碰：`windows/`、`Sources/`、`Scripts/`、`Tests/ClashBarTests`、`windows/src/ClashBarX.Core/` 本体、
  `.github/workflows/`（属 IL3HVD）。
- 与本机 8 个未提交 Mac 文件零重叠；逐文件 `git add`，禁 `git add -A`。
- 派工：Windows 席实施＋真机取证；协调席抽验（**逐处方法体配平复核，不信汇总数字**）。
- **评审-修复闭环未完成不得派工**。

## 7. 回滚

按组分组提交（A 组／B 组／C 组／D 组＋helper／用例），可逐组 `git revert`。
**D 组风险最高（钩子是唯一兜底），单独一笔提交**便于独立回滚。
全部为「补 catch＋补反馈」，不改成功路径语义（A12 除外——它**修正**错误的成功提示），回滚零功能损失。

## 8. 裁定点

| # | 决策点 | 状态/意见 | 理由 |
|---|---|---|---|
| **E0** | **C1：H2 每处失败用例 vs 不引 headless** | **BOSS 已拍：方案 a 拆两层**（2026-12-17） | helper 级 xunit 可落地；11＋1 处改走查清单＋H5 真机枚举取证。不引 headless、不做 UI 注入重构，守住点状补强范围 |
| E1 | 是否引入最小共用 helper `SafeUi` | **引入** | 12＋17 处各写 catch 会重复且易漏「catch 内日志再抛」；其余 A 类须先过静默吞筛 |
| E2 | B9/B10 是否改 | **不改，记档给理由** | 异常面趋零／非发货路径；记档防被当漏修 |
| E3 | B7 VM 层是否补 catch | **补，且经注入回调上抛反馈** | 消除对上层接线兜底的隐式契约；**不得因补 catch 反而让失败无痕迹**（评审 I5） |
| E4 | B8 catch 范围是否扩 | **扩** | 不依赖「当前无订阅者」的偶然事实 |
| E5 | D 组钩子转写是否本件做 | **做，三层防重入** | 「零 UI 反馈」是本次 Important 核心；防重入方案已按评审 I4 重写 |
| **E6** | **B1 提权拒绝 UAC（false 分支）的反馈形态** | **轻反馈（日志页 ＋ 状态行提示），不弹 Error 模态**；**取证方式已按环境事实修正（见下）** | 用户**主动拒绝** UAC 不是错误，弹 Error 属骚扰；但完全无反馈也不行（用户可能不知 TUN 没开）。异常路径才弹 Error toast＋模态。**原稿「与既有 TUN 失败反馈同款」措辞失实已撤** |
| **E7** | **B18 `FlashResetAsync` 裁 D 还是补** | **协调席定：补**（走 helper） | 勘察归 D 类平凡，但补 catch 成本趋零；统一补可免「同族残留」争议 |

> **E6 取证的环境事实修正（2026-12-17，BOSS 指出）**：**BOSS 真机 UAC 关闭**，
> 「用户点否拒绝提权」这个场景**在该机器上根本不成立**。协调席原把「请 BOSS 亲自点一次否」
> 当可行手法，是**没核环境就空口设计取证**，已纠正。
> 代码事实：`AppHost.TryRestartAsAdministrator`（:3198）以 `Verb="runas"` 启动，
> 捕获 `Win32Exception.NativeErrorCode == 1223`（ERROR_CANCELLED＝用户取消 UAC）走「已取消管理员授权」分支。
> **UAC 关闭时 1223 不会发生**；false 分支仍可能因其它原因命中（路径为空、其它异常）。
> **修正后口径**：①「拒绝态轻反馈」由**门内注入 1223 分支**验证（ForensicMode 门内模拟该 Win32Exception，
> 不弹真 UAC）；②真机 UAC 拒绝项记「**环境不适用（BOSS 机器 UAC 关闭）**」，
> **不是待办、不得当缺陷**；③其它 false 分支（非 1223）仍走 Error toast，须取证。
> 代码里的 1223 分支**保留不删**——其它用户机器可能开 UAC，该语义仍需要。

## 9. 评审闭环记录

- [x] requesting-code-review 派 review-worker（第 1 轮，含计数纠正与需求基准）
- [x] 第 1 轮 verdict **With fixes**：1 Critical（C1）＋7 Important（I1~I7）＋6 Minor（M1~M6）；
      基线事实经评审员逐处亲核**全部属实**
- [x] **C1 取舍呈 BOSS → 已拍方案 a（拆两层）**
- [x] receiving-code-review 逐条处置（§10）：先验证再改（I1 的 7 个方法、I2、I3、I6 均经协调席方法体配平/亲读核实）
- [x] **复验 verdict `Yes`（放行定稿派工）**：无新 Critical／Important；评审员逐处亲核新增锚点全部属实，
      三层防重入经三条路径推演确认成立（UI 源同步吞／非 UI 源 lambda catch 拦截／即使 catch 内再抛
      也只再进一次钩子即被同步路径吞掉终止／节流闸作风暴兜底）
- [x] 复验 6 条 Minor（M7~M12）已顺手收（§11），**不开第 3 轮**（按评审员 Recommendation 1）
- [x] **定稿（r3）**。派工单须显式复制两个易走样点（§11 末）

## 10. 评审意见逐条处置表（第 1 轮）

| 编号 | 意见 | 处置 | 落点 |
|---|---|---|---|
| **C1** | H2「每处失败用例」按字面不可实施，与「不引 headless」冲突；「关停期投递」与 §0 结论矛盾 | **采纳，呈 BOSS 拍板 → 方案 a**：H2 拆 H2a（helper xunit）/H2b（12 处走查清单）；「关停期不投递」条目删除，改由 H5 真机关停窗口取证；用例计数按实际形态记，不虚报 | §1 非目标、§5 H2a/H2b/H5、§8 E0 |
| **I1** | B 组「约 10 处」不闭合，7 个方法未具名 | **采纳**：协调席逐方法配平核实 7 个全部 catch=False，补为 B12~B18 并逐处裁定；精确计数改「需修 17＋记档不改 5」 | §2.2 |
| **I2** | C 组不唯一，Timer 回调链同族残留 | **采纳**（亲核 :72/:216 两 Timer、:132-163 与 :246-283 try/finally 无 catch、:186-189 无兜）：C 组扩为**全类回调面**，`QueryCurrentSsid`/`QueryInterfaceSsid` 加 catch 返回 null 更治本 | §2.3 |
| **I3** | `CopyProxyCommandAsync` 错误成功提示漏列，证明「有 catch≠无缺口」 | **采纳**（亲读 :552-572 核实内层静默＋:566/:567 无条件成功反馈）：新增 **A12**，优先级高于 A3~A8；**并修正 A 类豁免口径**——其余 49 处须过「静默吞/错误成功提示」筛 | §0 口径修正、§2.1 A12＋豁免筛、§5 H5/H6 |
| **I4** | 防重入两候选都挡不住主重入路径 | **采纳**：原方案作废，改**三层防线**（UI 源同步＋catch／非 UI 源 Post lambda 自身 catch／进程级节流闸超限只落文件） | §2.4 |
| **I5** | B6/B7 反馈通道未定义，可能把「有反馈」改成「无反馈」 | **采纳**：B7 经可注入失败回调上抛 AppHost（日志页＋Error toast），两层都不得静默；B6 helper 兜底反馈通道写明 | §2.2 B6/B7、§3 |
| **I6** | B1 补 catch 覆盖不到提权拒绝 false 分支；「同款」措辞失实 | **采纳**（亲读 :2973-2979 确认 false 分支有 AppendLog 无 toast 且不在 catch 内）：B1 区分异常/拒绝两类；新增 **E6** 裁定拒绝态用轻反馈不弹 Error 模态；撤回失实措辞；H6 判据按此区分 | §2.2 B1、§8 E6、§5 H6 |
| **I7** | H3/H4/H5 触发口径不可执行 | **采纳**：H3 改直接调 `FatalLog.Report`＋抛错 sink（不依赖真实钩子）；H4 改数据根重定向到不可写位置＋`Diag` 改 internal（不依赖 WLAN 服务）；H5 写明抛点须在**无 catch 逃逸面**、分「钩子兜底证据」与「12 处枚举」两目的、限定 ForensicMode 门内 | §5 H3/H4/H5 |
| M1 | `Diag` 行号偏一行、调用点漏 :63 | **采纳**：改 :193-195，调用点补 :63 | §2.3 |
| M2 | B6「三委托均自兜」陈述不精确 | **采纳**：更正为 `OnSystemProxyToggled` disable 分支 `_settingsStore.Save` 无兜，helper 恰好覆盖 | §2.2 B6 |
| M3 | sink 未注册窗口期只落文件属预期 | **采纳**：分级文案须注明「日志页尚未可用」，防验收误判漏修 | §2.4 |
| M4 | AOT/trim 疑虑 | **采纳**：稿中一句消除（普通赋值链 IL 可见、非反射，无 trim 风险） | §2.4 |
| M5 | 框架结论为线上核读、评审席未独立复核 | **采纳**：§5 未实证项记档「评审席采信协调席双源复核」 | §5 |
| M6 | `RelayCommand.cs:17-19` 既有 pragma 非本件引入 | **采纳**：H7 判据注明「仅针对本件新增」，防抽验误报 | §5 H7 |
| Recommendation 1~5 | 先修 C1 再定稿／B 组钉死／C 组全类＋A12／D 组三层／H3-H5 钉死 | **全部采纳**，本轮一并修完 | 本稿 r2 |

**本轮无技术反驳**（C1 属需求基准冲突已呈 BOSS 裁定；I1~I7 与 M1~M6 全部核实成立并采纳）。

## 11. 复验（第 2 轮）Minor 逐条处置表

复验 verdict **Yes**，无新 Critical／Important。6 条 Minor 全部采纳并落点（协调席先验证再改）：

| 编号 | 意见 | 处置 | 落点 |
|---|---|---|---|
| **M7** | B 组仍漏 1 处：`AppHost.cs:705` `_ = window.ShowDialog(_mainWindow)`（与 B14 同函数，上轮粗查按 `Async` 后缀提取致同漏） | **采纳**（亲读 :700-706 核实）：新增 **B19**，**裁定补不裁 D**——远程机器管理窗打不开＝点菜单无响应，**有用户成功预期**，不属 B9/B10 平凡面。计数 17→**18** | §2.2 B19＋精确计数 |
| **M8** | 「11 处」与「12 处」口径混用 | **采纳**：全文统一 **12**（原 11＋A12） | §1 目标 4／非目标、§4、§5 |
| **M9** | 豁免筛判据过宽会误伤合理降级（`LoadIconAsync` 静默吞图标失败是正确设计，弹 Error 属骚扰） | **采纳**（亲读 `ProxyPageViewModel.cs:102-104` 核实注释「图标下载/解码失败：不显示图标」）：判据加限定 **「且该操作有用户成功预期」**；把 `LoadIconAsync` 写成**合理降级正例**，同类遥测/探活/缓存预热记「无问题」不纳入 | §2.1 豁免筛＋正例块 |
| **M10** | H5 ②「选择器取消／对话框失败」与 A1/A2 失败语义不对应（取消是正常路径；真机无制造手法） | **采纳**：H5 ②分类——A1/A2 须 **ForensicMode 门内强制抛点**（await 前注入），并明写**选择器取消不是失败场景不得当失败取证**；其余真实制造 | §5 H5 ② |
| **M11** | H3 ②「Post lambda 抛」在 CI 无 UI 环境不可执行（NullDispatcherImpl 无法入队） | **采纳**：H3 只验①③（CI），**②并入 H5 真机**（H5 新增③项承接），明写不得把②写成「CI 跑」 | §5 H3／H5 ③ |
| **M12** | 三层防线补实现约束；行数列与实测 ±1~3 出入 | **采纳**：补两句实现约束（**`Dispatcher.UIThread.CheckAccess()`** 判线程；**非 UI 源 Post lambda 的 catch 内只走 `FatalLog.Write` 永不抛路径、不得再调 UI 对象**）；并注明**对表以行号＋符号名为锚，勿以行数为锚** | §2.4 实现约束、§2.2 对表口径 |
| Recommendation 1 | 可直接定稿派工，6 条 Minor 顺手补，无需再走一轮 | **采纳**：本稿 r3 定稿 | 标题／§9 |
| Recommendation 2 | 派工单显式复制两个易走样点 | **采纳**，见下 | 本表末 |

### 派工单须显式复制的两个易走样点（评审 Recommendation 2）

1. **三层防线的「Post lambda 的 catch 内只走文件通道、不得再调 UI 对象」**——
   若施工方自由发挥在 catch 里调 UI，会**引入重入风险**（等于把 WPF 崩溃缺陷搬回来）。
2. **A 类豁免筛的「用户成功预期」限定**——若漏掉此限定，会**误伤合理降级**
   （给装饰性图标失败弹 Error toast 属骚扰、方向错误）。

**复验轮无技术反驳**（M7~M12 全部核实成立并采纳）。

## 12. r3.1 修订块复核处置表（2026-12-17，review-worker）

verdict **With fixes**（2 Important＋6 Minor，无 Critical）→ **已全处置闭环，放行定稿**
（I-1 真修＋pandoc 渲染复验；I-2 属退役稿 V5 授权链，BOSS 2026-12-17 已追认，见退役稿 §13）。
修订块的两个事实基准
（V6 判据错误、BOSS 真机 UAC 关闭）经评审员**独立实证全部成立**。逐条处置：

| # | 级别 | 意见 | 处置 | 证据／落点 |
|---|---|---|---|---|
| I-1 | Important | **E7 散行：修复无效且为本次新引入**——r3.1 在 E6(:261) 与 E7(:263) 间留空行(:262)，GFM 表体遇空行终止，E7 无表头不能独立成表；`git show 979654e^` 实证 r3 原稿 E6/E7 本就连续 | **采纳，认账**：小M 首次「已修好」声称**不实**（只移动了说明块，没删空行）。删 :262 空行 | **pandoc 渲染实证**：修前 `<p>\| <strong>E7</strong> \| …`（管道符散行）→ 修后 `<td><strong>E7</strong></td>`、`<p>\|` 计数 **0**。头部表述同步改为「置于 §8 表格之后（表体连续）」并记明首次修复失效 |
| I-2 | Important | V5 B 笔 `[unfreeze]` **授权链留白**：FROZEN.md:67 须 BOSS 明示授权，而议题与 B 笔 message 自称「BOSS 未授权」＝书面自认一笔无授权的冻结路径提交被放行 | **采纳（不采评审员修法 a 的强表述）**：评审员建议写「授权来源＝BOSS 拍板定稿稿含 V5 条目」，但**评审员自己也标明「BOSS 对 r5 全文的拍板范围无法验证」**——小M 不得据此声称 BOSS 逐条授权。改为**如实记档瑕疵＋治本补流程＋呈 BOSS 追认** | `windows/FROZEN.md` 新增 **§5.1 门禁双向自检合规路径**（事前须 BOSS 明示授权一句话、议题记授权来源/范围/净 diff 承诺、声明先于 A 笔、禁「技术标记」自行放行）＋本次瑕疵记档表（追认状态待回填）；Gitee IL3HVD 补记 |
| M-3 | Minor | E6 修正口径③未回写 B1 改法行 | **采纳** | B1 行补「false 分支按 1223／非 1223 分派」：1223(:3218-3222)→轻反馈；ProcessPath 空(:3201-3204)／其它异常(:3224-3227)→Error toast；区分依据＝failureMessage 或结构化返回值，**不得靠猜异常类型** |
| M-4 | Minor | 「补强范围与代码改法零变更」与新增三处门内取证设施不符 | **采纳** | 头部改「**补强改法与计数零变更**；取证手法新增三处 ForensicMode 门内设施（1223 短路、toast 存活延长、toast 连拍），遵循 H5 门内纪律、产品路径零改动」。评审员另实证：toast 寿命 4s（`MainWindow.axaml.cs:429`）＞连拍窗口 2s，延长条款是**条件保险**；`AsyncFaultInjector` 在 integration 零命中（该文件在 IL3HVE 未合入分支上），门控先例只有 `ForensicMode.cs:13`／`VisualDumpRunner.cs:178` |
| M-6 | Minor | 两稿互引版本号漂移（本稿 :14 仍写「已定稿 r5」） | **采纳** | 改 r5.1；WPF 稿关联行同步标 IL3HVE r3.1 |

**评审员实证支持本稿的关键点**（记档防再误传）：`TryRestartAsAdministrator` 声明行确在 **:3198**、
`Verb="runas"` :3211、1223 捕获 :3218-3222；「门内注入 1223」**可落地非空口**
（private static 纯函数，门内开头短路即可模拟反馈形态，H4 已有可测性改造先例）；
H6①源过滤 chip 实测存在（`LogsPageViewModel.cs:118-152`）；②连拍需新建设施（现 VisualDumpRunner
只有固定面离屏渲染、AllSurfaces 无 toast 面）；「本机无 dotnet」硬约束未被违反。

**本轮无技术反驳**（I-1／I-2／M-3／M-4／M-6 全部核实成立并采纳；I-2 的修法措辞按证据收紧，
不采「BOSS 已逐条授权」的强表述——那是把无法验证的事写成已验证）。
