# 内核内存守护策略层 实施方案（设计稿 r3・**已定稿，可派工**）

> 状态：**初稿→BOSS 初版确认（D1）→第 1 轮深度评审（verdict: with fixes）→r2 评审处置
> （C1/I6~I10/M7 全采纳）→BOSS 拍 D5（balloon 系统通知）→r3 定稿——评审-修复闭环闭合，可派工**
> （处置详情见姊妹稿 WINDOWS_FEATURE_PARITY_SPEC.md §11）。
> 立项：IL3QHI（BOSS 2026-12-19 拍板进下一版开发批，拍板记档 #53028595）。
> 姊妹稿：`WINDOWS_FEATURE_PARITY_SPEC.md`（同批另三件 Windows 对齐件）。
> 版本绑定：**下一版号＝v1.3.2（BOSS 2026-12-19 拍板——补齐与自愈非新增功能，patch 位）**；
> 里程碑按既有拍板「发版令时再建」。
> 纪律：同姊妹稿（零遗留/禁压制/用例只增不减/设计评审闭环未过不得派工/Mac 侧本批为共享规格实现不
> 做超出规格的私有设计）。
> 对照源：lovitus/clashbar-rev v1.2.0（阈值档 500MB/1GB/2GB/5GB→重启→600 秒冷却——重估前须读其
> patch 细节，见 [[upstream-watchlist-patrol]]）。

## 0. 背景与定档

双平台现状＝只有内存「采集/显示」，无「阈值→自动重启内核」的策略层。内核内存泄漏时无自愈，
用户只能手动重启（v1.3.0 Avalonia 上线以来内存段甚至从不显示——IL3QGX 批 B 已接线修复，
v1.3.1 起 Windows 数据面就绪）。

**与 ProxyGuard v2 的边界（非目标）**：ProxyGuard 守护的是**代理连通性**（拨测失败→切节点/订阅自愈），
本件守护的是**内核进程健康**（内存膨胀→重启内核）——两个独立模块；不合并、不互相触发，
通知形态可共用（Mac `ProxyGuardNotifier` 先例）。

**双平台实现形态**：跨语言无法共享代码——共享的是**规格**：同一状态机规格＋同一参数常量表，
Mac（Swift 纯逻辑单元）与 Windows（Core C# 纯逻辑类）各自实现，各自单测（参照守护 v2 的
双平台同步开发先例：Mac 先落地规格＋测试，Windows 按规格实现＋对齐测试）。

## 2. 设计

### 2.1 状态机（纯逻辑，双平台同规格）

```
[观测] 内存样本持续流入（每样本喂给调度器）
  ↓ 超 threshold？
[去抖] 连续 D 个样本超阈值 → 判定「泄漏成立」（防单尖峰误杀）
  ↓ 成立且不在冷却窗内？
[重启] 走既有内核重启链（Mac restartCore／Windows MihomoProcessManager.RestartAsync——
       不新造第二条重启管线）＋系统通知「内存守护已重启内核」
  ↓
[冷却] 冷却窗 600 秒内不再触发（重启后内存必然回落，冷却防止抖动循环）
  ↓ 冷却结束后仍超阈值？
[再次重启] 循环上述，但连续重启计数 +1
  ↓ 冷却结束后连续 D 个样本回落到阈值下方？
[计数清零] 连续重启计数归零（评审 I9 补——否则「历史上三次重启（每次自愈成功）后第四次泄漏
  直接熔断」误熔断；此口径不写则 Mac/Windows 两侧实现必然分叉，违背共享规格本意）
  ↓ 连续重启达上限 M 次（自守护启用起累计——窗语义，评审 I9 补）？
[熔断] 停用守护（本次会话）＋通知「内存守护已熔断，请手动检查」——防重启风暴断网
```

**参数常量表（双平台共享值）**：

| 参数 | 值 | 来源 |
|---|---|---|
| 阈值档 | 500MB / 1GB / 2GB / 5GB / 关闭 | lovitus 对照＋建议加「关闭」档（用户可退避） |
| 去抖样本数 D | 建议 5（**按样本计非时间窗**——两侧 memory WS 均无显式 interval 参数，去抖窗口实际时长随 mihomo 默认推送频率，评审 M7 补口径） | 设计值，评审环核 |
| 冷却窗 | 600 秒 | lovitus 对照 |
| 连续重启上限 M | 建议 3（窗＝自守护启用起累计；清零条件＝冷却结束后连续 D 样本低于阈值） | 设计值，评审环核 |
| 默认档 | **已拍（BOSS 2026-12-19）：关闭——用户主动开** | — |

### 2.2 数据源与流启用（两侧差异点）

- **Mac**：内存流当前**仅面板打开且代理 tab 时启用**（`AppViewModel+Polling.swift:153`
  `let memoryEnabled = activeTab == .proxy`，:159 消费）——守护需要**常开数据源**。
  修法＝**两处同改**（评审 C1：`desiredDataAcquisitionPolicy` 有两个分支，先例守护 v2 的日志流
  正是两分支都改的——:141 后台 `enableLogsStream: self.proxyGuardEnabled`＋:155 前台
  `activeTab == .logs || self.proxyGuardEnabled`）：
  1. **后台分支**：`Polling.swift:137` `enableMemoryStream: false` 改为 `self.memoryGuardEnabled`
     （面板关闭/挂机态——守护最需要工作的场景）；
  2. **前台分支**：`Polling.swift:153` 改为 `let memoryEnabled = activeTab == .proxy || self.memoryGuardEnabled`；
  L2 验收须含「面板关闭＋守护开启 → memory 流启用」断言（评审补）。
- **Windows**：v1.3.1 起 memory 流与 traffic 同生命周期**常开**（IL3QGX 批 B）——数据面零改动。

### 2.3 设置、生效链与通知

- **设置落点（已核实，评审 I7）**：Mac＝`SystemTabView.swift`（**非「SettingsTab」——该文件不存在**，
  评审证伪）：按 `:631` 的 ProxyGuard Toggle 先例（`isOn: self.$appViewModel.proxyGuardEnabled`
  ＋:634 interval 输入＋:672 onChange）同型排布加「内核内存守护」档位行；Windows＝设置页网络/
  系统区同型条目。本地化 zh/en 成对。
- **开关生效链（评审 I8 补设计，对齐守护 v2 先例 `+ProxyGuard.swift:152-158`）**：
  开关切换（含 App 启动恢复）→ `startMemoryGuardIfNeeded()`（幂等，注释形态照
  「App 启动与设置开关打开时调用；幂等」先例）→ **显式重算** `updateDataAcquisitionPolicy()`
  （既有触发集只有面板显隐/tab 切换/statusBarDisplayMode——`Polling.swift:8/78/96/111`、
  `AppViewModel.swift:402`——开关切换不在集内，不显式调则流常开要等下一个面板事件才生效）
  → 通知授权申请挂启动链（照 `:158` `ProxyGuardNotifier.requestAuthorizationIfNeeded()` 先例）。
  L2 补「开关切换后流即时启用」断言（评审补）。
- 通知：Mac 复用 `ProxyGuardNotifier`（UNUserNotificationCenter provisional 先例）——挂机回来
  可见语义天然满足。**Windows 通知形态（BOSS 已拍 D5）＝balloon 系统通知**（`TrayIconNative.
  ShowBalloon`:130——Win10+ 进操作中心，挂机回来可见）：**口径更新记档**——既有「气泡通知
  留诊断自检专用」（`AppHost.cs:663` 注释＋BATCH3_CHECKLIST.md:333）扩为「诊断自检＋守护通知」，
  施工时同步改 `AppHost.cs:663` 注释与 BATCH3_CHECKLIST.md 记档行，不删除诊断自检用途。
  通知文案两种（重启了／熔断了），不刷屏（冷却窗内只在触发点各发一次）。

### 2.4 重启代价护栏

重启会断连——护栏设计：
1. 去抖（D 样本）已防尖峰误杀；
2. 冷却＋上限熔断防风暴；
3. **熔断后不再自动重启**（用户手动重启或重开守护才恢复）；
4. 不做「避开用户活跃时段」的智能判定（复杂度高收益存疑——设计稿明确**不做**，
   评审环可挑战此边界）。

## 3. 决策点与裁定状态（**呈 BOSS，未拍不得自填**）

| # | 决策点 | 选项与建议 | 状态 |
|---|---|---|---|
| D1 | 默认阈值档 | A. **关闭**（默认不启用，用户主动开）——自动重启内核是重动作，默认开启违背最小惊讶；B. 1GB 默认开（lovitus 形态） | **已拍（BOSS 2026-12-19）：A——默认关闭，用户主动开** |
| D2 | 去抖/上限参数 | D=5 样本、M=3 次熔断；计数清零＝冷却结束连续 D 样本低于阈值；M 窗＝自守护启用起累计（评审 I9 补齐规格） | 知会 |
| D3 | 熔断恢复口径 | 会话内熔断后需用户手动干预（重开开关/重启 App）——不做自动恢复 | 知会 |
| D4 | Mac 内存流常开面 | 守护开启时 memory 流常开＝**两处同改**（评审 C1：后台分支 `Polling.swift:137` `enableMemoryStream: false`→`self.memoryGuardEnabled`＋前台分支 `:153` 加 `|| memoryGuardEnabled`——对齐守护 v2 日志流两分支同改先例） | 知会（评审修订后） |
| D5 | **Windows 熔断/重启通知形态（评审 I6 新增）** | A. balloon（`TrayIconNative.ShowBalloon`——Win10+ 进操作中心挂机可见，须把「气泡留诊断自检专用」口径扩为「诊断自检＋守护通知」并记档）；B. tooltip 3 秒＋日志；C. toast＋拉主窗 | **已拍（BOSS 2026-12-19）：A——balloon 系统通知（口径扩展随施工记档）** |

## 4. 施工批次

- 批 A（Mac 先行）：状态机纯逻辑单元（Swift）＋参数表＋设置 UI＋流启用改造＋通知＋单测；
- 批 B（Windows 对齐）：Core 状态机（C#）＋同规格单测＋AppHost 接线（样本喂入/重启链/通知）
  ＋设置 UI＋本地化；
- 双平台同批发布（守护 v2 先例）。

Mac 施工＝小M；Windows 施工＝小T；验证＝小Y（Windows 侧）＋BOSS 真机（Mac 侧）。

## 5. 验收口径

- L1：状态机纯逻辑全路径单测（双平台各自）：未超阈值不动／超阈值去抖 D 样本成立／冷却窗内
  不触发／冷却后仍超再次重启／达 M 次熔断不再重启／「关闭」档全静默——**含时钟注入**
  （fake clock，冷却窗与计数窗逻辑不靠真实等待）；
- L2：VM 级——设置档位落盘/恢复、**流启用条件（含「面板关闭＋守护开启 → memory 流启用」（评审 C1）
  与「开关切换后流即时启用」（评审 I8）两条断言）**、通知触发点；
- L3：真机——Windows 侧**模拟泄漏走 L2 VM 级注入＋真机验证通知/设置/开关生效链**（评审 I10：
  真机没有「直接喂超阈样本序列」的入口——样本唯一来源是 memory WS 流；**采纳 a 方案**：设计
  `CLASHBARX_MEMORY_GUARD_FAKE` 环境变量启用 fake 样本源，**仅 Debug 构建生效**（Release 产物
  零面），真机用 Debug 构建验证「超阈→重启→冷却→熔断」全链）；Mac 侧 BOSS 真机确认通知与设置；
  **不要求真造内核泄漏**。

## 6. 硬约束

1. Mac 改动面：`Sources/ClashBar/**`（策略单元＋Polling 流条件＋设置＋通知）——Mac 四步
   验证（format/lint/build/test 全绿基线）；
2. Windows 改动面：`windows-avalonia/**`＋`windows/src/ClashBarX.Core`（active 面）；冻结轨零触碰；
3. 零压制、用例只增不减（Mac 218 基线／Windows Core 543＋Avalonia 325 基线不降）；
4. 不新造第二条重启管线（复用 restartCore/RestartAsync）；
5. 本地化 zh/en 成对；
6. **须先读 lovitus patch 原文**（600 秒冷却与阈值档的重估依据——施工前勘察步，未读不得
   照抄本稿常量）。

## 9. 基线事实锚点表

| 事实 | 锚点 |
|---|---|
| Mac 内存流仅面板开＋代理 tab | `AppViewModel+Polling.swift:159` |
| Mac memory 采集 | `AppViewModel+Streams.swift:123-129` |
| Mac restartCore 调用点穷举（无内存触发） | issue IL3QHI 正文（`+LocalConfig.swift:66,102`、`+RemoteConfig.swift:186`、`+ConfigMonitoring.swift:92`、`+Lifecycle.swift:337,213-215`） |
| Windows memory 流常开（v1.3.1 起） | IL3QGX 批 B 接线（合入 45c67cf）；`AppHost.cs:1163-1175` 注释「与 traffic 同生命周期常开」 |
| Windows RestartAsync 唯一调用方＝手动 | `windows-avalonia/src/ClashBarX.Avalonia/AppHost.cs:2909 RestartCoreManualAsync`→`:2940` 调 `RestartAsync`（评审 I1 重跑行号；`MihomoProcessManager.cs:130`） |
| ProxyGuard v2 日志流常开先例＝**两分支同改** | Mac `AppViewModel+Polling.swift:141`（后台 `enableLogsStream: self.proxyGuardEnabled`）＋`:155`（前台 `activeTab == .logs \|\| proxyGuardEnabled`）——评审 C1 证立 |
| Mac 守护设置条目先例 | `Views/MenuBar/SystemTabView.swift:631`（proxyGuardEnabled Toggle）＋:634 interval＋:672 onChange（评审 I7——**SettingsTab.swift 不存在**） |
| 守护开关生效链先例 | `AppViewModel+ProxyGuard.swift:152-158`（startIfNeeded 幂等＋:158 通知授权） |
| 全仓阈值/冷却逻辑只命中 ProxyGuard | issue IL3QHI 立件勘察 |
| Windows 通知三通道约束 | toast＝主窗可见才有效；`ShowTransientMessage` tooltip 3 秒（`AppHost.cs:663` 注释「气泡通知留诊断自检专用」）；balloon＝`TrayIconNative.ShowBalloon`:130 唯一调用为诊断自检 `:654`（评审 I6） |

## 10. 未确证项（诚实记档，施工前核）

1. lovitus patch 原文的熔断/上限形态（本稿 M=3 是设计值非对照源值——硬约束 6 自设关卡未闭合）；
2. ~~Mac 设置落点~~（评审 I7 已核＝`SystemTabView.swift:631` 先例，已写入 §2.3）；
3. ~~Windows 通知形态~~（评审 I6 升格为决策点 D5 呈 BOSS）。

---
*BOSS 确认 D1（默认档）与三个知会项 → 小M 回写 → superpowers 评审-修复闭环 → 定稿派工。
本件体量大于姊妹稿任一件，若需裁剪排期（如先做三件对齐件、本件随后），归 BOSS 拍。*
