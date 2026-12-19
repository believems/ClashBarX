# Windows 功能对齐批 实施方案（设计稿 r3・**已定稿，可派工**）

> 状态：**初稿→BOSS 初版确认（D1）→第 1 轮深度评审（review-worker，verdict: with fixes，
> 25 锚点抽验）→r2 评审处置（C1/I1~I10/M1~M8 全采纳，§11）→BOSS 拍 D4（右键菜单）→
> r3 定稿——评审-修复闭环闭合，可派工**。
> 立项：BOSS 2026-12-19 拍板四件功能候选进下一版开发批（本稿覆盖其中三件 Windows 对齐件；
> 第四件 IL3QHI 内存守护策略层另立 `MEMORY_GUARD_SPEC.md`）。
> 版本绑定：**下一版号＝v1.3.2（BOSS 2026-12-19 拍板——本批为双平台对齐补齐与守护自愈，
> 非新增用户功能，取 patch 位）**；里程碑按既有拍板「发版令时再建」，due_on 归 BOSS 不自填。
> 纪律：零遗留、治本不治标、禁压制（NoWarn/SuppressMessage/丢弃式赋值）、
> 用例数与断言强度不得下降、WPF 冻结轨（`windows/src/ClashBarX.App`）与 macOS 侧**本批零触碰**（Mac 仅为对照基准只读）、
> 本地化 zh-Hans/en 成对、设计评审闭环未过不得派实施。
> 协调席：小M　勘察依据：三件 issue 正文（立件时已做双侧行号锚点实证，本稿引用不重验）
> 基线：integration@2bbbe41（v1.3.1 已发货线）；施工须以施工时点 integration HEAD 为基线。

## 0. 背景与定档

三件均系第七轮上游对照挖出的「**Mac 有、Windows 无**」功能不对等（feature parity 缺口，非 bug）：
v1.3.1 已完成漏接线全族修复（功能搬过来了），本批补齐**两侧设计就不对等**的功能件。
对照源：Mac 现网实现（对齐基准）＋ lovitus/clashbar-rev v1.2.0（候选来源）。

| 件 | 缺口一句话 | 体量 |
|---|---|---|
| IL3QH9 | 定时远程订阅更新：Mac 有（默认 6h 自动拉取），Windows 只有手动刷新 | 中 |
| IL3QHB | 连接页筛选/排序跨重启保留：Mac 有（@AppStorage 三键），Windows 重启全回默认 | 小 |
| IL3QHH | 配置切换前 mihomo -t 预校验＋错误详情查看复制：Mac 有完整链，Windows 失败只给 toast 单行 | 中 |

## 2. 逐件现状实证与修法

### 2.1 IL3QH9：定时远程订阅更新

**Mac 侧现状（对齐基准，issue 实证锚点）**：

| 环节 | 锚点 |
|---|---|
| 模型字段 | `Sources/ClashBar/Models/RemoteConfigSubscription.swift:42-43` `autoUpdateEnabled`／`autoUpdateIntervalHours`（默认 6h、最低 1h 钳制） |
| due 判定／失败退避 | `isDue` :86-90、`markFailed` :118-131（失败退避 15min） |
| 导入 UI 默认态 | `AppViewModel+RemoteConfig.swift:468-473` 自动更新勾选框 **UI 默认勾选**（模型默认 false，导入 UI 默认 on）＋:480-481 间隔输入 |
| 调度 | :687-701 **60 秒 tick** → :719-728 `performDueRemoteConfigAutoUpdatesIfNeeded` → `refreshRemoteConfigFile(isAutoUpdate: true)`(:266) |
| 启动接线／持久化 | `+Initialization.swift:69`；`+Persistence.swift:166-172` 文件＋UserDefaults 双写 |

**Windows 侧现状（真缺口，issue 实证＋评审 I1 行号重跑）**：Core `SubscriptionModels.cs:7-11`
`SubscriptionInfo` 仅 `Url/FileName/AddedAt/LastSuccessAt`（注释明写「稳定子集」）；Avalonia
刷新仅用户触发链（`windows-avalonia/src/ClashBarX.Avalonia/AppHost.cs:2521`
`OnSubscriptionRefreshRequested` ／ `:2545` `OnSubscriptionRefreshAllRequested` → `:2561`
`RefreshSubscriptionCoreAsync`）；AppHost 全部 timer（`:102/:114/:119/:129` 四个）无一服务订阅。

**修法设计**：
1. **模型扩展**（Core `Subscriptions/SubscriptionModels.cs`）：`SubscriptionInfo` record 扩四字段——
   `AutoUpdateEnabled`（bool，**默认 false**——模型层与 Mac 一致）、`AutoUpdateIntervalHours`
   （int，默认 6，构造钳制 ≥1）、`LastAutoUpdateAttemptAt`（DateTimeOffset?）、
   `NextAutoUpdateDueAt`（DateTimeOffset?）。record 默认值＝旧 JSON 反序列化天然兼容（序列化走
   `ClashBarJsonContext`（`SubscriptionService.cs:39` 登记 SubscriptionInfo）＋
   `SubscriptionStoreJson.Options`；持久化载体已核实＝`SubscriptionService` 构造注入 `storeFilePath`
   （subscriptions.json，`SubscriptionModels.cs:13-17` 注释）——评审 M4 了结，原未确证项 1 收口）。
   退避规则照 Mac **min 语义**：失败 → `NextDue = now + min(15min, interval*3600)`（interval≥1h
   钳制下恒等 15min；L1 单测按 min 语义写——评审 M7）；成功 → `NextDue = now + interval`。
   `AddAsync` 的 upsert 只动 `Url/LastSuccessAt`（`SubscriptionService.cs:100-104`）——新字段
   天然保留，兼容面成立。
2. **调度器**（Avalonia `AppHost`）：新增 `_subscriptionAutoUpdateTimer`（60s tick，对齐 Mac
   `Task.sleep 60s`）→ tick 里扫「启用的、`AutoUpdateEnabled` 且 `now ≥ NextDue`」的订阅 →
   逐个走**既有刷新链**（复用 `RefreshSubscriptionCoreAsync`（`:2561`），标记 isAutoUpdate
   口径以区分手动统计）→ 更新 due 字段并落盘。
   **落盘 API（评审 I4——既有面无单记录更新方法，`_storeFilePath`/`_gate` 均私有）**：Core
   `SubscriptionService` 新增原子方法 `UpdateAutoUpdateState(fileName, lastAttemptAt, nextDueAt)`
   （同型 `lock(_gate)` 读改写整表落盘）；批 B 的 Core 改动面＝`SubscriptionModels.cs`＋
   `SubscriptionService.cs` 两文件（硬约束 1 已同步）。
   **线程模型（评审 I5——既有 timer 两形态并存）**：选 `System.Threading.Timer`（对齐
   `_proxyRefreshTimer`（:114）先例）＋回调内 `Dispatcher.UIThread.InvokeAsync` 进刷新链
   （`RefreshSubscriptionCoreAsync` 内含 UI 调用（`ShowInfoToast`/`AppendLog`），
   `ShowMessageAsync`（:2596-2600）已有 `Dispatcher.UIThread.Post` 依赖先例）；
   `SubscriptionService` 并发约束＝`_gate` 锁下线程安全。
   **并发去抖（评审 I4——Mac 有 in-flight 防抖，Windows 缺）**：补 in-flight 标志（对齐 Mac
   `refreshRemoteConfigFile` :265-267 `guard phase != .refreshing`）——自动 tick 与用户手动刷新
   同订阅并发时第二次调用早退。
3. **UI**：主窗口网络区订阅卡（`MainWindow.axaml:1401 SubscriptionSectionRoot`——Windows 无
   独立设置页，评审 M6 修正表述）导入区补「自动更新」勾选框（**默认勾选**，对齐 Mac 导入 UI
   默认 on＝BOSS 已拍 D1）＋「间隔（小时）」数字输入（`NumericUpDown`，Min 1）。**既有订阅的
   自动更新编辑入口＝决策点 D4（评审 M6：原选项 A 事实前提失实——订阅列表实为订阅卡内
   `ConfigFilesBox` ListBox（:1437 纯文件名行，无任何菜单/ContextMenu 先例），与代理 tab 的
   `ProxyProvidersRoot`（:285，mihomo provider 卡）是两个区域）**——修订后选项见 §3。
   本地化 zh/en 成对（key 形如 `ui.network.subscription.autoUpdate.*`——批 B/C 均须成对，
   评审 M1）。
4. **不新造第二条刷新管线**：自动更新复用手动刷新同一方法，只加参数区分口径（反例教训＝
   S2 退出链「不新造第二条退出路径」）。

**验收**：
- L1：due 判定／退避计算／间隔钳制抽纯函数（Core 或 VM 静态方法），单测覆盖：到期触发／未到期
  跳过／失败退避 `min(15min, interval*3600)`（含 interval=1h 与 6h 两态）／成功顺延 interval／
  interval<1 钳制；
- L2：模型 JSON roundtrip（旧 JSON 无新字段 → 默认值；新字段写读一致）＋调度 tick 扫描逻辑
  （注入 fake 订阅列表与 fake now——`ConnectionsPageViewModel` 已有 `Func<double> _now`
  fake-clock 注入先例）＋`UpdateAutoUpdateState` 原子性（并发写不丢字段）；
- L3：真机导入订阅（间隔设 1h）→「手动把 NextDue 改为过去」调试路径（评审 M8 操作序：
  **改 subscriptions.json 须在 app 停止时进行**（运行中会被 `SaveStoreNoLock` 覆盖）→ 重启 →
  等一个 60s tick）观察自动刷新发生；回执须含日志与订阅更新时间变化证据。

### 2.2 IL3QHB：连接页记住筛选与排序

**Mac 侧现状（对齐基准）**：`ConnectionsTabView.swift:10-15` 三 `@AppStorage` 键
（`transport_filter`／`sort_key`／`sort_direction`，含 pre-0.4.1 `sort_option` legacy 迁移）；
恢复 :74 `onAppear`；写入即存（:118-133）。**边界**：搜索词 `filterText` **不持久化**（仅 @Published）。

**Windows 侧现状（真缺口，评审 I1 行号重跑）**：`windows-avalonia/src/ClashBarX.Avalonia/
ViewModels/ConnectionsPageViewModel.cs:50-53` 四字段全内存（`:50 _filterText`＋`:51-53` 三态）；
`AppSettings`（`Persistence/AppSettingsStore.cs:17-38`）无对应字段；
`windows-avalonia/src/ClashBarX.Avalonia/AppHost.cs:3943-3969` `SetupConnectionsPage` 启动建 VM
一次（:3946，会话内保留、重启全丢）。

**修法设计**：
1. `AppSettings` record 扩三字段：`ConnectionsTransportFilter`（string，默认 `"all"`）、
   `ConnectionsSortKey`（string，默认空＝运行时映射默认键）、`ConnectionsSortDescending`
   （bool，默认 true）。**持久化值域（评审 M4 了结——两侧一一对应已核）**：存 Windows 枚举名
   `ToString()`（Pascal 形态），无效值回退默认（对齐 Mac `?? .default` 同型）；对应表＝
   TransportFilter `all/tcp/udp/other ↔ All/Tcp/Udp/Other`、SortKey `default/startTime/
   downloadSpeed/uploadSpeed/download/upload/total ↔ Default/StartTime/DownloadSpeed/UploadSpeed/
   Download/Upload/Total`；Windows `Default` 注释「保持内核序，不支持方向」＝Mac `supportsDirection`
   同语义——方向键仅对支持方向的 sortKey 生效（对齐 Mac toggleSortDirection 的守卫口径）；
2. `SetupConnectionsPage`（:3943）创建 VM 后**回填**三值；**写回路径选型（评审 M2）＝扩展
   AppHost 既有 PropertyChanged 观察器**（先例真实存在：`AppHost.cs:3962-3968` 观察
   `ShowsStatistics`/`StatisticsDimension`）——VM 零依赖改动，观察器回调里写 `AppSettingsStore`
   落盘（每次变更即时写，设置写盘已是既有模式，小件不加节流复杂度）；
3. **`_filterText` 不持久化**（对齐 Mac 边界——重启后搜索词清空、筛选与排序保留）；
4. 无 UI 新增（纯行为对齐）；无本地化新增。

**验收**：
- L2：三字段 roundtrip＋默认值（旧 JSON 兼容）＋无效值回退＋「filterText 不落盘」反证断言
  （保存后设置 JSON 里无该键）＋观察器路径的 setter→落盘链；
- L3：真机改筛选/排序 → 重启 → 状态保留；搜索词重启清空。

### 2.3 IL3QHH：配置 -t 预校验＋错误详情查看复制

**Mac 侧现状（对齐基准，评审 I2 重标——两条链拆分呈现）**：

| 环节 | 锚点 |
|---|---|
| 校验源 | `Sources/ClashBar/Services/CoreService.swift:273` `validateConfig`（:281 `["-d", dir, "-f", path, "-t"]`） |
| **链①启动/重启校验**（对 launch 产物） | `AppViewModel+RuleOverride.swift:72` `validateCoreLaunchConfig`（`+Lifecycle.swift:41,151` 调用） |
| **链②切换前校验**（对原文件） | `+LocalConfig.swift:47/:85` 调 `configValidationFailureDetails`（定义于 **`+Lifecycle.swift:313`**）→ `handleConfigValidationFailure`（**`:323`**——评审 I2：原稿误置于 +LocalConfig 语境且函数归属混编） |
| 详情弹窗 | `AppViewModel+Alerts.swift:62-85`：滚动区展示错误全文（:77 `setScrollableDetails`）＋「复制详情」按钮（:80-84 整段入剪贴板）＋geo 资源类失败附加提示(:87-94) |

**Windows 侧现状（真缺口，评审 I1 行号重跑＋M3 现状句修正）**：全仓 grep `"-t"` 零命中；
切换失败＝`windows-avalonia/src/ClashBarX.Avalonia/AppHost.cs:2772` `ApplySelectedConfigAsync`
的 catch **仅 `AppendLog(L("log.core.restart_failed", …))` 单行日志（:2811 附近），无 toast**
（toast 在调用方链路：导入 `:2387-2391`／订阅刷新 `:2583-2587`）；唯一逃生口＝日志页「复制
全部日志」（粗粒度）。

**修法设计**：
1. **校验方法**（Core `MihomoProcessManager` 加方法——协调席建议 D2）：`ValidateConfigAsync
   (launchPath, workingDirectory)` 起**一次性子进程** `mihomo -d <dir> -f <config> -t`（不落
   常驻进程），捕获合并 stdout/stderr 全文＋退出码；退出码 0 → 通过；非 0 → 返回全文
   （mihomo -t 输出含文件行号与错误描述）。进程复用既有 mihomo 二进制解析路径（与常驻内核
   同一可执行）。
2. **切换链前置（评审 I3：校验对象＝`launchPath` 实际加载物，非原 configPath）**：
   `ApplySelectedConfigAsync`（:2772）在 PUT /configs / StartAsync 之前先对 `ResolveCoreLaunchConfig`
   产物校验——原文件校验会让**生成版配置**（企业代理注入/TUN 改写，:2784-2792 generated 分支）
   的注入错误逃逸；generated 场景工作目录＝`Path.GetDirectoryName(launchPath)`（Mac 对齐物＝
   启动链 `validateCoreLaunchConfig(launch)`）。**校验失败短路**——不发起切换、不改变当前
   运行态（坏配置不落运行时），走详情展示路径；校验通过才继续既有切换链（零改动既有成功路径）。
3. **详情 UI**（Avalonia 无 ContentDialog 先例——自建 overlay，对齐项目既有卡形态）：
   `MainWindow.axaml` 内容层新增「配置校验失败」overlay Border（默认隐藏）：标题＋只读滚动
   `TextBox`（错误全文，等宽字体）＋「复制详情」按钮（`Clipboard.SetTextAsync`）＋「关闭」；
   触发由 AppHost 校验失败回调唤起。geo 资源类失败附加提示对齐 Mac :87-94（错误文本含
   `geoip`/`geosite` 载入失败特征时附「资源缺失」说明行）。
4. **本地化**：zh-Hans/en 成对（key 形如 `ui.dialog.configValidation.*`）。
5. 既有 toast 路径保留（成功/导入与订阅刷新的网络类错误仍走调用方 toast——校验失败才有
   详情面板，不混用）。

**验收**：
- L1：`ValidateConfigAsync` 对好/坏 fixture 配置的行为（好 → 通过零输出语义；坏 → 非空错误
  全文＋失败态；进程退出码传递）——fixture 用临时 YAML（含一个故意的语法错误）；
- L2：校验失败 → 详情文本/可见性/复制命令的 VM 级断言；
- L3：真机坏配置切换 → 详情面板显示全文（含行号）→ 复制按钮落剪贴板 → 关闭后重试好配置
  切换正常（短路不污染运行态）；**补「生成版配置（企业代理开）坏配置」场景**（评审 I3——
   校验对象为 launchPath 的实证）。

## 3. 决策点与裁定状态（**呈 BOSS，未拍不得自填**）

| # | 决策点 | 选项与建议 | 状态 |
|---|---|---|---|
| D1 | 订阅自动更新**默认值**（用户可见行为） | A. 对齐 Mac：导入 UI 默认勾选（模型默认关，UI 默认开）；B. 两层都默认关 | **已拍（BOSS 2026-12-19）：A——导入 UI 默认勾选，双平台行为一致** |
| D2 | 校验方法落点（技术形态） | A. Core `MihomoProcessManager` 加方法（路径解析复用既有）【协调席建议】；B. Avalonia Services 新 `ConfigValidator` 类（Core 零改动） | 协调席建议 A，评审环核 |
| D3 | 订阅 tick 周期 | Mac 60 秒——直接对齐（知会） | 知会 |
| D4 | 既有订阅的自动更新编辑入口（UI 形态，评审 M6 修订后重呈——原选项 A 前提失实：订阅列表＝订阅卡内 `ConfigFilesBox` ListBox（`MainWindow.axaml:1437`，纯文件名行无菜单先例），与代理 tab 的 `ProxyProvidersRoot`（:285）是两个被原稿混同的区域） | A. `ConfigFilesBox` 行**新造** ContextMenu（右键「自动更新开/关」）；B. 行内开关；C. 仅导入时设置 | **已拍（BOSS 2026-12-19）：A——右键菜单（新造 ContextMenu 形态）** |
| D5 | 详情 overlay 形态 | 自建内容层 overlay 卡（对齐项目既有卡形态；BOSS 可要求改独立 Window） | 知会可否 |

## 4. 施工批次（三件独立提交，任一件可单独回滚）

- 批 A（IL3QHB 连接页记忆）：最小件先行——AppSettings 扩三字段＋回填＋写回＋L2/L3；
- 批 B（IL3QH9 定时订阅更新）：模型扩展＋调度器＋UI＋L1/L2/L3；
- 批 C（IL3QHH 配置预校验＋详情）：校验方法＋切换链短路＋详情 overlay＋本地化＋L1/L2/L3。

施工席＝小T（Windows 施工）；验证席＝小Y（BOSS 2026-12-18 口令的换手格局延续）；
协调席终核合入＝小M。

## 5. 验收口径（三层，缺一不可）

L1＝驱动提取出的 internal 纯逻辑（`InternalsVisibleTo` 先例）；L2＝VM/模型级（含 JSON 兼容）；
L3＝真机（隔离数据根先例＋`CLASHBARX_DATA_ROOT`）。用例数以实跑锁数（施工席本机双套件
Release 口径，GitHub CI 触发不追照 BOSS 既有口令）。

## 6. 硬约束

1. 改动面：批 A/C＝`windows-avalonia/**`；批 B＝`windows-avalonia/**`＋`windows/src/ClashBarX.Core`
   **两文件**（`Subscriptions/SubscriptionModels.cs` 扩字段＋`Subscriptions/SubscriptionService.cs`
   新增 `UpdateAutoUpdateState` 原子方法——评审 I4 如实记入）；**WPF 轨五路径与 macOS
   `Sources/Tests/Scripts` 零触碰**。**冻结轨共享面记档（评审 M5）**：`windows/src/ClashBarX.App/
   App.xaml.cs:2798/2921/2933/2939` 经 Core 平行消费 `SubscriptionInfo`——扩字段对 WPF 轨＝STJ
   「未知字段忽略＋构造参数默认值」机制（AppSettings 先例同型），**序列化行为面共享兼容、
   冻结轨文件零触碰**，行为不变；
2. 零压制（NoWarn/SuppressMessage/ruleset/.editorconfig/丢弃式 `_=`）；
3. 用例数与断言强度不得下降；新逻辑必须有新单测（含反证断言）；
4. 本地化 zh-Hans/en 成对（**批 B 与批 C 均新增 key**——评审 M1 修正：批 B 有「自动更新」
   勾选框与间隔输入）；
5. 自动更新不得新造第二条刷新管线（复用既有链加口径参数）；并发去抖必须有（in-flight 标志）；
   校验失败不得落运行态（短路）。

## 9. 基线事实锚点表（供评审抽验；评审 I1 修订＝Windows 侧一律「全路径＋行号＋方法名」三重标识，
行号按 integration HEAD 重跑）

| 事实 | 锚点 |
|---|---|
| Windows 订阅模型无 autoUpdate 字段 | `windows/src/ClashBarX.Core/Subscriptions/SubscriptionModels.cs:7-11`（record SubscriptionInfo 四字段；:13-17 SubscriptionStore＝subscriptions.json） |
| Windows 刷新仅用户触发 | `windows-avalonia/src/ClashBarX.Avalonia/AppHost.cs:2521 OnSubscriptionRefreshRequested`／`:2545 OnSubscriptionRefreshAllRequested`→`:2561 RefreshSubscriptionCoreAsync` |
| Windows 全部 timer 无一服务订阅 | `windows-avalonia/src/ClashBarX.Avalonia/AppHost.cs:102 _configDebounceTimer`／:114 _proxyRefreshTimer／:119 _mihomoLogFlushTimer／:129 _rulesRefreshTimer |
| Windows 订阅 UI 卡位置 | `windows-avalonia/src/ClashBarX.Avalonia/MainWindow.axaml:1401 SubscriptionSectionRoot`（:1423 SubscriptionUrlBox；订阅列表＝:1437 ConfigFilesBox ListBox 纯文件名行） |
| 连接页四内存字段 | `windows-avalonia/src/ClashBarX.Avalonia/ViewModels/ConnectionsPageViewModel.cs:50-53` |
| AppSettings 无连接筛选字段 | `windows-avalonia/src/ClashBarX.Avalonia/Persistence/AppSettingsStore.cs:17-38`（record；:16 注释「新字段带默认值以兼容旧 JSON」） |
| 既有 PropertyChanged 观察器先例 | `windows-avalonia/src/ClashBarX.Avalonia/AppHost.cs:3962-3968`（观察 ShowsStatistics/StatisticsDimension——批 A 写回路径选型依据） |
| SetupConnectionsPage 建 VM 一次 | `windows-avalonia/src/ClashBarX.Avalonia/AppHost.cs:3943-3969`（:3946 建 VM） |
| Windows 全仓无 `"-t"` | grep 零命中（立件实证） |
| 切换失败仅日志单行无 toast | `windows-avalonia/src/ClashBarX.Avalonia/AppHost.cs:2772 ApplySelectedConfigAsync` catch→:2811 附近 `AppendLog` 单行；toast 在调用方（:2387-2391 导入／:2583-2587 订阅刷新） |
| Mac 三键 @AppStorage | `Sources/ClashBar/Views/MenuBar/ConnectionsTabView.swift:10-15`（三键＋legacy sort_option） |
| Mac 校验参数形态 | `Sources/ClashBar/Services/CoreService.swift:281` `["-d",…,"-f",…,"-t"]` |
| Mac 启动链校验 | `Sources/ClashBar/ViewModels/AppViewModel+RuleOverride.swift:72 validateCoreLaunchConfig`（+Lifecycle.swift:41,151 调用） |
| Mac 切换链校验与详情 | `+Lifecycle.swift:313 configValidationFailureDetails`／`:323 handleConfigValidationFailure`（+LocalConfig.swift:47/:85 调用）；详情弹窗 `+Alerts.swift:62-85` |

## 10. 未确证项（诚实记档，施工前核；评审后收窄）

1. ~~订阅持久化载体~~（评审 M4 **已了结**＝`SubscriptionService` 构造注入 `storeFilePath`
   （subscriptions.json，`SubscriptionModels.cs:13-17`）＋序列化走 `ClashBarJsonContext`
   （`SubscriptionService.cs:39`）——已写入 §2.1 修法 1）；
2. ~~排序/筛选值域映射~~（评审 M4 **已了结**＝两侧一一对应表已写入 §2.2 修法 1）；
3. mihomo `-t` 在 Windows mihomo.exe 上的输出格式（行号格式与 Mac 同源——真机 L3 前先跑
   一次坏配置确认输出可解析展示）；
4. 订阅自动更新的「上次更新时间」展示位（Windows 订阅列表当前显示什么字段——UI 范围核）。

## 11. 评审处置记档（第 1 轮，2026-12-19，review-worker 深度评审 verdict: with fixes）

评审员抽验 25 锚点（Mac 侧全真；Windows 侧行号系统性漂移由其重跑修正）。处置：
**C1**（Mac 内存流漏后台分支）→ 采纳，MEMORY 稿 §2.2 两处同改＋D4 知会修订＋L2 补断言；
**I1**（Windows AppHost 锚点漂移）→ 采纳，全文与 §9 重标三重标识；**I2**（Mac 校验链归属
混编）→ 采纳，§2.3 两条链拆分；**I3**（校验对象未定义）→ 采纳，＝launchPath＋L3 补生成版
场景；**I4**（落盘 API 缺＋并发去抖缺）→ 采纳，补 `UpdateAutoUpdateState` 原子方法＋
in-flight 标志＋硬约束改动面如实；**I5**（线程模型）→ 采纳，`System.Threading.Timer`＋
`Dispatcher.UIThread.InvokeAsync`；**I6**（Windows 通知形态决策）→ 采纳，升格 MEMORY 稿
决策点 D5 呈 BOSS；**I7**（SettingsTab 虚构）→ 采纳，改 SystemTabView.swift:631；**I8**
（开关生效链）→ 采纳，§2.3 补同型触发链；**I9**（计数清零/窗语义）→ 采纳，状态机规格补
两条；**I10**（L3 注入路径不存在）→ 采纳 a 方案（CLASHBARX_MEMORY_GUARD_FAKE，Debug-only）；
**M1-M8** → 全采纳（本地化批 B/C／写回路径选型＝观察器／现状句修正／M4 两项未确证直接了结／
WPF 共享面记档／D4 前提修正重呈／去抖口径与 min 退避／L3 操作序）。
**无技术反驳项**——评审 25 锚点抽验与全仓核查证据均经协调席抽查（C1/I1/I2/I7 四处亲核）
属实。两稿修订后**尚余两项待 BOSS**：PARITY D4（修订重呈）＋MEMORY D5（新增）。

**终核更正记档（2026-12-19，施工后协调席核）**：评审 M6「ConfigFilesBox 无任何菜单/
ContextMenu 先例」**失实**——`MainWindow.axaml.cs:633 BuildConfigItemMenu` 既有（code-behind
构建订阅行 ContextMenu:615 挂接，评审员只查了 XAML 未查 code-behind——与 S1「改 VM 发通知
须核 AXAML 绑定」同族教训：查 UI 形态须 cross-check code-behind 装配）。小Y 施工时如实呈报
该不符并按 BOSS 决策意图（右键菜单）在既有 `BuildConfigItemMenu` 上扩「自动更新」项——处置
正确。D4 拍板（右键菜单）不受影响；本记档为稿事实层更正。

---
*版本号已拍（v1.3.2，BOSS 2026-12-19）；里程碑 due_on、发版令时点归 BOSS。*
