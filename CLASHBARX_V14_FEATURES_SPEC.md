# ClashBarX v1.4.0 功能批设计稿（r1）

日期：2026-12-26～27（r2 处置→r3 复验修订→定稿→r4 派工前勘察勘误）　作者：小M（协调席）　状态：**已定稿（r3，评审-修复-复验闭环完成）**——r1 APPROVE_WITH_FIXES（6 P1＋6 P2：9 采纳＋2 前提驳回〔Yams/YamlDotNet 已在库〕＋D4 BOSS 拍对齐上游）→复验二轮 APPROVE_WITH_FIXES（r1 全关闭确认；新 1 P2＝AppHost.cs 锚失实已改 App.xaml.cs＋2 建议采纳）→D3 两轮评审无异议按稿定稿＋**D2 BOSS 拍「进程覆写最高」（2026-12-27）**。派工：Mac 件A~I 小M 自领开工（合并序＝件B 先落 Lifecycle 基线，件A 独立可先行）；Windows W 任务书另过评审环后发小Y

## 0. 范围与基准

- **基准＝Sitoi/ClashBar dev HEAD `bcb7fe2` 全量划界**（v0.3.7 tag 921ee945 不含 12-25 三提交：8dc4bd8a UI 重构／b0bc7fee ConfigRecovery／bcb7fe25 WebUI 探测——按 dev 全量收，避免二次返工）。
- fork 点＝`1b251549`（v0.3.6）；总增量 90 文件 +6455/−4191；勘察单源＝两路 explore-worker 全量对照报告（2026-12-26，逐条附我库文件:行证据，本稿引用不复制）。
- BOSS 拍板：候选全量引入、开 v1.4.0、双平台跟进、崩溃安全事务不可砍（完整移植）、Helper 跟随改名 `com.clashbar.proxyhelper`。
- **不采清单**：`onGeometryChange` 替换 reportHeight（macOS 15 API＋target v13 无护栏，E3 兼容性疑点）；纯样式重构主体；docs/CHANGELOG 类；helperVersion 2→3（我库自走 6→7）。
- 明确保留的我库自有体系：订阅合并（lsr）／规则覆写／守护／面板玻璃恒宽——上游 C3 的 reloadConfig 删除**不适用我库**，融合方式见 D3。

## 1. 件拆（Mac 侧，小M 自领）

### 件A 跨机数据污染防护三件套（最小高价值，独立可先行）
A3 换机 `apiClient=nil`｜A4 约 15 处 `client === apiClient` 陈旧响应护栏｜A5 StreamCoordinator 旧 task 包丢弃｜A6 远程断连状态归零｜A14a probe 超时 1s→4s＋严格 /version 解码（独立可先行；dashboardMachine 部分拆至件D A14b——评审 P1-4 前向依赖）。验收：换机后旧机 in-flight 响应不落库（单测＋L3）。

### 件B 配置稳定域（上游本周期最大暗线工程）
- B1＝C1：`ConfigFileSignature{mtime,size,inode}`＋`recordConfigWrite`（自有写入登记，自己写的文件不再被监视当外部改动）＋空文件分支（size≤0 等后续写；验证空文件 500ms 重验）＋debounce 350→1000ms。
- B2＝C2：**last-good 配置回滚**（206 行）——`LocalConfigRevision` 持久化 `recovery/last-good.plist`（0700）；rememberRunningConfig（内核真跑起来＋字节复核一致才记）；recoverableConfig（当前文件字节必须等于失败版本才回滚〔保护用户未保存工作〕、本地解析＋staged `mihomo -t`、防 symlink/父目录逃逸、被拒编辑归档 `rejected-<uuid>.yaml`）；删配置联动清理。
- B3＝C4：launchSelectedCore 统一启动/重启＋失败恢复入口——**就绪判定保留我库 waitForCoreReadiness 体系**，接入 B2 回滚＋字节一致性断言＋失败 banner/reportLaunchFailure。
- B4＝C5：控制器端口 bind() 预检（getaddrinfo NUMERIC＋SO_REUSEADDR 试绑，约 30 行，MihomoProcessManager.start 开头）。
- B5＝C7：写句柄检测 `hasOpenHandle`（proc_listpidspath 排除自身 watcher）＋空文件静默期 15s＋句柄指数等待 1→8s。
- B6＝C9：内核升级恢复显式化（失败 banner＋state=.failed＋settingsUpdateGeneration 防竞态）。
- B7＝C11：导入校验强化（BOM/HTML 拒绝/JSON 探测/YAML 校验，约 40 行）。
- B8＝C13：MihomoAPIService 响应分类（非 JSON/HTML→invalidResponse；401/403 分类；随 A13 文案族）。
- **D3（融合方案已定稿——评审 r1/r2 两轮均未提异议，按稿文方案执行）**：上游 C3 installConfigData 吸收 reloadConfig 的模式与我库订阅合并/刷新链冲突——我库方案＝**不删 reloadConfig**，将「验证→写入→PUT→恢复→rememberRunningConfig→失败回写旧字节重 PUT」的原子变更语义移植进我库 `importLocalConfigFile`／订阅刷新链，reloadConfig 保留并接 B2 回滚。

### 件C 网络恢复三段式（#127＋#131 实在修复）
C8：①NetworkRecoveryProbe（清 connectionProxyDictionary，gstatic 204/captive，1→30s 指数退避）→②核内连通 `proxyDelay(DIRECT)` 验证→③refreshRecoveredCore（providers+全组测速，3 批重试→直连复验→partial_recovery 放弃〔坏订阅不无限重启〕）；startAttempts≥5 清恢复意图；LatencyResult 三态聚合（D4）。替换我库 `scheduleAutoStartForNetworkRecoveryIfNeeded`（现固定 120×250ms 无探测无上限）。

### 件D 远程模式补全（建立在同一条 MachineTarget/isRemoteTarget 链，贴合度高）
A1 纯远程启动模式（isRemoteOnly＋首启弹窗＋存量静默 .local）｜A2 showsDashboard/needsRemoteMachine 派生态＋十余处 guard 换挡｜A7 应用内模式切换（canSwitchMachine 复合护栏＋captureLocalSession＋stopLocalRuntimeForRemoteMode）｜**A8 切回本地自动恢复**（LocalSessionState{wasRunning,configName,settings,systemProxyEnabled,tunStack,selections}；恢复 pendingCoreFeatureRecoveryState＋startCore＋逐组 switchProxy 回手选节点；约 150 行）｜A9 远程端口编辑（草稿＋PATCH 回读逐项比对）｜A10 远程设置读写缓存｜A11 remoteConfig 快照同步 isTunEnabled/tunStack（远程栈不持久化）｜A12 远程内核操作（AppViewModel+RemoteCore 140 行：reload=PUT force＋restart=`POST /restart` 10s 超时＋waitForRemoteCore 25s 轮询＋确认弹窗；Endpoint 加 case）｜A13 dashboardError＋ui.dashboard.* 文案族｜A14b dashboardMachine 永不回落本地（依赖件D RemoteMachineStore 基干，评审 P1-4 拆入）｜A16 机器管理联动｜A17 CoreService.stop waitForProcessExit guard｜A18 远程 WebUI 目录自动探测＋手动指定（RemoteWebUIProbe.swift：探测根路径与 /xd/ 子路径＋设置页手动指定——评审 P1-5 补入，此前漏项）｜E8 切换入口禁用态｜E9 modeSwitchInFlight Published＋UI 禁用。（原 E7「远程 connections 固定 380pt」**删除**：两库全库字面量 380 零实证〔评审 P1-2，协调席复跑确认〕，其实义「远程连接全量」已由件E A15 承担。）

### 件E 连接列表（A15）
解码删 retainedConnectionLimit=120；`retainedConnections(forDashboard:)`＝**仅远程全量、本地仍 prefix(120)（上游有意设计，勿放开本地）**；UI badge 真实 total。我库三处 120：Connection.swift:4／ConnectionsViewModel.swift:188／ConnectionsTabView.swift:163。

### 件F 测速域
F1＝D2：#131 超时三态——`isTestFailure`＝URLError.timedOut＋HTTP 504/408＋message 含 timeout（排除 401/403/404）→记 sample 0；我库补 `catch URLError.timedOut` 分支并入既有 503/504 集。F2＝D3：延迟历史 `[ProxyDelaySample{delay,time,startedAt}]`＋merge 时间窗去重＋旧内核回退＋两处 UI 改造。

### 件G Helper 改名＋迁移＋加固（含工作区未提交的 provenance 治本修一并入库）
- G1 改名：`machServiceName`→`com.clashbar.proxyhelper`，三路径＋包内 plist＋Daemon MachServices 键；`helperVersion` 6→7。
- G2 迁移（B1 模式重写）：安装脚本顺序＝先 kickstart 新服务→`bootout system/com.clashbar.helper`→rm 旧三件；幂等＋失败可重试；迁移测试锁顺序（借鉴 HelperMigrationTests 断言模式＋B1 治本修的顺序锁测试）。**SMAppService.unregister 时机后移（评审 P2-5）**：移至 shell 安装成功后、目标改 `legacyServiceName+".plist"`（对齐上游 e4283c1a，`try?` 容错——迁移不得因 unregister 失败而中断）；我库现 :95 为「安装前卸当前名」须随改。
- G3 健康判定与自愈补强（B2）：readHelperHealthSnapshot 改 XPC ping 实测（删 pgrep）；恢复路径 `isConfigured` 允许 installIfNeeded；probe 失败→重装一次→再 probe；installBundledHelper 并发单飞（static Task 去重）。
- G4 签名加固（B4）：package_app.sh helper 显式 `--identifier`＋strict verify（先核对我库脚本现状）。
- 工作区未提交改动（launchctl submit 干净落盘＋开关自愈＋helperNeedsReinstall 判定拆分，四步 230 绿＋真机自愈实证）随本件一并入库；IL6ARM 随 v1.4.0 发版关件。

### 件H 进程覆写规则管理（mh567 移植，全量口径）
- 数据层/合成引擎/进程枚举/存储/UI 三件平移适配（勘察报告：直接平移约 940 行＋适配约 1100 行＋接驳新写，全量约 2000-2500 行）。**Yams 依赖澄清（评审 P1-3 前提驳回）**：Yams 已是我库依赖（Package.swift from 5.4.0，flowke T9 规则合并引擎引入；Package.resolved 现 5.4.0），AGENTS.md「无第三方 Swift 包」系过时陈述已修正——ProcessSource 需 6.x API（mh567 from 6.2.2），实施时升约束至 6.2.2 并回归**全部 Yams 触点**（SubscriptionMerge／ConfigRuleMerger／CorpProxyInjector／ConfigService 及其测试，共 8 文件——复验建议全化），编译＋既有用例全绿为闸。
- 测试（评审 P2-3 修正）：单测约 15 例直接平移（ProcessRule decode/merge 纯逻辑）＋集成约 20 例**按我库 prepareCoreLaunchConfig 链路重写**（用例名保留、实现重写，预估约 600 行）——上游 1640 行集成测试依赖其 config-application 状态机，不可直搬。
- 接驳＝`prepareCoreLaunchConfig` 链尾一段（订阅合并→规则覆写→corp 注入→进程覆写）；`ProcessSource.merge` 吃最终 runtime YAML 前插。
- **D2（已拍 BOSS 2026-12-27）**：进程覆写规则前插到一切规则之前（压过手写 prepend 与订阅原规则），对齐上游 mh567「账本前插」语义；进程规则与手写 DOMAIN 规则同连接冲突时进程规则胜出（首匹配）。
- **D1（已拍 BOSS 2026-12-26）**：崩溃安全事务**完整移植**（CoreRuntimeState 指纹 invalidate/confirm 两段式＋乐观锁，+约 300 行基建），不许降级。
- 风险护栏：proc 枚举 detached＋可取消；读回核验 fail-closed（UnsupportedRule）；mode 双写与 SettingsPatch 协调（verifyProcessRoute＋GLOBAL 恢复）；重载退避与 ProxyGuard 互斥（isCoreActionProcessing）。

### 件I 杂项
C6 退出清理强化（**D4 已终确认＝对齐上游，BOSS 2026-12-26**：writer 改记清理结果〔`clearBlocking` 成功 true／失败 false，且有 `managedSystemProxy` 前提〕，reader 不动〔key=true→恢复——我库 `AppViewModel+Lifecycle.swift:545` seedCoreFeatureRecoveryFromPersistedQuitState 已同构就位〕；清理失败→不显式恢复，残留系统代理由下次内核监听同端口＋启动检测接管；实施锚＝上游 Lifecycle:274-280 writer 形态套入我库退出链，原稿「清理失败下次启动恢复」括号系起草笔误已废）｜E5 无障碍（reduceTransparency/reduceMotion；文本宽度缓存＝ConnectionsTabView.swift:35-36 Dictionary 上限 2048→换 NSCache countLimit=512 对齐上游形态，评审 P2-6；低优先但按「不计成本」全收）。

## 2. 件拆（Windows 侧，小Y）

Core 共享层对齐＋Avalonia UI 跟进。**r4 勘误（2026-12-27 派工前勘察，explore-worker 95 步 grep/git --follow 实证）**：仓库双轨并存——`windows/`＝WPF 冻结轨（App.xaml.cs），`windows-avalonia/`＝Avalonia 发货轨（**AppHost.cs 4552 行装配根，2026-12-12 起 5f97a8d 即存在**，Core 经 ProjectReference 共享 `windows/src/ClashBarX.Core/`）。r2 复验将 W 锚「AppHost.cs」改「App.xaml.cs」系**错误修正**（当时复核 find 未验输出有效性，实锚本就在）；v1.4.0 施工资面＝Avalonia 轨 AppHost.cs＋Avalonia ViewModels＋共享 Core，WPF 冻结轨不施工。以下锚全部按勘察行号实证改写：
- W1 跨机护栏：换机 apiClient 失效语义＋陈旧响应护栏＋流旧包丢弃。锚：`windows-avalonia/src/ClashBarX.Avalonia/AppHost.cs` 流启动四处（traffic :1187、memory :1197、connections :4313、logs :4483）＋切机链 `SwitchMachineTargetAsync` :3329（现状仅 `UpdateCredentials` :3368 原位换凭据，**Avalonia 切机后不重启流不清数据，比冻结轨 ClearPresentationForTargetSwitch〔App.xaml.cs:1126〕还弱**）＋`Core/Mihomo/MihomoApiClient.cs`（:58 UpdateCredentials / :223 SnapshotCredentials / :246 SocketsHttpHandler）＋`Core/Streams/StreamCoordinator.cs:56`（Start 只 cancel 不等待，无世代）。增量：世代令牌＋切机重启流＋清数据＋探测超时 1s→4s（`Core/Remote/RemoteMachineStore.cs:27`）。量级 4-5 文件 200-300 行。
- W2 配置稳定域 Core 件：ConfigFileSignature（现状二元组 `Core/Config/ConfigReloadGate.cs:4`，补 fileNumber）＋recordConfigWrite＋空文件静默期（防抖现状 350ms→对齐 1000ms，AppHost.cs:3451）＋last-good 回滚（三条护栏）＋端口预检（Socket bind，全仓零实存）＋写句柄检测＋导入校验强化（现状仅「proxies:」子串判定 `Core/Subscriptions/SubscriptionService.cs:312`）＋API 错误分类（`Core/Mihomo/MihomoApiException.cs:23` 无 HTML-200/401-403 专类）。已有底座：Avalonia mihomo -t 预校验链 AppHost.cs:3040-3082（含组装失败回落）。量级 Core 2-3 新文件 400-550 行＋触点 100 行。
- W3 网络恢复三段式：直连探测→核内 proxyDelay(DIRECT)→providers 刷新；3 批重试→直连复验→partial_recovery 终态。现状**整体零实存**（NetworkChange/探测/重试双轨全零；启动链 AppHost.cs:976 单次失败记账即止）——比 Mac 侧「固定 120×250ms」缺口更彻底，纯新写。可复用：冻结轨守护探测 `ProbeViaCoreProxyAsync`（AppHost.cs:2436 已接线同名）＋`Core/Proxies/ProxyBoardService.cs:60` RefreshProvidersAsync。量级 Core 250-350 行＋AppHost 接线 80-120 行。
- W4 远程模式补全：会话快照切回恢复（现状切远程仅日志＋toast，本地核照跑 AppHost.cs:3380；**对齐 Mac 形态＝纯远程模式〔StartupMode.dashboard〕停本地核、普通切机预览不停**）＋远程端口编辑草稿＋PATCH 回读（现状 CoreSettings.PatchConfigAsync :2223 无远程 guard）＋远程设置缓存（现状单 bool :3370）＋远程 reload/restart（`Core/Mihomo/MihomoEndpoint.cs:96-147` 26 工厂**无 Restart case**，加 `/restart`＋waitForRemoteCore；远程动作需换挡 `ApplyRemoteReadonlyState` :3319 的整组禁用）。量级 Endpoint 30 行＋AppHost 300-400 行＋VM 100 行。
- W5 连接列表远程全量：`Core/Models/ConnectionsSnapshot.cs:18` RetainedConnectionLimit=120＋`Avalonia/ViewModels/ConnectionsPageViewModel.cs:41/:287/:356` 双层截断——改「远程全量、本地 prefix(120)」分岔（对齐 Mac Connection.swift:4/:45）。**Core 双轨共享，解码层改动波及冻结轨（可接受：冻结轨不改测试不改）**。量级 40-90 行。
- W6 测速域：isTestFailure 三态（现状仅 503/504 `Core/Proxies/ProxyBoardService.cs:33`，补 TimeoutException/408/message timeout，排除 401/403/404）＋ProxyDelaySample 去重＋测速全超时联动 W3 恢复（AppHost.cs:1460 TestAllGroupsAsync 无联动）。量级 130-170 行。
- W7 进程覆写（独立项 1500-2000 行 C#）。组装链接驳锚＝AppHost.cs:2861 `ResolveCoreLaunchConfig` 四段链（合并 :2868→规则覆写 :2902→corp :2914→tun :2915），前插段落点随 Mac prepareCoreLaunchConfig 链尾口径（D2 拍最高序位）。**量级分解（评审 P1-6）**：进程枚举 Win API（QueryFullProcessImageName）约 150 行＋YamlDotNet 合成引擎约 600 行＋AXAML 三页（SystemTab 入口卡＋Editor/Panel/Picker）约 500 行＋Core 事务层对齐 Mac 两段式语义约 300 行（**现状零实存**，平移 `Services/CoreRuntimeState.swift`）＋测试余量。**依赖澄清（评审 P2-4 前提驳回）**：YamlDotNet 18.1.0 已在 `ClashBarX.Core.csproj`（唯一 PackageReference，TunPolicyNormalizer/CorpProxyInjector/SubscriptionMergeService 在用）——**零新引**；模式参照 `Core/Tun/TunPolicyNormalizer.cs:32-81`（assignAnchors:false）。/rules 读回核验底座＝`Core/Rules/RulesBoardService.cs:32`。
- W8 Helper 不适用（Mac 专属）。
- W9 退出清理语义对齐（随 D4 定稿，评审 P2-1）：现状 Dispose 链 AppHost.cs:4541 无条件 Disable **结果不落任何 key**；reader 侧状态机 `Core/SystemProxy/SystemProxyLaunchRestore.cs:4-9`（quitStateWasEnabled）与就绪消费链 :1624-1696 已与 Mac 同构——只补 writer（清理结果 key，成功才 true＋managedSystemProxy 前提）＋reader 改读。**须与卸载兜底协调**：`Avalonia/Services/SystemProxyCleanup.cs:14-61`（--cleanup-proxy 六要素匹配）避免两套恢复口径打架。量级 40-70 行＋测试 3-5 例。
- 验收＝Core.Tests（440 属性/596 执行数）＋Avalonia.Tests（324 属性/406 执行数）＋L3 小Y 真机；TestInfrastructure/（FakeWebSocketConnection/FakeTimeProvider/StubHttpMessageHandler 等）可复用；零警告零压制口径不变。

## 3. 决策点（D）

- D1（已拍）：崩溃安全事务完整移植。**D2（已拍 BOSS 2026-12-27）**：进程覆写最高（压手写 prepend 与订阅原规则，对齐上游前插语义）。**D3（呈评审）**：C3 融合方式（§件B）。**D4（BOSS 2026-12-26 终确认＝对齐上游）**：C6 退出清理＝writer 记清理结果（成功才 true）＋reader true→恢复；原稿「清理失败下次启动恢复代理」括号系起草笔误已废。D5（已默认）：范围按 dev HEAD bcb7fe2 全量＋不采清单（§0）。D6：helperVersion 6→7（随 G1）。

## 4. 验证计划（V）

- Mac：每件四步（swiftformat --lint 0／swiftlint 0／build／test 全绿基线 230+）；A 件并发护栏单测；B2 回滚单测（字节不匹配拒绝/rejected 归档/symlink 防护）；C8 三段式单测（坏订阅终态 partial_recovery）；A8 恢复单测＋L3 真机（切远程→切回→手选节点回归）；G2 迁移顺序断言＋真机升级迁移（旧名→新名→旧文件清零）；H 件 30+ 用例＋事务崩溃注入测试；全件 L3 BOSS 真机抽验。
- Windows：Core.Tests＋Avalonia 用例对等平移；CI 双 job 绿；L3 小Y 真机。
- 发版：CHANGELOG v1.4.0 双解析器；GitHub+Gitee 双仓 release＋回核；里程碑挂件关件。

## 5. 派工

- Mac＝小M（件A~I）。Windows＝小Y（W1~W7＋W9，任务书以本稿定稿版＋勘察报告为单源）。验收归属：开发回执→协调席终核→BOSS 真机。里程碑 v1.4.0 随发版令建，due_on 归 BOSS。
- **合并序（评审 P2-2）**：Mac 件B 先落（`AppViewModel+Lifecycle.swift` 为基线）→件C→件D→件I 堆叠；Streams 面（`AppViewModel+Streams.swift`）＝A4→A13→A15 顺序；件A 独立可先行，其余件文件面无冲突可并行；单 owner 串行实施，高频文件冲突面以此序为准（复验建议补全）。

## 6. 评审处置台账（r1→r2，逐条附证据）

评审单：review-worker 2026-12-26，verdict **APPROVE_WITH_FIXES**（无 P0，6 P1＋6 P2）。协调席逐条实核（不盲信评审员）后处置如下：

| # | 级别 | 评审主张 | 实核结论 | 处置 |
|---|---|---|---|---|
| P1-1 | P1 | D4 退出清理语义与上游实现方向写反＋漏 reader 端 | **属实**（上游 Lifecycle:274-280 writer=清理结果、:520-527 reader=true→恢复，逐行核实） | 呈 BOSS 三选一→**拍 (a) 对齐上游**；件I/§3 稿文已改，reader 我库 :545 已同构无需改 |
| P1-2 | P1 | E7「远程 connections 固定 380pt」两库零实证 | **属实**（上游/我库 grep "380" 全 0 条，复跑确认） | **采纳**：E7 删除，实义由件E A15 承担 |
| P1-3 | P1 | mh567 ProcessSource 重度依赖 Yams，撞「零三方依赖」须 BOSS 豁免 | **前提驳回**（我库 Package.swift 已有 Yams from 5.4.0＝flowke T9 引入，resolved 5.4.0；评审员未查我库 Package.swift） | 非决策点：实施时升约束至 6.2.2＋回归订阅合并链路；AGENTS.md 过时陈述已修正 |
| P1-4 | P1 | A14 引 dashboardMachine 有前向依赖件D，破坏独立先行 | **属实**（我库 grep 零命中；上游 RemoteMachineStore.swift:40 实存） | **采纳**：拆 A14a（件A）／A14b（件D） |
| P1-5 | P1 | RemoteWebUIProbe 在稿中无件号落点 | **属实**（RemoteWebUIProbe.swift 在 Sitoi dev HEAD 实存） | **采纳**：件D 补 A18 |
| P1-6 | P1 | Windows W1~W7 未达派工级 | **属实**（各条仅一行概括）；但「无法定位 ConfigReloadGate」有误 | **采纳**：W1~W7 补 Core/VM 锚点（ConfigReloadGate.cs 实存于 Core/Config/）＋W7 量级分解；W9 详见 P2-1 |
| P2-1 | P2 | Windows 缺 C6/D4 对应条目 | 属实 | **采纳**：补 W9（锚 SystemProxyLaunchRestore.cs） |
| P2-2 | P2 | 高频文件缺合并序声明 | 属实 | **采纳**：§5 补合并序（件B 基线→C→D→I 堆叠） |
| P2-3 | P2 | 件H 1640 行集成测试不可直搬 | 属实（依赖上游 config-application 状态机，我库无此层） | **采纳**：件H 测试口径改「15 例平移＋20 例按 prepareCoreLaunchConfig 重写」 |
| P2-4 | P2 | Avalonia csproj 无 YamlDotNet 须裁 | **前提驳回**（YamlDotNet 18.1.0 在 `ClashBarX.Core.csproj:14`，三个已发货件在用；Avalonia 走 Core 依赖系正确分层） | 非决策点：W7 复用既有依赖，零新引 |
| P2-5 | P2 | G2 漏 SMAppService.unregister 时机后移 | **属实**（e4283c1a diff：装后卸 legacy 名＋try? 容错；我库 :95 装前卸当前名） | **采纳**：G2 已补 |
| P2-6 | P2 | E5 NSCache 细化 | 属实（我库 ConnectionsTabView:35-36 Dictionary 2048） | **采纳**：E5 已补换法 |

**闭环结论**：6 P1 全部关闭（4 采纳修订＋1 呈 BOSS 拍 (a)＋1 前提驳回），6 P2 全部关闭（5 采纳＋1 驳回）；修复均有上游/我库行号级证据锚。P1 关闭即满足评审「修复 P1 后可派工」的放行条件，稿升 **r2**。

**复验（2026-12-27，review-worker 二轮）**：verdict **APPROVE_WITH_FIXES**——r1 的 6 P1 关闭全部确认属实、6 P2 关闭确认属实、两条前提驳回独立验证成立（Yams＝Package.swift:17＋8 文件触点；YamlDotNet＝Core.csproj:14＋TunPolicyNormalizer/CorpProxyInjector/SubscriptionMergeService 三处在用）。新检出 1 P2＝W1/W3 锚「AppHost.cs」系**失实文件名**（全仓 grep/find 零命中，Windows App 入口类＝App.xaml.cs，流启动三处 StartTrafficStream/StartConnectionsStream/StartLogsStream 实测在该文件）→已改；2 建议采纳＝P1-3 回归范围全化为「全部 Yams 触点 8 文件」＋P2-2 合并序补「件A 先行其余可并行」。**教训入账（r4 反转勘误）：从记忆引用的文件锚未 find 复核就写稿是真问题；但 r2 复验的「AppHost.cs 全仓零命中」复核本身也失实——复核命令未验输出有效性（AppHost.cs 自 5f97a8d 实存于 windows-avalonia/），2026-12-27 派工前勘察以 git --follow --reverse 实证反转。双层教训：记忆锚点使用前验证存在性＋复核工具的空输出≠存在性反证（先验证工具命令本身跑对了）**。D3 两轮评审均无异议＝按稿文方案定稿；D2 呈 BOSS 拍板后全稿定稿（r3）。
