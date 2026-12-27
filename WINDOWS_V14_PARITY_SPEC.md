# ClashBarX v1.4.0 Windows 侧对齐批任务书（W1~W7＋W9）

版本：r2（2026-12-27 评审-处置闭环完成）　作者：小M（协调席）　施工：小Y　验收：协调席终核→BOSS 真机
状态：**已定稿可派工**——r1 经 review-worker 评审（verdict APPROVE_WITH_FIXES：2 P1＋8 P2），逐条实核处置完成（见 §10 台账）：2 P1 全采纳修复，8 P2 中 6 采纳、2 技术性驳回（附实核证据）。

## 0. 背景与单源

- **单源**：`CLASHBARX_V14_FEATURES_SPEC.md`（r4）§2 Windows 件拆＋本任务书。本任务书把 r4 §2 的范围级条目展开为派工级锚点与验收口径；冲突时以 r4 §2＋§3 决策点为准。
- **锚点来源**：2026-12-27 Windows 侧勘察（explore-worker，95 步 find/grep/git --follow 实证）。所有「现状」行号为该时点 HEAD 实锚，施工中发现漂移时按符号名重新定位并回执注明，不得照抄行号硬改。
- **双轨铁律**：`windows-avalonia/`＝Avalonia 发货轨（装配根 `AppHost.cs`）；`windows/`＝WPF 冻结轨，**不施工、不改测试**。唯一例外见 W5（Core 双轨共享的解码层语义变化波及冻结轨，接受——冻结轨不在 CI、不发版）。
- **Mac 参照**：Mac 件A~I 已在本仓工作区落盘（未提交，随 v1.4.0 入库）。本任务书每件给出 Mac 参照文件与符号；平移语义对齐 Mac 终稿，实现按 C#/Avalonia 习惯。

## 1. 目标与非目标

目标：Windows 侧获得与 Mac 件A/B/C/D/E/F/H/I 对等的能力面——跨机护栏、配置稳定域、网络恢复、远程模式、连接全量、测速域、进程覆写、退出清理语义。

非目标：
- W8 Helper（Mac 专属特权守护）不适用 Windows。
- 远程模式不新增远程管理面（机器增删改已有 RemoteMachineManagerView），只补运行态能力。
- 冻结轨（WPF）不修任何缺陷、不补任何能力。
- 不改 CI 工作流结构（release-both.yml 的双 dotnet test 步已覆盖）。

## 2. 硬约束（施工纪律，缺一不可）

1. **零警告零压制**：Release 构建任何 warning 零命中；禁 NoWarn/pragma 压制（NU1701 历史口径除外，本批不应新增）。
2. **测试对等**：每件 L1 单测随代码落盘；Core.Tests＋Avalonia.Tests 双套件全绿（基线 596＋406 执行数，只增不减——新增 Theory 展开数以实跑为准回执注明）。
3. **本机不跑 dotnet**：Mac 协调席无 dotnet SDK；构建与测试实证由你回执（贴命令与结果原文）＋CI 双 job 绿双证。
4. **AOT 兼容**：Avalonia 轨走 NativeAOT——YamlDotNet 用法必须落在既有三处先例形态（YamlStream 通用图＋assignAnchors:false），新序列化面先查 `TunPolicyNormalizer.cs:32-81` 模式；禁反射式新面。
5. **失败如实上抛**：合成/校验失败不许静默降级回原配置（对齐 Mac「不悄悄退回原配置」口径）。
6. **Core 改动先想双轨**：Core 是双轨共享（冻结轨 ProjectReference 指过来）。改 Core 公共面时 grep 冻结轨调用点确认不破坏编译（冻结轨不跑 CI，但编译坏会挡你本地 build——若冻结轨编译坏，修到能编译即可，不改其行为）。
7. **凭据不入仓**：控制器地址/secret/订阅 URL 一律占位符；测试用假值。

## 3. 逐件施工单（按 W 序号；施工顺序见 §4）

### W1 跨机数据污染防护

**现状**（勘察实锚）：
- 单实例 `_apiClient`（AppHost.cs:1054 构建）；切机链 `SwitchMachineTargetAsync`（AppHost.cs:3329）仅 `UpdateCredentials`（:3368）原位换凭据——`MihomoApiClient.cs:223 SnapshotCredentials` 每请求快照，WS 工厂闭包引用同一 client，重连自然跟随新目标。
- **缺口一（无失效语义）**：in-flight 请求可落旧机数据，全仓无 generation/epoch 护栏。
- **缺口二（Avalonia 比冻结轨弱）**：切机后不重启流不清数据——`_streams.CancelAll`／`Groups.Clear`／`Rows.Clear`／`Connections.Clear` 在 AppHost.cs 零命中；冻结轨有 `ClearPresentationForTargetSwitch`（App.xaml.cs:1126-1144：CancelAll＋四流重启＋清空）可作形态参照。旧机 WS 存活期间旧数据持续落 UI。
- **缺口三**：探测超时 1s（Core/Remote/RemoteMachineStore.cs:27 ProbeTimeout）。

**目标/改动点**：
1. 切机（SwitchMachineTargetAsync）时：CancelAll＋清空流量/内存/连接/日志/代理组呈现（移植冻结轨形态到 AppHost），再对新目标重建流。
2. 流回调加世代护栏：对齐 Mac A4（`client === apiClient`）——C# 侧用 client 引用相等或世代 long（推荐世代计数器，Interlocked.Increment，回调捕获启动时世代、落 UI 前比对）；至少覆盖 traffic/memory/connections/logs 四流回调与组刷新回调。
3. `RemoteMachineStore.ProbeTimeout` 1s→4s（对齐 Mac A14a probeTimeoutInterval=4）。
4. `MihomoApiClient` 加世代或快照比对辅助（供护栏用），不改 PooledConnectionLifetime 等既有行为。

**Mac 参照**：AppViewModel.swift（apiClient=nil 三时机）、AppViewModel+Polling.swift（`client === apiClient` 护栏 15 处）、AppViewModel+Streams.swift（onDisconnect 远程归零）。

**验收**：
- L1：流世代护栏单测（旧世代回调不落 UI）＋ProbeTimeout==4 断言；复用 TestInfrastructure/FakeWebSocketConnection＋StubHttpMessageHandler。
- L3：真机切机往返，观察面板数据归属与旧数据残留。

### W2 配置稳定域 Core 件

**现状**：
- 签名门：`Core/Config/ConfigReloadGate.cs:4` `ConfigFileSignature(DateTime LastWriteTimeUtc, long Length)` 二元组；:34 UpdateBaseline、:40 TryConsumeChange；防抖 350ms（AppHost.cs:3451）。
- 写入：`Core/Subscriptions/SubscriptionService.cs:341 WriteConfigData`（.tmp＋Move 原子写）——无写入登记。
- 预校验链已有（Avalonia 独有优势）：AppHost.cs:3040 mihomo -t；:3068 组装链失败回落原文件。
- **零实存**：last-good 回滚、端口 bind 预检、写句柄检测、空文件静默期、导入深度校验（现状仅「proxies:」子串 :312）、API 错误分类细类（MihomoApiException.cs:23 无 HTML-200/401-403）。

**目标/改动点**：
1. `ConfigFileSignature` 补 fileNumber（st_dev/st_ino 的 Windows 等价——`FILE_ID_INFO` 或 `GetFileInformationByHandle`，落 Core 工具类）；防抖 350→1000ms 对齐 Mac B1。
2. 新增 Core 文件 `ConfigWriteLedger`（recordConfigWrite 语义）：自有写入登记（路径＋签名＋时间），监听事件命中登记路径时按「自写→更新基线」处理，消除自写触发重载。
3. 新增 Core 文件 `LastGoodConfigStore`（对齐 Mac AppViewModel+ConfigRecovery.swift）：readLastGood/saveLastGood/discardLastGood/restoreConfig；三条护栏一条不少——当前字节≠失败版本拒绝回滚、rejected-<uuid>.yaml 归档、重解析点/junction 与父目录逃逸防护（Windows 形态＝`FileAttributes.ReparsePoint` 拒绝＋目标路径规整后前缀校验）。
4. 空文件静默期（15s）＋启动静默：对齐 Mac ConfigMonitoring（1s debounce＋15s 空文件不告警）。
5. 端口预检：`MihomoProcessManager.StartAsync` 开头（MihomoProcessManager.cs:99 前）加 external-controller bind 预检（`Socket`＋`SO_REUSEADDR` 等价）——解析失败/占用分类报错，不发送凭据。
6. 写句柄检测：启动前探测配置文件是否被占用（`FileStream` 独占试开，指数等待 1→8s），对齐 Mac hasOpenHandle。
7. 导入校验强化（SubscriptionService 校验入口）：BOM 剥离＋HTML/JSON 探测（`<!DOCTYPE`/`<html`/`{` 起始判定）对齐 Mac validateImport。last-good 写入的并发安全：Windows 侧既有 .tmp+Move 原子写已覆盖（Mac 侧 NSFileCoordinator 语义在 Windows 无对等物也不需要——写入面单一）。
8. API 错误分类：MihomoApiException 加 401/403 专类＋HTML-200 invalidResponse（body 前缀探测）。

**Mac 参照**：AppViewModel+ConfigMonitoring.swift（ConfigFileSignature/recordConfigWrite/hasOpenHandle/isStable）、AppViewModel+ConfigRecovery.swift（LocalConfigRevision/restoreConfig 三护栏/prepareRecoveryDirectory）、CoreService.swift checkControllerPort。

**验收**：
- L1：last-good 三护栏各一测＋symlink/junction 拒绝＋HTML 拒绝＋JSON/YAML 接受＋端口预检分类；登记防自写重载。
- L3：真机模拟坏配置启动失败→自动回滚上次可用；编辑器占住文件时启动等待后成功。

### W3 网络恢复三段式

**现状**：整体零实存——`NetworkChange/NetworkAvailability` 双轨全零；启动链 `StartCoreAtStartupAsync`（AppHost.cs:976）内失败仅 `NoteLaunchRestoreCoreFailure()` 记账即止（调用点 :987/:998/:1013/:1018，实现 :1668），无重试——连固定重试都没有。
可复用：冻结轨守护探测 `ProbeViaCoreProxyAsync`（AppHost.cs:2436 已接线同名）——经混合端口对 204 URL 发 HEAD 的形态；`Core/Proxies/ProxyBoardService.cs:60 RefreshProvidersAsync`。

**目标/改动点**：
1. Core 新增 `NetworkRecoveryProbe`（直连探测，gstatic generate_204/captive.apple.com 双端点，204 或 200+Success 判定——对齐 Mac NetworkRecoveryProbeTests 三用例语义）。
2. Core/Avalonia 新增三段式状态机（对齐 Mac AppViewModel+NetworkMonitoring.swift）：①直连探测成功→②核内验证（`GET /proxies/DIRECT/delay` proxyDelay）→③refreshRecoveredCore（providers 刷新＋全组测速）。3 批重试→直连复验→放弃并落 partial_recovery 终态。
3. `NetworkChange.NetworkAvailabilityChanged` 订阅（Avalonia 调度线程注意）：断网→停核＋停流；恢复→三段式。
4. 启动失败重试入口：StartCoreAtStartupAsync 失败后按三段式意图排队（startAttempts≥5 清意图，对齐 Mac）。
5. 测速全超时联动（与 W6 共建）：TestAllGroupsAsync 全组超时→触发三段式（对齐 Mac scheduleAutoStartForNetworkRecoveryIfNeeded）。

**Mac 参照**：AppViewModel+NetworkMonitoring.swift（scheduleAutoStartForNetworkRecoveryIfNeeded :105/refreshRecoveredCore :192/verifyCoreConnectivity :208/canResumeAfterNetworkLoss :225）、Services/NetworkMonitorService.swift:51 NetworkRecoveryProbe。

**验收**：
- L1：探测判定三态（204 成/200+Success 成/其他败）＋3 批→partial_recovery 终态状态机测试；复用 FakeTimeProvider＋ManualDelayController。
- L3：真机断网→面板停轮询；恢复→自动回核＋providers 刷新。

### W4 远程模式补全

**现状**：
- 远程目标链路已齐：MachineTarget/IsRemoteTarget/UpdateCredentials/探测（RemoteMachineStore.cs :27 1s/:30 5s/:213 generation）/只读联动 `ApplyRemoteReadonlyState`（AppHost.cs:3319）。
- **远程是纯只读**：内核操作整组禁用；Endpoint 26 工厂（MihomoEndpoint.cs:96-147）无 Restart。
- 切远程本地核照跑（AppHost.cs:3380 仅日志＋toast）；切回仅当未运行才补启（:3375）；无会话快照。
- 远程设置无缓存（`_coreSettingsLoaded` 单 bool :3370）；CoreSettings PATCH 无远程 guard（:2223）。

**目标/改动点**：
1. **形态对齐 Mac**：引入 StartupMode（local/dashboard）持久化键——纯远程模式（dashboard）启动时不启本地核；普通切机预览不停本地核（现状行为保留）。停核走 W2 端口预检语义前的正常 stop 链。
2. 会话快照 `LocalSessionState`（wasRunning/configName/settings/systemProxyEnabled/tunStack/selections）：切 dashboard 前捕获＋落盘；切回恢复（启动核→恢复开关→恢复节点选择）。对齐 Mac AppViewModel+RemoteMachine.swift（setAppMode/captureLocalSession/resumeLocalSession/stopLocalRuntimeForRemoteMode——stop 失败要阻断切机）。
3. 远程内核操作：MihomoEndpoint 加 `Restart`（POST /restart）＋URLBuilder 对应；`RemoteCoreAction{Reload,Restart}`（AppHost 层）：reload=PUT /configs?force=true 空路径；restart 前确认弹窗＋waitForRemoteCore（25s 轮询 /version＋/configs，500-599/URLError 重试）；错误分类横幅（401 auth_failed/403 forbidden/invalidResponse/404,405 unsupported/timedOut）——对齐 Mac AppViewModel+RemoteCore.swift。
4. 远程端口编辑草稿：CoreSettingsViewModel 加远程分支（读 /configs 端口→草稿→PATCH→回读比对清草稿）；对齐 Mac remotePortEdits/ProxyPortKey。
5. 远程设置缓存：per-machine 缓存（机器 id→EditableSettings 等价快照），切机时挂起/恢复。
6. `ApplyRemoteReadonlyState` 换挡：远程目标下禁用「本机启停」组，启用「远程 reload/restart」组。

**Mac 参照**：AppViewModel+RemoteMachine.swift（LocalSessionState/setAppMode :20/captureLocalSession :41/resumeLocalSession :62/stopLocalRuntimeForRemoteMode :110）、AppViewModel+RemoteCore.swift（RemoteCoreAction/requestRemoteCoreAction :35/waitForRemoteCore :125）、AppViewModelTypes.swift ProxyPortKey。

**验收**：
- L1：LocalSessionState 编解码往返＋Endpoint Restart 构造＋waitForRemoteCore 超时分类＋端口草稿幂等。
- L2：CoreSettingsViewModel 远程草稿逻辑 VM 级测试。
- L3：真机纯远程模式重启 App 不启本地核；切远程→切回→手选节点与开关恢复回归。

### W5 连接列表远程全量

**现状**：解码层 `Core/Models/ConnectionsSnapshot.cs:18 RetainedConnectionLimit=120`＋FromJson 循环内截断（:42-53，totalCount 全量保留）；UI 层 `ConnectionsPageViewModel.cs:41 RetainedRowLimit=120`、:287 badge `min(total,120)`、:356 Take(120)。

**目标/改动点**：
1. Core：解码加 `retainedConnections(forDashboard:)` 等价——远程目标全量保留、本地 prefix(120)（**上游有意设计：本地不放开**，Mac Connection.swift:4/:45 对齐）。
2. Avalonia：ConnectionsPageViewModel 按目标分岔取数；badge 用真实 total。
3. 统计链（若有按 visible 统计的）确认统计口径不吃截断（对齐 Mac ConnectionStatisticsService 用全量）。

**Mac 参照**：Models/Connection.swift（retainedConnectionLimit :4/retainedConnections(forDashboard:) :45）。

**验收**：L1 解码分岔测试（远程 150 条全保留/本地 150 条保留 120）；Core 改动后冻结轨编译过。

### W6 测速域

**现状**：失败判定仅 HTTP 503/504（Core/Proxies/ProxyBoardService.cs:33 DelayTestFailureStatusHints）；组测 :192-197／单节点 :228-232 失败记 0；TimeoutException（MihomoApiClient.cs:159-163）测速层不接；无 408、无 message timeout、无 401/403/404 排除；展示 `FormatDelay`（ProxyPageViewModel.cs:772）0→timeout 文案已有。

**目标/改动点**：
1. `isTestFailure` 三态（对齐 Mac Log.swift:75-81）：异常类型 TimeoutException 或 HTTP 504/408 或 message 含 timeout/delay test——**排除 401/403/404**（这些是配置错误不是测速失败，显示错误码而非 0）。
2. 组测/单节点两处消费点接三态（记 0 仅限「真超时」，错误码透传）。
3. ProxyDelaySample 延迟样本去重（对齐上游 mihomo API 的 delay history 三元组 delay/time/startedAt——Mac DelayMeasurement 仅 value:Int? 单值解码〔Log.swift:44〕，Windows 引入三元组须同步把 `FlexibleJson.DelayHistory` 扩为双形解码：现有 int 数组＋新增字典数组，否则解码抛错）；board 回填链（ProxyBoardService.cs:279-296）接样本模型。
4. 全超时联动 W3（见 W3-5）。

**Mac 参照**：Models/Log.swift DelayMeasurement.isTestFailure :75-81、AppViewModel+Proxy.swift :247/:344 消费点。

**验收**：L1 isTestFailure 真值表（timeout/504/408 成；401/403/404 败；普通 500 败）＋样本去重。

### W7 进程覆写（独立项，最后批）

**现状**：纯绿地（PROCESS-*/进程枚举/事务层全零）；组装链四段成熟：AppHost.cs:2861 `ResolveCoreLaunchConfig`＝合并 :2868→规则覆写 :2902→corp :2914→tun :2915。YamlDotNet 18.1.0 已在 Core.csproj（唯一 PackageReference）；模式先例 `Core/Tun/TunPolicyNormalizer.cs:32-81`。/rules 读回底座＝`Core/Rules/RulesBoardService.cs:32`。

**目标/改动点**（量级分解对齐 r4 §2）：
1. **进程枚举**（约 150 行）：Win API 枚举（`EnumProcesses`＋`QueryFullProcessImageName`），对齐 Mac `Services/ProcessChoices.swift` 的 proc_listallpids 语义；输出 pid＋路径。
2. **账本与存储**（对齐 Mac Models/ProcessOverrides＋ProcessSource＋ProcessStorage）：进程规则账本（PROCESS-* 条目＋注释＋启停），JSON 持久化到运行数据目录。
3. **合成引擎**（约 600 行，YamlDotNet 通用图）：账本条目**前插到 rules 段最前**——D2 已拍最高序位（压手写 prepend 与订阅原规则，对齐上游前插语义）；接驳点＝ResolveCoreLaunchConfig 链，序位在规则覆写产物之后、tun 段之前（与 Mac prepareCoreLaunchConfig 链尾口径一致：corp 不写 rules，账本前插由引擎保证）；产物落 state 目录 .tmp＋Move 原子写（同链既有形态）；解析失败阻断不降级。
4. **两段式确认事务**（约 300 行，平移 `Services/CoreRuntimeState.swift`）：CoreRuntimeState{schemaVersion,bootIdentifier,pid,processStartTime,binaryPath,configPath,configFingerprint,controller}＋Evaluator.resolve＋Store(load/save/invalidate/confirm)——**D1 已拍：崩溃安全事务完整移植，砍降级绝对不许**。集成点：MihomoProcessManager.StartAsync 成功后写 state→ readiness 后读回核验（/rules 含账本条目＝fail-closed，缺失即 invalidate 并告警）→confirm；重载/停止 invalidate。
5. **进程终止经 Helper 语义**：Mac 经 ProxyHelper terminateProcess；Windows 无特权 daemon——用 `Process.Kill`＋`processStartTime` 校验防 PID 复用误杀（对齐 Mac CoreProcessIdentity 的 startTime 语义），枚举与终止同工具类。
6. **UI 三页**（约 500 行）：SystemTab 入口卡＋Editor（规则行编辑）＋Panel（账本列表）＋Picker（进程选择，接枚举）；AXAML 形态对齐既有 SettingsPage 组件风格；禁用门控对齐 Mac（canSwitchMachine 等价）。
7. **测试**：合成引擎（前插序位/锚点保留/坏 YAML 阻断）＋事务（invalidate/confirm/fingerprint 漂移）＋枚举（假数据注入）——约 30 用例；1640 行上游集成测试**不平移**（上游针对其启动链，我库按 ResolveCoreLaunchConfig 链路重写核心用例）。

**Mac 参照**：Services/CoreRuntimeState.swift（全文件 124 行逐符号）、ProxyHelperShared/CoreProcessIdentity.swift（startTime 防复用语义）、Models/ProcessOverrides 三件（worker 平移自上游 3ec72ab9，随 v1.4.0 入库）、ViewModels/AppViewModel+ProcessOverrides.swift（等价 VM 语义：draft/revision/saveProcesses/verifiedProcessRules/confirmProcessRules）、Services/ProcessChoices.swift（进程枚举 proc_listallpids 语义）。

**验收**：L1 合成前插序位＋事务三态＋坏 YAML 阻断；L2 VM 草稿/保存流程；L3 真机加账本条目→启动→/rules 读回含条目→面板显示进程规则→fail-closed 场景（手工篡改账本指纹）告警。

### W9 退出清理语义

**现状**：Dispose 链 AppHost.cs:4541-4544 在 `_systemProxy?.ExpectedTarget != null` 条件下 `_systemProxy.Disable()`，**结果不落任何 key**（ExpectedTarget 恰是 managedSystemProxy 前提的近似物，W9 实施不受影响）；reader 侧状态机 `Core/SystemProxy/SystemProxyLaunchRestore.cs:4-9 ShouldPendRestore(autoEnableOnLaunch || quitStateWasEnabled)`＋:45-115 纯逻辑机＋消费链 AppHost.cs:1624-1696 已与 Mac 同构；开关翻转即写 AppSettingsStore（:1756/:1766）；卸载兜底 `SystemProxyCleanup.cs:14-61`（--cleanup-proxy 六要素匹配 SystemProxyLastServer）。

**目标/改动点**：
1. AppSettings 加清理结果 key（对齐 Mac D4 终稿口径）：退出时 Disable **成功且此前有 managedSystemProxy 前提**才记 true；失败/无前提记 false（或清键）。**失败判定口径（Windows Disable 为 void）＝catch 注册表写异常，或写后读回 `ProxyEnable != 0` 视为失败，两者择一实现并在回执注明**。
2. reader（EvaluateLaunchRestoreAtStartup :1629-1633）改读清理结果 key：true→恢复意图；false→不恢复——与 ShouldPendRestore 的既有两条件并存（对齐 Mac Lifecycle:545 reader 同构形态）。
3. **与 SystemProxyCleanup 协调**：清理结果 key 只影响启动恢复语义，不动 --cleanup-proxy 六要素兜底；远程目标态退出不清（D12 对齐——现状远程裁定已在兜底实现）。

**Mac 参照**：AppViewModel+Lifecycle.swift shutdownForTermination writer（cleared 落 key）＋reader :545。

**验收**：L1 状态机真值表（成功+前提→true；失败→false；远程→不清）；L3 真机开代理退出→重装启动恢复；强杀进程退出→不恢复（残留由 --cleanup-proxy 收）。

## 4. 施工批次与顺序

单 owner 串行，批次按依赖排：
- **批 W-A**（基建先行）：W1（护栏＋切机清数据，解锁后续件的远程安全面）→ W2（稳定域 Core 件，W3/W7 依赖其端口预检与签名）。
- **批 W-B**：W5＋W6（小件，纯 Core 为主）→ W9（小件）。
- **批 W-C**：W3（网络恢复，联动 W6 全超时）→ W4（远程模式补全）。
- **批 W-D**：W7 进程覆写（最大独立项，依赖 W2 事务/签名经验）。
- 每批回执（改动清单＋测试实跑原文＋锚点漂移说明）→协调席终核→下一批。

## 5. 验收口径

- **L1**：每件单测随批落盘，双套件全绿（实跑原文贴回执）。
- **L2**：VM 级测试（W4 草稿/W7 账本 VM）。
- **L3**：小Y 真机按各件 L3 条目跑一遍＋截图/日志取证；协调席源码级终核（对照 Mac 参照符号逐条）。
- **CI**：release-both.yml build-windows job 双 dotnet test 绿＋Avalonia 产物质检（portable/installer/sha256）。
- 全批完成门槛＝零警告零压制＋基线只增不减＋Mac 对齐符号清单逐条有落点（§3 各件 Mac 参照）。

## 6. 回滚方案

- Core 改动按文件级小步提交；任一件 CI 红则该件单独 revert，不带塌其他批（批间依赖已按 §4 排序隔离）。
- W7 若真机 fail-closed 误伤（/rules 读回缺失频发），临时降级路径＝只告警不阻断启动——**须回执呈协调席批准后启用，禁先斩后奏**。

## 7. 派工与边界

- 施工＝小Y；验收＝协调席（小M）终核→BOSS 真机。
- 决策不在施工席：如遇任务书未覆盖的取舍（如新决策点、量级失控），停下呈报协调席，不得自行拍板。
- Gitee 议题：v1.4.0 里程碑立后挂件；施工回执贴对应 issue。
- 单源更新：锚点漂移时回执注明并建议稿补丁；协调席统一改稿，施工席不直接改本任务书与 r4 稿。

## 8. 基线事实锚点表（勘察实证，供评审抽验）

| # | 事实 | 锚 |
|---|---|---|
| B1 | Avalonia 装配根＝AppHost.cs（4552 行，2026-12-12 起） | windows-avalonia/src/ClashBarX.Avalonia/AppHost.cs；git --follow 首提交 5f97a8d |
| B2 | Core 双轨共享 | windows-avalonia/src/ClashBarX.Avalonia/ClashBarX.Avalonia.csproj ProjectReference → windows/src/ClashBarX.Core |
| B3 | 流启动四处 | AppHost.cs :1187/:1197/:4313/:4483 |
| B4 | 切机仅换凭据、不清数据 | AppHost.cs :3329/:3368；_streams.CancelAll 全文件零命中 |
| B5 | MihomoApiClient 快照语义 | Core/Mihomo/MihomoApiClient.cs :58/:223/:246 |
| B6 | 签名二元组＋350ms 防抖 | Core/Config/ConfigReloadGate.cs:4；AppHost.cs:3451 |
| B7 | 订阅写入原子但无登记 | Core/Subscriptions/SubscriptionService.cs:341；recordConfigWrite 全仓零命中 |
| B8 | 网络恢复零实存 | NetworkChange 全 src 零命中；AppHost.cs:976 单次启动 |
| B9 | Endpoint 无 Restart | Core/Mihomo/MihomoEndpoint.cs:96-147（26 工厂） |
| B10 | 连接 120 双层截断 | ConnectionsSnapshot.cs:18；ConnectionsPageViewModel.cs:41/:287/:356 |
| B11 | 测速仅 503/504 | ProxyBoardService.cs:33/:192-197/:228-232 |
| B12 | YamlDotNet 先例与唯一引用 | Core/Tun/TunPolicyNormalizer.cs:32-81（assignAnchors:false :79）；Core.csproj 唯一 PackageReference |
| B13 | 组装链四段 | AppHost.cs:2861/:2868/:2902/:2914/:2915 |
| B14 | 退出 Disable 不落 key | AppHost.cs:4541-4544；AppSettingsStore.cs:16-40 |
| B15 | reader 状态机同构 | SystemProxyLaunchRestore.cs:4-9/:45-115；AppHost.cs:1624-1696 |
| B16 | 测试基建 | Core.Tests 440 属性（执行数 596）；Avalonia.Tests 324（406）；TestInfrastructure/ 可复用；CI release-both.yml:317/:324 |

## 9. 未确证项（诚实记档）

1. **执行数 596/406** 来自提交信息（f29cd1e/4f6347a），勘察未实跑 dotnet test（属性数 440/324，差值推断 Theory 展开）。施工首日先实跑一次双套件，把真实基线数字回执钉死。
2. **CoreSettings PATCH 远程可达性**：代码面 :2223 无远程过滤（远程目标下 PATCH 可达远程机配置），无真机行为佐证——W4 施工时先实测现状行为再改。
3. **冻结轨编译脆性**：Core 公共面改动可能使冻结轨编译坏（不跑 CI 平时无验证）——W2/W5 改 Core 后须本地编译冻结轨工程确认。「修到能编译」的允许范围＝仅限签名/API 变更导致的编译适配（改方法名/补参数默认值），不改其行为逻辑——与 §0 双轨铁律不冲突。

## 10. 第 1 轮评审意见逐条处置表（2026-12-27，review-worker，verdict APPROVE_WITH_FIXES）

| # | 级别 | 意见 | 处置 | 证据 |
|---|---|---|---|---|
| P1-1 | P1 | W3 失败记账行号 :580/:601/:606 失实（实跑 sed 该段为快切列表） | **采纳修复**：改为实核行号 :987/:998/:1013/:1018（调用点）＋:1668（定义） | grep NoteLaunchRestoreCoreFailure 实证 |
| P1-2 | P1 | W3 Mac 参照「Services/RemoteMachineStore.swift NetworkRecoveryProbe」文件名错 | **采纳修复**：实存于 Services/NetworkMonitorService.swift:51 | grep 实证 |
| P2-1 | P2 | W9 Disable 为 void，失败判定口径未明确 | **采纳**：补「catch 写异常或写后读回 ProxyEnable≠0，择一回执注明」 | WindowsSystemProxyController.Disable 签名实核 |
| P2-2 | P2 | W6 缺 FlexibleJson.DelayHistory 双形解码改动点 | **采纳**：W6 改动点 3 补 FlexibleJson 扩展双形解码 | ProxyGroup.cs:25 现状 int 数组 |
| P2-3 | P2 | 任务书称 Mac DelayMeasurement 含 {delay,time,startedAt} 不实 | **采纳**：Mac DelayMeasurement 仅 value:Int?（Log.swift:44）；W6 参照改上游 delay history 三元组＋Windows FlexibleJson | sed Log.swift 实证 |
| P2-4 | P2 | W2 缺并发安全等价说明 | **采纳**：补「Windows .tmp+Move 已覆盖，写入面单一无需协调器」 | — |
| P2-5 | P2 | §9-3「修到能编译」与双轨铁律张力 | **采纳**：补允许范围定义（仅签名适配，不改行为） | — |
| P2-6 | P2 | W5「本地 prefix(120)」与 Mac forDashboard 语义不符，称 Mac 本地连接页也是全量 | **技术性驳回**：评审员只看了 retainedConnections(forDashboard:) 方法定义未追消费点——Mac 实际分岔在 AppViewModel+Streams.swift:293，分岔键＝isRemoteTarget（远程全量/本地 prefix(120)），与任务书语义一致 | sed Streams.swift:285-295 实证 |
| P2-7 | P2 | W7 Mac 参照 verifyProcessRules 拼写差 'd' | **采纳**：改 verifiedProcessRules | grep 实证 |
| P2-8 | P2 | 称 Mac 无 ProcessChoices 类名 | **技术性驳回**：Sources/ClashBar/Services/ProcessChoices.swift 实存（worker 自上游 3ec72ab9 平移 101 行，2 类型声明）；同时在 W7 Mac 参照补该文件路径防再次漏查 | ls＋grep 实证 |
| B14 | — | 锚点表 B14「无条件 Disable」失实（实为 ExpectedTarget 条件） | **采纳**：W9 现状描述修正，注明条件与 managedSystemProxy 前提的对应关系 | sed AppHost.cs:4541 实证 |

锚点表抽验：16 锚 15 通过（B14 描述性修正如上），评审员独立抽验与我勘察一致。
