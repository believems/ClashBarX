# 「锁定 AI 出口地区」设置区界面重整设计稿

> 状态：**初版，待评审闭环；决策点见 §8（待 BOSS 拍板），拍板并过评审环后才可派实施**。
> 基准：`integration` `09fe83b0` 实读。并行件以合入后的状态为基线：环境摘要修复（工作副本
> `wt/l4-envsummary` 的未提交改动，本稿引用其函数名与文案 key，均已实读）与国家选择器
> （`COUNTRY_PICKER_SPEC.md` `40d07a15`；其决策点 D-a／D-c／D-d 尚待拍板，本稿按「期望国家行与
> 账号所属地区行均为国家选择器」书写，D-d 的列表范围不影响本稿结构）。
> 已拍板口径：Q5＝A（分「常用」与「高级」两层，两块检测合并成一块）；Q6＝A（保持「核验不通过就
> 阻断」，另加启用前检查与阻断原因写明）。本稿不重列这两项。

## 0. 阅读指引与术语

全文只用两个动词区分两类操作，界面文案、按钮名、小标题一律按此用词：

| 术语 | 指什么 | 对应代码 | 耗时 |
|---|---|---|---|
| **检测** | 查「此刻」本机经当前路径的出口 IP 与 ChatGPT／Claude／Gemini 可用性；只由用户点击触发 | `requestExitRegionCheck()`（`AppViewModel+ExitRegion.swift:78`） | 秒级 |
| **核验** | 逐个检查锁定地区各节点的实际落地国家，决定哪些节点可进入锁定范围 | `regionLockRequestManualProbe()`（`AppViewModel+RegionLockOrchestration.swift:245-247`） | 分钟级（分批、单节点超时 8 秒） |

现状里两个按钮都叫「检测」是 BOSS 反馈「并列看不懂」的直接来源；重整后**检测只出现在「出口与
AI 地区」块，核验只出现在该块的「锁定核验」子块**，设置卡的状态行用「核验」说明自身依据。

## 1. 目标与不做的事

### 1.1 目标

1. 已启用锁定时，设置卡默认层只剩六件事：总开关、锁定分组、锁定地区、期望国家、一行状态、
   解除锁定；其余设置项全部保留、收进「高级设置」折叠层（能力面不砍）。
2. 「出口与 AI 地区」面板与锁定状态区合并为一个检测块：一键检测、检测时间、节点核验时间等
   不再分两处；同一事实只出现一次。
3. 阻断时状态行写明原因；启用前若已能判定「启用后 AI 将被阻断」，在启用弹层内说明原因，由
   用户决定是否继续。
4. 每一行的标签与高级层每一行的白话说明，让不看文档的人也能懂。

### 1.2 不做的事

| 不做 | 原因 |
|---|---|
| 删除或合并任何策略字段、改变任何默认值 | Q6＝A 与「可以不用不能没有」；字段见 `RegionLockPolicyRecord`（`RegionLockPolicyStore.swift:26-63`） |
| 把「立即检测」与「重新核验节点」合成一个按钮 | 两者耗时、隐私口径与在途互斥都不同（检测有首次隐私确认；核验有在途禁用）；合成会把分钟级操作藏在秒级操作后面。见 §8 决策点 D-1 |
| 改变「核验不通过就阻断」的既有行为 | Q6＝A |
| 改锁时也做启用前检查 | 环境不可证是配置级问题，与地区无关；此时锁定已处于阻断态并显示原因（§3.6），无需再弹 |
| 改动「出口与 AI 地区」块内件E 的行内容（通用出口 IP／位置／运营商／数据中心、AI 三行、检测站点管理） | 这些行已按真机目检定稿；本稿只决定它们的归位与在其后追加「锁定核验」子块 |
| 远程预览／纯远程态的既有口径 | 整区禁用且不显示上一台机器的检测结果（`SystemTabView+RegionLock.swift:36-40`），不变 |
| Windows 端 | Windows 端无地区锁定功能，无即时改动 |

## 2. 现状问题清单

| # | 反馈 | 现状（代码位置） | 问题实质 |
|---|---|---|---|
| P1 | 「一堆开关看不懂」「不是只管 AI 吗」 | 已启用后一次渲染 19 行：11 行设置（分组、地区、期望国家、落地实测频率、校验 IPv6、偏离时、粘性出口、严格模式、通用代理出口与 AI 同国、通用组无节点时阻断、账号所属地区）＋8 个分组开关（`regionLockConfigRows`，`SystemTabView+RegionLock.swift:128-238`） | 常用项与调优项无层级；8 个分组开关在「通用代理出口与 AI 同国」默认开（`RegionLockPolicyRecord.alignGeneralExit`，`RegionLockPolicyStore.swift:54`）时无条件展开（:209-218），把非 AI 的分组名直接列在 AI 出口设置里；标签用术语（粘性出口、偏离时、落地实测频率），说明只在悬停提示里 |
| P2 | 「锁定状态区跟出口检测啥关系，有没有重复」「一键检测与重新检测并列」 | 出口面板有「检测时间」（`ExitRegionSectionView.swift:168-170`）与「一键检测」（:61-76）；状态区有「上次核验」「实测国家」「期望国家」（`SystemTabView+RegionLock.swift:334-344`）与「重新检测」（:362-368） | 两块各有一套时间、实测与动作，用词相同（检测／核验／重测／复核混用）；状态区的「期望国家」与设置行「期望国家」（:160）重复；「实测国家」是节点集合，与出口面板的「位置」含义不同却都叫实测 |
| P3 | 阻断时只看到「出口未知」 | 阻断徽标按 `blockedReason` 只取「出口未知」或「无合格节点，已阻断」两种文案（`regionLockGroupBadgeKey`，`AppViewModel+RegionLockSettings.swift:537-540`）；五种阻断原因在状态区都没有说明（环境摘要修复后只为「环境不可证」与「尚无核验记录」两种补了提示行，:331 之后的插入） | 状态行没有把原因写出来；用户不知道该改配置、改锁还是重试 |
| P4 | 启用后才发现 AI 被阻断 | 启用弹层只有固定说明（`SystemTabView+RegionLock.swift:562-577`）；环境等价性不可证要到首次核验（`AppViewModel+RegionLockOrchestration.swift:877`）才暴露，结果为拒绝产物 | 用户在毫不知情的情况下进入阻断态 |
| P5 | 期望国家行显示代码「US」的可编辑框，与启用弹层显示国家名不一致 | 设置页为文本输入行（`RegionLockCountryRow`，`SystemTabView+RegionLock.swift:471-491`）；账号所属地区行只列代码（:258-265） | 由国家选择器件解决；本稿以其落地后的状态为基线 |
| P6 | 状态行在「仅核验 IPv4」时只显示「仅核验 IPv4」 | `regionLockGroupBadgeKey` 在 locked 且 ipv4Only 时返回 `ui.proxy.region_lock_ipv4_only`（`AppViewModel+RegionLockSettings.swift:544`）；设置页状态区按 key 直接取文案（`SystemTabView+RegionLock.swift:319-321`） | 代理页徽标受宽度限制只显示短文案，设置页不该同样丢掉「已锁定 X」 |

## 3. 目标形态

### 3.1 网络页布局总览

网络页（`SystemTabView(scope: .network)`）各卡的顺序：

```
代理端口 → 系统代理例外 → 自动代理守护 → 企业代理 → 服务连通性
→ AI 出口（锁定设置卡）            ← 原在出口面板之下，现上移到出口面板之上
→ 出口与 AI 地区（合并后的检测块）  ← 吸收原「锁定状态区」的核验信息
```

改动点只有一处：`SystemTabView.swift:734-737` 两张卡的先后对调。理由：设置卡的状态行是摘要，
检测块的「锁定核验」子块是明细，摘要在上、明细在下才符合自上而下的阅读顺序；用户在设置卡
点开总开关后，状态行就在同一张卡里。件E 行内容、检测站点面板与折叠形态不变。

两张卡的职责边界：

| 卡 | 回答的问题 | 包含 | 不包含 |
|---|---|---|---|
| AI 出口 | 锁没锁、锁到哪、现在什么状态、怎么解除、怎么调 | 总开关、分组、地区、期望国家、状态行、解除锁定、高级设置、能力边界 | 任何检测按钮、任何时间戳明细 |
| 出口与 AI 地区 | 此刻出口在哪、AI 服务可用吗、节点上次什么时候核验的 | 立即检测、当前出口、AI 出口、检测时间、［锁定核验子块］、检测站点 | 状态结论、设置项 |

### 3.2 「AI 出口」设置卡：默认层

| # | 行 | 控件 | 显示条件 | 文案 key | 备注 |
|---|---|---|---|---|---|
| D1 | 锁定 AI 出口地区 | Toggle（`settingsToggleRow`） | 总是 | `ui.settings.region_lock_enabled`（不变） | 开启→启用确认弹层；关闭→直接解除（既有） |
| D2 | 远程提示行 | 提示行 | 远程目标 | `ui.settings.region_lock_remote_unavailable`（不变） | |
| D3 | 锁定分组 | 菜单行，禁用只显示 | 已启用且本地 | `ui.settings.region_lock_group`（不变） | |
| D4 | 锁定地区 | 菜单行 | 已启用且本地 | `ui.settings.region_lock_region`（不变） | 改选走改锁确认（D16，不变） |
| D5 | 期望国家 | 国家选择器行（国家选择器件） | 已启用且本地 | 见 `COUNTRY_PICKER_SPEC.md` §2.3 | |
| — | 发丝分隔线 | `Rectangle().fill(nativeSeparator).frame(height: T.stroke)` | 已启用且本地 | — | 先例 `ExitRegionSectionView.swift:134-136` |
| D6 | 状态行 | 图标＋单行文字，相位着色 | 已启用且本地 | §3.6 | 一行，不换行；文字超长尾部截断，悬停提示为同文案 |
| D7 | 原因／待办提示行（0～n 行） | 提示行（`regionLockHintRow` 形态） | 已启用且本地，条件见 §3.6 | §3.6 | 只在需要用户知道或处理时出现 |
| D8 | 操作行 | `[确认恢复]`（条件）… `[解除锁定]`，`appBorderedButtonStyle()` 普通中性样式，`controlSize(.small)` | 已启用且本地 | `ui.proxy.region_lock_confirm_recovery`／`ui.proxy.region_lock_unlock`（不变） | 「确认恢复」只在偏离待确认时出现 |
| — | 发丝分隔线 | 同上 | 已启用且本地 | — | |
| D9 | 高级设置（折叠头） | 折叠头，右侧「已修改 n 项」 | 已启用且本地 | `ui.settings.region_lock_advanced_title`／`_advanced_modified` | 默认收起；§3.3、§3.4 |
| D10 | 能力边界（折叠头） | 折叠头 | 已启用且本地 | `ui.settings.region_lock_boundary_title`（不变） | 默认收起；折叠形态统一到 §3.4 |
| D11 | 仅提醒区 | 提示行×2＋不一致提示＋`[重新开启严格模式]` `[清除仅提醒]` | 存在仅提醒记录且未启用 | 既有 key 不变 | 内容与按钮不变（`regionLockNotifyOnlyArea`，`SystemTabView+RegionLock.swift:59-94`） |

主面板内所有按钮一律 `appBorderedButtonStyle()` 不带 `prominent`，不出现蓝色突出按钮块
（`AppMaterialStyle.swift:61-69`）。

### 3.3 高级层：「高级设置」折叠内的行清单

折叠内容是一组普通设置行，直接排在页面滚动区内，**不含 ScrollView**。每行由「设置行＋其下的
一行白话说明」组成；说明行样式：caption、次要色、左侧缩进到标签文字起点（16＋`T.space6`），
`.frame(maxWidth: .infinity, alignment: .leading)`＋`fixedSize(horizontal: false, vertical: true)`。
悬停提示与说明行用同一句话。

| 序 | 行标签（zh／en） | 控件 | 选项与默认值 | 白话说明（zh） | 变更生效方式 |
|---|---|---|---|---|---|
| A1 | 自动核验频率／Auto-verify frequency | 菜单行 | 仅手动／每 6 小时／每 12 小时／每 24 小时；默认**每 6 小时**（`probeIntervalHours = 6`） | 每隔多久自动逐个检查锁定地区节点的实际出口国家；选「仅手动」后只在你点「重新核验节点」时检查。 | 只写策略并重排周期（`updateRegionLockSettings`，`AppViewModel+RegionLockSettings.swift:141-147`） |
| A2 | 同时核验 IPv6 出口／Also verify IPv6 exit | Toggle | 默认**开**（`probeIPv6 = true`） | 开启时节点要同时通过 IPv4 和 IPv6 两项检查才算合格；网络没有 IPv6 时可以关闭，状态会标注「仅核验 IPv4」。 | 重合成（`regionLockSettingsRequireResynthesis`，:112） |
| A3 | 节点落到其他国家时／When a node exits another country | 菜单行 | 仅提示／提示并重新核验／提示并保持阻断直到我确认；默认**提示并重新核验**（`driftAction = .notifyAndRecheck`） | 核验发现某个节点实际落在别的国家时怎么办。无论选哪项，该节点都会立刻被移出锁定范围，AI 不会改走其他国家。 | 只写策略 |
| A4 | 优先保持当前节点／Keep the current node when healthy | Toggle | 默认**开**（`sticky = true`） | 当前节点正常就一直用它，避免 AI 服务看到频繁变化的 IP；关闭后由内核按延迟自动挑选同国家的节点。 | 重合成（:107） |
| A5 | 严格模式（关闭将解除锁定）／Strict mode (turning off unlocks) | Toggle | 默认**开**（`strict = true`） | 锁定期间，不符合条件的节点一律阻断，AI 分组不会改走其他国家。关闭会解除锁定并改为「仅提醒」。 | 关闭走既有确认（`applyRegionLockStrictToggle`，:352-361） |
| A6 | 其他代理分组也走同一国家／Route other groups through the same country | Toggle | 默认**开**（`alignGeneralExit = true`） | 让 AI 以外的代理分组（如 Google、Telegram）也只用锁定国家的节点；下面可以按分组单独设置。 | 重合成（:108） |
| A6a | 参与的分组（子标题＋计数）＋`[全部参与]` `[全部不参与]` | 子标题行＋两个小按钮 | 仅 A6 开启时显示 | 开：只使用锁定国家的节点；关：保持该分组原来的走法。 | 两个按钮分别把当前全部分组设为参与／不参与 |
| A6b | 〈分组名〉× N（BOSS 配置为 8 个） | Toggle（缩进子行，无图标） | 默认**全部参与**（`generalExcludedGroups = []`） | 同上（悬停提示） | 重合成（:110） |
| A7 | 分组没有同国节点时阻断／Block groups with no same-country node | Toggle | 默认**关**（`generalBlockWhenEmpty = false`）；A6 关闭时整行禁用 | 开启：某个参与的分组在锁定国家没有可用节点时直接阻断它，绝不改走其他国家。关闭：保持它原来的走法并持续提醒。 | 重合成（:109） |
| A8 | 账号所在国家或地区（可选）／Account country or region (optional) | 国家选择器行（国家选择器件 D-d） | 默认**未填写**（`accountRegion = nil`） | 填写 AI 账号注册地的国家或地区后，当前出口与它不一致时会提醒；只作比较，不会自动改锁。 | 只写策略 |

要点：

- A6b 的子行顺序沿用 `runningLaunch?.launch.regionLockMapping?.generalGroups`（`SystemTabView+RegionLock.swift:210`），与配置里的分组顺序一致。
- A7 在 A6 关闭时禁用并把说明换成「需要先打开「其他代理分组也走同一国家」」（`ui.settings.region_lock_general_block_when_empty.disabled`）；现状里它在任何情况下都可改，但没有 A6 时该字段没有作用。
- 「已修改 n 项」的 n 由纯函数 `regionLockAdvancedModifiedCount(_:)` 计算：A1～A8 中与 `RegionLockPolicyRecord()` 默认值不同的字段数（`generalExcludedGroups` 非空计 1，`accountRegion` 非 nil 计 1）；n 为 0 时不显示后缀。目的：让用户知道高级层里有自己改过的东西。

### 3.4 折叠交互

适用于 D9「高级设置」、D10「能力边界」与检测块的标题折叠（§3.5）。

**折叠头样式**：整行 `Button`，`RowButtonStyle`；左侧标题——D9 用
`settingsRowLabel(symbol: "slider.horizontal.3", title:)`，D10 沿用现有的 caption 标题（无图标）；
右侧可选计数（caption、次要色），最右 `chevron.right`（caption semibold、三级色），展开时
`rotationEffect(90°)`；行内边距 `menuRowPadding(vertical: T.space4)`，`contentShape(Rectangle())`。
先例：系统代理例外折叠头（`SystemTabView.swift:487-514`）。

**内容隐藏与动画**（沿用仓库既有写法，`SystemTabView.swift:575-579`、
`ExitRegionSectionView.swift:26-30`）：

```swift
content
    .menuRowPadding(vertical: T.space4)
    .frame(maxHeight: isExpanded ? .infinity : 0, alignment: .top)
    .clipped()
    .opacity(isExpanded ? 1 : 0)
// 容器：
.animation(.spring(response: 0.30, dampingFraction: 0.80), value: isExpanded)
```

不得用 `if isExpanded { … }` 直接增删内容（会跳变），不得在折叠内容里放 `ScrollView` 或
`fixedSize(vertical: true)`。

**高度上报与面板尺寸**：网络页是动态高度页（`RootTab.usesDynamicHeight`，`MenuBarRootView.swift:36-41`），
整页内容经 `reportHeight` 上报（`MenuBarRootView.swift:227`，`HeightReportingModifier.swift:3-16`），
面板高度＝固定区＋`min(内容高, 可用高)`（`PanelLayoutSizing.panelHeight`，`PanelLayoutSizing.swift:14-28`），
可用高以 640 为上限（`StatusItemController.swift:197,663`）。网络页现有内容（代理端口、例外、守护、
企业代理、服务连通性、检测块、设置卡）合计已超过该上限，因此折叠／展开只改变滚动内容高度，面板
高度不变、不抖动；折叠动画期间 `reportHeight` 会多次上报中间值，但 `min(…)` 始终取到上限，不产生
面板尺寸变化。目检项 7 专门验证这一点（本稿为设计稿，未运行应用实测）。

**状态记忆**：三处折叠状态都用 `@AppStorage` 持久化，键名沿用仓库先例
`clashbar.proxy.providers.collapsed`（`ProxyTabView.swift:49`）的命名方式：

| 折叠 | 键 | 默认 |
|---|---|---|
| 高级设置 | `clashbar.regionlock.advanced.expanded` | `false` |
| 能力边界 | `clashbar.regionlock.boundary.expanded` | `false` |
| 检测块内容 | `clashbar.regionlock.exit_check.expanded` | `true`（保持现状默认展开，`ExitRegionSectionView.swift:12`） |

键名集中定义为常量（`RegionLockUIStateKeys`），视图与测试共用，避免散落的字面量。记忆而非每次
收起的理由：调过高级项的用户再次打开面板时不必重新展开；与代理页「提供者折叠」先例
（`ProxyTabView.swift:49`）一致。

### 3.5 合并后的「出口与 AI 地区」块信息架构

一张卡，结构自上而下：

```
[出口与 AI 地区 ▸]                                   [立即检测｜停止]   ← 标题折叠＋唯一检测按钮
┌─ 折叠内容（默认展开）────────────────────────────────────────────┐
│ 〈件E 提示行：远程／通知／路径已变化／未开代理〉                       │  不变
│ 通用出口 IP／位置／运营商／数据中心                                  │  件E，不变
│ ── 发丝分隔 ──                                                      │
│ AI 出口（经 AI 分流）                                                │  件E，不变
│ ChatGPT／Claude／Gemini                                             │  件E，不变
│ 〈自定义站点行、Gemini 提示〉                                        │  件E，不变
│ 检测时间                                      [查看连接] [复制结果]  │  件E，不变
│ ── 发丝分隔 ──                                                      │
│ 锁定核验                              ← 仅「已启用且本地」时渲染     │  新增子块
│ 节点上次核验   10:22／尚未核验                                       │
│ 下次自动核验   16:22            ← 仅自动模式显示                     │
│ [重新核验节点] [链路图]                                              │
│ 〈通用分组提示行 × n〉                                              │
└───────────────────────────────────────────────────────────────────┘
[检测站点 ▸]                                                          件E，不变
```

| 信息 | 常驻／折叠／条件 | 依据 |
|---|---|---|
| 立即检测／停止 | 常驻在标题行，折叠时仍在 | 现状（`ExitRegionSectionView.swift:61-76`） |
| 当前出口四行、AI 三行、检测时间、复制结果 | 折叠内容，默认展开 | 件E 定稿 |
| **锁定核验子块** | 折叠内容；只在 `policy.enabled && !isRemoteTarget` 时渲染 | 远程态不显示上一台机器的结果（既有口径） |
| 节点上次核验 | 子块内常驻 | `regionLockState.lastVerifiedAt`；为 nil 显示「尚未核验」 |
| 下次自动核验 | 子块内，`probeIntervalHours > 0` 时显示 | 现状条件（`SystemTabView+RegionLock.swift:345`） |
| 核验进度 | **不在此处显示**；并入设置卡状态行（§3.6 S3） | 一处一事 |
| 重新核验节点 | 子块内按钮；核验在途时禁用 | 在途判定 `regionLockControl.activeProbe != nil`，并读取 `regionLockProbeActivityTick`（`AppViewModel.swift:926`）驱动刷新；先例 `AppViewModel+RegionLockLinkGraph.swift:110,611` |
| 链路图 | 子块内按钮 | 既有 `presentRegionLockLinkGraph()` |
| 通用分组提示（收窄／未同国／阻断／排除） | 子块内提示行 | `regionLockHintText`（`AppViewModel+RegionLockSettings.swift:565-580`）；是核验结果对通用分组的影响，归明细 |
| 期望国家、实测国家 | **删除独立行** | 期望国家已是设置行 D5；实测国家集合只在「偏离」原因行里以「期望 X，实测 Y」出现（§3.6），AI 三行的括号国家已是用户关心的「此刻出口」 |
| 手选冲突、手选目标不可用、账号地区不一致 | 移到设置卡状态行下（D7） | 都需要用户处理，归状态 |

命名与归位：

| 现状 | 重整后 | key |
|---|---|---|
| 一键检测 | **立即检测**（Check now） | `ui.exit_region.action.check`（改值；`ui.exit_region.empty` 中引用的按钮名同步改） |
| 重新检测 | **重新核验节点**（Re-verify nodes） | `ui.proxy.region_lock_recheck`（改值；代理页锁定组右键菜单共用此 key，`ProxyTabView+RegionLock.swift:160`，同步生效） |
| 上次核验（本机） | 节点上次核验（Nodes last verified） | `ui.settings.region_lock_last_verified`（改值） |
| 下次复核 | 下次自动核验（Next auto-verify） | `ui.settings.region_lock_next_recheck`（改值） |
| （无） | 锁定核验（Lock verification）小标题，样式同「AI 出口」小标题（`ExitRegionSectionView.swift:139-141`） | `ui.settings.region_lock_verify_subtitle`（新增） |
| （无） | 尚未核验（Not yet） | `ui.settings.region_lock_never_verified`（新增） |

### 3.6 状态行

**文案来源**：相位→key 沿用 `regionLockGroupBadgeKey`（`AppViewModel+RegionLockSettings.swift:524-546`，
环境摘要修复后 `.blocked` 统一返回 `ui.proxy.region_lock_reject_blocked`）；设置卡的状态行文字由新增
纯函数 `regionLockSettingsStatusLine` 组装，与代理页徽标共用 key 但允许拼接后缀：

```swift
struct RegionLockStatusLine: Equatable {
    let key: String            // 主文案 key
    let arguments: [String]    // 主文案参数（期望国家、进度）
    let suffixKey: String?     // locked 且 ipv4Only 时为 ui.proxy.region_lock_ipv4_only
    let tint: RegionLockStatusTint   // .positive / .warning / .critical / .neutral
    let symbol: String
}

static func regionLockSettingsStatusLine(
    phase: RegionLockPhase,
    blockedReason: RegionLockBlockedReason?,
    ipv4Only: Bool,
    hasManualConflict: Bool,
    progress: RegionLockProgress?) -> RegionLockStatusLine?
```

`.idle` 返回 nil（S0）；`pendingVerification` 且 `progress != nil` 时主文案 key 取
`ui.proxy.region_lock_pending_progress`。

| # | 条件 | 状态行文字（zh） | 颜色语义 | 图标 | 其下的提示行（D7） | 操作（D8） |
|---|---|---|---|---|---|---|
| S0 | 未启用 | 无状态行 | — | — | — | — |
| S1 | 仅提醒记录 | 仅提醒：期望 `%@` | 中性 | `bell` | 仅提醒说明；检测发现不一致时加一行「AI 出口偏离：期望 X，实测 Y」 | `[重新开启严格模式]` `[清除仅提醒]` |
| S2 | 远程目标 | 远程预览／纯远程时不提供本地锁定设置… | 中性 | `network.badge.shield.half.filled` | — | — |
| S3 | `pendingVerification` | 正在核验出口；有进度时「正在核验出口 n/m」 | 中性 | `arrow.triangle.2.circlepath` | — | `[解除锁定]` |
| S4 | `locked` | 已锁定 `美国 (US)`；ipv4Only 时后缀「· 仅核验 IPv4」 | 正向 | `lock.fill` | — | `[解除锁定]` |
| S5 | `locked`／`pendingVerification` 且存在锁定组的手选冲突 | 与手动选择冲突，请核对 | 警示 | `exclamationmark.circle` | 冲突明细：组「X」的手选「Y」与锁定目标冲突，请核对 | `[解除锁定]` |
| S6 | `blocked` 且 `driftPendingConfirmation` | 已阻断：节点出口尚未核验通过 | 危险 | `exclamationmark.octagon` | 重测已通过，保持阻断至确认 | `[确认恢复]` `[解除锁定]` |
| S7 | `blocked`（其余） | 已阻断：节点出口尚未核验通过 | 危险 | `exclamationmark.octagon` | **原因行**（见下表，必有） | `[解除锁定]` |
| S8 | `applyFailed` | 无法应用地区锁定 | 危险 | `xmark.octagon` | 地区锁定的配置未能生效。首次启用失败会自动撤销，改锁失败会恢复原锁定；请检查内核连接后重试。 | `[解除锁定]` |
| S9 | `protectionUnconfirmed` | 未能确认保护生效，请检查连接 | 警示 | `exclamationmark.shield` | 控制器失联或产物无法验证，正在持续告警；可点「重新核验节点」重试，或解除锁定。 | `[解除锁定]` |

S7 的原因行按 `blockedReason` 与环境采样结果取文案（图标 `exclamationmark.shield`，caption 次要色）：

| 判定顺序 | 条件 | 文案（zh） | key |
|---|---|---|---|
| 1 | `environmentUnequivalenceReason != nil` | 检测环境无法与主核一致：〈字段级原因〉。 | `ui.settings.region_lock_blocked_reason.environment`（环境摘要修复新增，%@ 为 `reasonText`） |
| 2 | `.unverified` | 还没有核验过节点；核验通过前 AI 分组保持阻断。 | `ui.settings.region_lock_blocked_reason.pending`（环境摘要修复新增，改值） |
| 3 | `.unknown` | 上次核验没有得到可信结果（查询服务异常或超时），节点暂不采信；点「重新核验节点」再试。 | `…blocked_reason.unknown`（新增） |
| 4 | `.deviated` | 有节点实测落在其他国家（期望 `%1$@`，实测 `%2$@`），已被移出锁定范围；锁定不会改走其他国家。 | `…blocked_reason.deviated`（新增；参数取 `expectedCountry` 与 `measuredCountries` 排序拼接） |
| 5 | `.unavailable` | 锁定地区「`%1$@`」目前没有落地在 `%2$@` 的节点；锁定保持，不会改走其他国家。 | `…blocked_reason.unavailable`（新增；参数取 `policy.option` 与 `expectedCountry`） |
| 6 | `.optionInvalid` | 锁定地区不可用，或所在分组无法判定；请改选锁定地区，或解除锁定。 | `…blocked_reason.option_invalid`（新增） |

原因判定扩展自环境摘要修复的 `regionLockBlockedReasonHintKey`（该函数对 `.unknown`／`.deviated`／
`.unavailable`／`.optionInvalid` 返回 nil）：本稿要求阻断时必有原因行，故四种原因各补一个 key；判
定函数改为返回「key＋参数」的结构，便于测试逐格核对：

```swift
struct RegionLockBlockedReasonLine: Equatable {
    let key: String
    let arguments: [String]
}

static func regionLockBlockedReasonLine(
    blockedReason: RegionLockBlockedReason?,
    environmentUnequivalenceReason: RegionLockEnvironmentSampleFailure?,
    expectedCountry: String,
    measuredCountries: Set<String>,
    option: String) -> RegionLockBlockedReasonLine?
```

S8 的说明行依据协调器：首次启用应用失败会撤销策略（`RegionLockCoordinator.swift:732-740`），因此
S8 只在改锁失败恢复原锁等路径上短暂可见。

颜色语义固定为四档，与现状一致（`regionLockPhaseTint`，`SystemTabView+RegionLock.swift:459-466`）：
正向＝`nativePositive`、警示＝`nativeWarning`、危险＝`nativeCritical`、中性＝`nativeSecondaryLabel`。

### 3.7 启用前检查

**触发时机**：用户点总开关或代理页「一键开启」时，`requestRegionLockEnable()`
（`AppViewModel+RegionLockSettings.swift:155-162`）在打开启用弹层前计算一次判定，结果存
`regionLockEnablePreflight`（非发布属性，弹层 `onAppear` 读取）。弹层打开期间不重复计算；
用户在弹层内切换分组或地区不改变判定（判定与地区无关）。

**判定条件**（纯函数，输入由调用方装配）：

```swift
enum RegionLockEnablePreflight: Equatable, Sendable {
    case ok
    case willBlock(reason: RegionLockEnableBlockReason)
}

enum RegionLockEnableBlockReason: Equatable, Sendable {
    /// 探测环境无法与主核等价（字段级原因来自环境采样）。
    case environmentUnprovable(RegionLockEnvironmentSampleFailure)
    /// 本机没有可用于核验的内核程序。
    case probeBinaryMissing
}

static func regionLockEnablePreflight(
    sample: RegionLockEnvironmentSample,
    probeBinaryAvailable: Bool) -> RegionLockEnablePreflight
```

| 顺序 | 条件 | 含义 |
|---|---|---|
| 1 | `sample.failure != nil` | 环境摘要采不成（DNS 字段形态无法摘要、企业代理节点缺失或残缺、运行产物不可读或无法解析）→ 核验实例不会发起出站连接，节点全部未知，锁定分组被改写为只剩 REJECT（`RegionLockProbeGlue.swift` 环境摘要采集；`AppViewModel+RegionLockOrchestration.swift:877-883`） |
| 2 | `!probeBinaryAvailable` | 核验用的是本机托管内核（`:882`）；缺失则核验会话无法启动。取值用既有 `hasInstalledManagedMihomoCore()`（`AppViewModel+Initialization.swift:173-175`） |
| — | 其余 | `ok` |

输入装配：环境采样必须**无副作用**。环境摘要修复的 `regionLockProbeEnvironmentSample()` 会写
`regionLockState.environmentUnequivalenceReason` 并记日志，启用前不应改写运行态；本稿把其中的采样
部分抽成 `regionLockEnvironmentSample()`（纯读：取运行产物内容→`RegionLockEnvironmentSampler.sample`），
`regionLockProbeEnvironmentSample()` 改为先调它再做留痕，行为不变。启用弹层只用纯读版本。

**弹层形态**：判定为 `willBlock` 时，在固定说明两段（`SystemTabView+RegionLock.swift:567-577`）与
「锁定分组」行（:579）之间插入一个警示块：圆角矩形（`nativeControlFill` 底，先例
`ExitRegionSectionView.swift:345-348`），内含：

| 元素 | 样式 | 文案 |
|---|---|---|
| 图标 | `exclamationmark.shield`，警示色，与标题同行 | — |
| 标题 | body semibold 主色 | **启用后 AI 将被阻断**（AI will be blocked after enabling） |
| 原因 | caption 次要色，可换行 | 环境不可证：`检测环境无法与主核一致——%@。在修正配置并通过核验之前，AI 分组会一直保持阻断。`；内核缺失：`本机还没有可用于核验的内核程序，无法检查节点出口；在安装内核并通过核验之前，AI 分组会一直保持阻断。` |
| 补充 | caption 三级色 | `你仍然可以开启，开启后按上述状态运行。` |

按钮不变：`[取消]` ＋ 确认按钮；**确认按钮保持可用**（由用户决定是否继续），可用条件仍为既有
`canConfirm`（`SystemTabView+RegionLock.swift:548-557`）。判定为 `willBlock` 时确认按钮的文字由
「开启」改为「**继续启用**」（`ui.settings.region_lock_enable_confirm_despite_block`），让后果写在
按钮上；判定为 `ok` 时弹层与现状一致（按钮仍为「开启」）。
字段级原因文案沿用环境摘要修复的 `app.regionlock.environment_*` 六个 key，经 `reasonText(t:)` 生成，
不含任何地址值。

### 3.8 能力—入口—操作路径—权限对照表

| 能力 | 入口 | 操作路径 | 权限／前提 |
|---|---|---|---|
| 开启锁定（含启用前检查提示） | 设置卡 D1 总开关；代理页候选提示条「一键开启」 | 开关／按钮 → 启用弹层（分组、地区、期望国家、［警示块］） → 「开启」 | 本地目标、未启用、非远程 |
| 解除锁定 | 设置卡 D8；代理页锁定组右键菜单；链路图 | 点「解除锁定」 | 已启用、本地目标 |
| 改选锁定地区／仅改期望国家 | 设置卡 D4／D5；代理页右键「改锁地区」；链路图改锁 | 改选 → 改锁确认弹层 → 「确认」 | 已启用、本地目标 |
| 查看当前出口与 AI 可用性 | 检测块标题行「立即检测」 | 点按钮（首次经隐私确认） | 非远程目标 |
| 重新核验节点 | 检测块「锁定核验」子块；代理页锁定组右键菜单 | 点「重新核验节点」 | 已启用、本地目标、核验不在途 |
| 查看逐节点核验明细 | 检测块「锁定核验」子块「链路图」 | 点「链路图」 | 已启用、本地目标 |
| 确认偏离恢复 | 设置卡 D8「确认恢复」 | 点按钮 | 偏离待确认态 |
| 调整核验频率／IPv6／偏离处置／粘性／严格模式 | 设置卡 D9「高级设置」→ A1～A5 | 展开高级设置 → 改行 | 已启用、本地目标 |
| 让其他代理分组同国／按分组排除／无同国节点时阻断 | 设置卡 D9 → A6～A7 | 展开高级设置 → 开 A6 → 子行开关或「全部参与／全部不参与」 | 已启用、本地目标 |
| 填写账号所在国家或地区 | 设置卡 D9 → A8 | 展开高级设置 → 选择器 | 已启用、本地目标 |
| 了解能力边界 | 设置卡 D10 | 展开 | 已启用、本地目标 |
| 关闭严格模式转仅提醒／重开严格模式／清除仅提醒 | 设置卡 D9 A5；D11 | 关 A5 → 确认；或 D11 按钮 | 已启用（A5）／仅提醒记录（D11） |
| 添加检测站点 | 检测块「检测站点」折叠 | 展开 → 输入 → 添加 | 非远程目标 |

## 4. 「其他代理分组也走同一国家」的展开规则与分组开关呈现

**展开规则**

| 条件 | 结果 |
|---|---|
| A6 关 | 不渲染 A6a／A6b；A7 禁用并显示禁用说明 |
| A6 开 | 渲染 A6a 子标题行与 A6b 全部分组子行；分组来自 `generalGroups`（现状 `SystemTabView+RegionLock.swift:209-218` 的守卫不变） |
| A6 开、分组列表为空 | A6a 显示「参与的分组（0）」，不显示两个按钮，并加一行「当前配置没有可参与的代理分组」 |

**呈现方式**

```
⛶ 其他代理分组也走同一国家                     [●]
   让 AI 以外的代理分组（如 Google、Telegram）也只用锁定国家的节点；下面可以按分组单独设置。
      参与的分组（8）                         [全部参与] [全部不参与]
         开：只使用锁定国家的节点；关：保持该分组原来的走法。
      直接连接                                                        [●]
      代理 QUIC                                                        [●]
      TELEGRAM                                                         [●]
      …
⛔ 分组没有同国节点时阻断                                              [○]
   开启：某个参与的分组在锁定国家没有可用节点时直接阻断它，绝不改走其他国家。关闭：保持它原来的走法并持续提醒。
```

- **子标题行**：缩进到标签文字起点；文字「参与的分组」caption semibold 次要色＋计数（括号内，三
  级色）；右侧两个小按钮「全部参与」「全部不参与」，`appBorderedButtonStyle()`、`controlSize(.small)`、
  caption 字号。两个按钮的意义：BOSS 配置里有 8 个分组，逐个关 8 次不合理。
- **说明行**：子标题下一行 caption 次要色「开：只使用锁定国家的节点；关：保持该分组原来的走法。」
  只出现一次，不在每个分组行下重复。
- **分组子行**：无图标；左侧缩进 16＋`T.space6`（与父行标签文字对齐）；标签为分组原名（不改写、
  不翻译，分组名是用户配置的数据）；右侧 Toggle；悬停提示同说明行。开关语义不变：开＝参与同国收
  窄（从 `generalExcludedGroups` 移除），关＝排除（加入 `generalExcludedGroups`），经
  `regionLockGeneralGroupBinding`（`SystemTabView+RegionLock.swift:240-256`）。
- **全部参与／全部不参与**：一次性写入 `generalExcludedGroups`（参与＝移除当前列表中的全部分组；
  不参与＝追加当前列表中的全部分组），经 `updateRegionLockSettings`，触发现有的重合成路径
  （`regionLockSettingsRequireResynthesis`，`AppViewModel+RegionLockSettings.swift:110`）。
- 分组列表不在 ScrollView 内，行数再多也只是页面滚动区里的普通行。

## 5. 改动面与合并顺序

### 5.1 改动面（行号按 `09fe83b0`）

| 文件 | 改动 | 锚点 |
|---|---|---|
| `Views/MenuBar/SystemTabView+RegionLock.swift` | ① `regionLockSection`：默认层重排——D1～D11；② `regionLockConfigRows` 拆为「默认层行」（分组、地区、期望国家）与「高级层行」（A1～A8）；③ 删除 `regionLockStatusArea` 中的时间行、进度行、重新检测／链路图按钮与通用分组提示，保留状态行、原因／待办提示与操作行；④ 新增折叠组件与说明行组件、`RegionLockUIStateKeys`；⑤ `RegionLockBoundaryView` 改用统一折叠组件；⑥ `RegionLockEnableConsentView` 增加警示块 | `regionLockSection` :22-56；`regionLockConfigRows` :128-238；`regionLockStatusArea` :309-417；`regionLockValueRow` :419-433；`RegionLockBoundaryView` :495-528；启用弹层 :532-684（说明 :562-577，按钮 :633-653，`onAppear` :659-668） |
| `Views/MenuBar/ExitRegionSectionView.swift` | ① 标题按钮文案 key 改值（代码不变）；② `isExpanded` 改 `@AppStorage`；③ `reportRows` 末尾（按钮行 :172-194 之后）追加「锁定核验」子块：发丝分隔＋小标题＋两行时间＋按钮行＋通用分组提示；④ 子块受 `policy.enabled && !isRemoteTarget` 守卫 | `isExpanded` :12；`reportRows` :108-195；`valueRow` :197-220（复用）；小标题样式 :139-141 |
| `Views/MenuBar/SystemTabView.swift` | 网络页两张卡先后对调 | :734-737 |
| `ViewModels/AppViewModel+RegionLockSettings.swift` | ① 新增 `RegionLockStatusLine` 与 `regionLockSettingsStatusLine(…)`（相位→文案 key＋参数＋后缀，含 ipv4Only 后缀与进度）；② 新增 `RegionLockBlockedReasonLine` 与 `regionLockBlockedReasonLine(…)`（扩展并替代环境摘要修复的 `regionLockBlockedReasonHintKey`）；③ 新增 `regionLockAdvancedModifiedCount`；④ 新增 `RegionLockEnablePreflight`／`RegionLockEnableBlockReason`／`regionLockEnablePreflight(sample:probeBinaryAvailable:)`；⑤ `requestRegionLockEnable` 计算并保存判定；⑥ 新增 `setRegionLockGeneralGroupsAll(_ included: Bool)` | `requestRegionLockEnable` :155-162；`regionLockGroupBadgeKey` :524-546（不改）；`regionLockHintText` :565-580 |
| `ViewModels/AppViewModel+RegionLockOrchestration.swift` | 抽出无副作用的 `regionLockEnvironmentSample()`；`regionLockProbeEnvironmentSample()` 改为先调它再留痕 | 环境摘要修复后的 `regionLockProbeEnvironmentSample()`（基准 `regionLockProbeEnvironmentSummary` :1069-1076） |
| `ViewModels/AppViewModel.swift` | 新增 `var regionLockEnablePreflight: RegionLockEnablePreflight = .ok` | `regionLockState` :357 附近 |
| `Views/MenuBar/ProxyTabView+RegionLock.swift` | 无代码改动；右键菜单「重新检测」随 key 改值显示为「重新核验节点」 | :160-162 |
| `Resources/Localization/{zh-Hans,en}.lproj/Localizable.strings` | 新增 30 个 key、改值 17 个、删除 2 个（§9） | zh :844-880（exit_region）、:1093-1181（region_lock） |
| `Tests/ClashBarTests/RegionLockSettingsUITests.swift` | key 数组增删 | :1481-1572 |
| `Tests/ClashBarTests/RegionLockSettingsUXTests.swift`（新） | §6 | — |
| `CHANGELOG.md` | Unreleased 增一条 | — |

### 5.2 合并顺序约束

```
integration ← 环境摘要修复（wt/l4-envsummary，施工中）
           ← 国家选择器（wt/l4-picker，待 D-a／D-c／D-d 拍板后实施）
           ← 本稿
```

本稿依赖前两者的产物，必须最后合入：

| 依赖 | 来自 | 本稿用到的符号 |
|---|---|---|
| 带原因的环境采样 | 环境摘要修复 | `RegionLockEnvironmentSample`／`.failure`、`RegionLockEnvironmentSampleFailure.reasonText`、`regionLockState.environmentUnequivalenceReason`、`regionLockProbeEnvironmentSample()`、`ui.proxy.region_lock_reject_blocked`、`ui.settings.region_lock_blocked_reason.environment／.pending`、`isExitRegionAIBlockedByRegionLock` |
| 期望国家行与账号所属地区行的选择器 | 国家选择器 | `RegionLockCountryPickerRow`（替代 `RegionLockCountryRow` :471-491）、D-d 的账号地区选择器 |

可预见的合并冲突点（三方都改同一文件）：`regionLockConfigRows`（选择器替换 :160 与 :227-237）、
`regionLockStatusArea`（环境摘要修复在 :331 后插入原因提示行）、`AppViewModel+RegionLockSettings.swift`
的 `regionLockGroupBadgeKey` 邻域、两份语言包的 region_lock 段、测试 key 数组。处置口径：以
`09fe83b0` 之后的前两者合入结果为底，本稿在其上重排；本稿对 `regionLockBlockedReasonHintKey` 的扩展
覆盖环境摘要修复的「其余原因不展开」口径（依据 Q6 ②），其余保持。

## 6. 测试计划

新增 `Tests/ClashBarTests/RegionLockSettingsUXTests.swift`，并修改 `RegionLockSettingsUITests.swift`
的 key 数组。纯设计稿不运行测试；以下为实施时的用例清单。

### 6.1 源码扫描式契约测试（先例 `UpgradeAndExitRegionWordingTests.swift:45-79`）

| 用例 | 断言 |
|---|---|
| 折叠隐藏写法 | `SystemTabView+RegionLock.swift` 中每个折叠组件的 `body` 窗口内同时含 `.frame(maxHeight:`、`.clipped()`、`.opacity(` 与 `.animation(.spring(response: 0.30, dampingFraction: 0.80), value:`；全文件不含 `fixedSize(horizontal: false, vertical: true)` 出现在 `ScrollView` 上的组合（文件内本稿不新增 `ScrollView`） |
| 无蓝色突出按钮 | 两个视图文件中 `.appBorderedButtonStyle(` 出现次数 ≥ 现状，且不含 `prominent: true` 与 `.borderedProminent` |
| 分组开关只在 A6 开时渲染 | `regionLockConfigRows` 窗口内 `ForEach(generalGroups` 之前存在 `if policy.alignGeneralExit`（或等价守卫） |
| 锁定核验子块守卫 | `ExitRegionSectionView.swift` 中 `ui.settings.region_lock_verify_subtitle` 之前存在对 `regionLockPolicy?.enabled == true` 与 `isRemoteTarget` 的判定 |
| 折叠状态持久化 | 三个 `@AppStorage(` 声明的键与 `RegionLockUIStateKeys` 常量逐字相等，默认值分别为 `false`／`false`／`true` |
| 卡片顺序 | `SystemTabView.swift` 网络分支中 `self.regionLockSection` 出现在 `ExitRegionSectionView()` 之前 |
| 旧按钮名不残留 | 语言包中不再有值为「一键检测」「重新检测」「上次核验（本机）」「下次复核」的条目 |

### 6.2 状态枚举到文案的映射测试

| 用例 | 输入 | 断言 |
|---|---|---|
| S3 无进度 | `.pendingVerification`，progress nil | `ui.proxy.region_lock_pending` |
| S3 有进度 | progress (12, 64) | 文案含「12/64」 |
| S4 | `.locked`，ipv4Only false | 「已锁定 %@」，参数 `expectedCountry` |
| S4 仅 IPv4 | `.locked`，ipv4Only true | 「已锁定 %@ · 仅核验 IPv4」 |
| S5 | `.locked`＋冲突 | `ui.proxy.region_lock_conflict` |
| S6 | `.blocked`＋`driftPendingConfirmation` | `ui.proxy.region_lock_reject_blocked`＋`ui.settings.region_lock_drift_pending` |
| S7 × 6 种原因 | 环境不可证／`.unverified`／`.unknown`／`.deviated`／`.unavailable`／`.optionInvalid` | 原因行 key 与 §3.6 表逐格一致；`.deviated` 参数为期望与排序拼接的实测；环境不可证优先于其余 |
| S8／S9 | `.applyFailed`／`.protectionUnconfirmed` | key 与提示行 key |
| S0 | `.idle` | 无状态行 |
| 代理页徽标不受影响 | 同一组输入 | `regionLockGroupBadgeKey` 结果与现状测试一致（既有用例不改） |
| 已修改计数 | 默认策略／改 2 项／排除 2 个分组＋填账号地区 | 0／2／2（`generalExcludedGroups` 非空计 1，`accountRegion` 非 nil 计 1） |

### 6.3 折叠状态记忆测试

| 用例 | 断言 |
|---|---|
| 键名与默认值 | `RegionLockUIStateKeys` 三常量与源码扫描结果一致（§6.1） |
| 常量唯一 | 三个键互不相同，且不与仓库既有 `@AppStorage` 键重名（扫描 `Sources/` 的 `@AppStorage("…")` 字面量集合） |

说明：`@AppStorage` 的读写由 SwiftUI 承担，不脱离界面单独测；测试不触碰真实用户默认域。

### 6.4 启用前检查的判定测试

| 用例 | 输入 | 断言 |
|---|---|---|
| 正常 | `sample.failure == nil`，内核存在 | `.ok` |
| 环境不可证 × 6 | `productUnreadable`／`yamlUnparsable`／`dnsField(notAddressList)`／`dnsField(notAddressOrAddressList)`／`corpProxyNodeMissing`／`corpProxyNodeIncomplete` | `.willBlock(.environmentUnprovable(…))`，原因逐项相等 |
| 内核缺失 | `failure == nil`，内核不存在 | `.willBlock(.probeBinaryMissing)` |
| 两者同时 | `failure != nil`，内核不存在 | 环境原因优先 |
| 入口接线 | 测试内核下调用 `requestRegionLockEnable()` | `regionLockEnablePreflight` 被赋值、`isRegionLockEnableSheetVisible == true`、`regionLockState.environmentUnequivalenceReason` 未被改写（纯读） |
| 采样重构等价 | 同一份 YAML 与企业代理预期 | `regionLockEnvironmentSample()` 与 `regionLockProbeEnvironmentSample().summary`／`.failure` 逐项相等（既有环境采样用例不改） |
| 弹层可用条件 | `willBlock` 时 | `canConfirm` 不受判定影响（仍只取决于分组／地区／国家） |
| 文案成对 | §9 新增 key | zh-Hans 与 en 均存在且非空（并入 `testNewLocalizationKeysPairedAndNonEmpty`） |

四步验证：`swiftformat --lint`／`swiftlint`（对照基线零恶化）、`swift build`、`swift test`。

## 7. BOSS 真机目检清单

| # | 看什么 | 怎样算通过 |
|---|---|---|
| 1 | 未启用时打开网络页 | 「AI 出口」卡只有一个总开关；其下「出口与 AI 地区」卡与改前一致（无「锁定核验」子块） |
| 2 | 开启后看「AI 出口」卡 | 只有：总开关、锁定分组、锁定地区、期望国家（国家名＋代码的选择器）、一行状态、解除锁定、高级设置、能力边界；看不到频率／IPv6／粘性／分组开关等 |
| 3 | 状态行一眼可读 | 已锁定时绿色「已锁定 美国 (US)」；关掉 IPv6 核验后显示「已锁定 美国 (US) · 仅核验 IPv4」 |
| 4 | 阻断时原因 | 状态行红色「已阻断：节点出口尚未核验通过」，紧下一行是具体原因（如「检测环境无法与主核一致：……」或「还没有核验过节点……」），不再出现孤零零的「出口未知」 |
| 5 | 启用前检查 | 用 DNS 按域策略为非常规写法的配置（或测试夹具）点总开关：弹层出现「启用后 AI 将被阻断」与原因，确认按钮显示「继续启用」且可点，点「取消」零写入；正常配置下弹层无警示块、按钮为「开启」 |
| 6 | 两块合并 | 「出口与 AI 地区」卡里「检测时间」下方出现「锁定核验」：节点上次核验、下次自动核验、「重新核验节点」「链路图」；全页只有一个「立即检测」和一个「重新核验节点」，没有第二个「检测」按钮 |
| 7 | 面板不抖动 | 在网络页展开／收起「高级设置」「能力边界」「检测块内容」，面板外框尺寸不变，只有滚动内容长短变化；展开后向下滚动能看到全部高级行 |
| 8 | 高级层可读 | 展开高级设置：每一行下有一句白话说明；折叠头右侧显示「已修改 n 项」且 n 与实际改动一致 |
| 9 | 分组开关展开 | 关「其他代理分组也走同一国家」：8 个分组行消失、「分组没有同国节点时阻断」变灰；打开：分组行缩进出现，「全部不参与」后 8 个开关全关、状态行提示通用分组已排除 |
| 10 | 折叠记忆 | 展开高级设置后关闭面板再打开：仍展开；重启应用后仍展开 |
| 11 | 检测与核验各归其位 | 点「立即检测」只刷新「检测时间」与出口行，不触发核验；点「重新核验节点」时该按钮在核验期间灰显，核验结束恢复，「节点上次核验」时间更新 |
| 12 | 远程态 | 切到预览远程：「AI 出口」卡只剩总开关与远程提示，「出口与 AI 地区」卡无「锁定核验」子块 |
| 13 | 英文界面 | 切换英文：新按钮名 Check now／Re-verify nodes、小标题 Lock verification、高级层说明全部为英文，无残留中文 |
| 14 | 代理页一致 | 代理页锁定组右键菜单显示「重新核验节点」；徽标显示与改前一致 |
| 15 | 仅提醒态 | 关闭严格模式并确认后：「AI 出口」卡显示「仅提醒：期望 X」与两个按钮，与改前一致 |

## 8. 决策点

| # | 决策 | 选项 | 小M 建议 | 状态 |
|---|---|---|---|---|
| D-1 | 「立即检测」与「重新核验节点」是两个按钮还是一个 | ① 两个按钮：检测放检测块标题行，核验放「锁定核验」子块，名称用「检测／核验」区分（本稿）；② 一个按钮「全部检测」：先检测再核验，仅在已启用时串联 | **①**。两者耗时差两个量级，隐私确认与在途互斥口径不同；串联会让用户点一下就进入分钟级核验且无法单独取消其一。若 BOSS 更在意「只看到一个按钮」，可选②，代价是核验中不能再单独发起检测 | 待拍板 |
| D-2 | 两张卡的先后 | ① 设置卡在上、检测块在下（本稿）；② 保持现状（检测块在上） | **①**。状态摘要在上、明细在下；开启后状态行就在用户点开关的同一张卡里。②的优点是不动件E 位置 | 待拍板 |

已拍板的 Q5／Q6 不重列；国家选择器的 D-a／D-c／D-d 在 `COUNTRY_PICKER_SPEC.md` 待拍板，本稿结构
不依赖其结果。

## 9. 文案 key 清单

全部走 `tr(...)`，zh-Hans 与 en 成对；key 沿用 `ui.settings.region_lock.*`／`ui.proxy.region_lock.*`／
`ui.exit_region.*`。

### 9.1 新增

| key | zh-Hans | en |
|---|---|---|
| `ui.settings.region_lock_advanced_title` | 高级设置 | Advanced settings |
| `ui.settings.region_lock_advanced_modified` | 已修改 %d 项 | %d changed |
| `ui.settings.region_lock_probe_interval.explain` | 每隔多久自动逐个检查锁定地区节点的实际出口国家；选「仅手动」后只在你点「重新核验节点」时检查。 | How often each node in the locked region is re-checked for its real exit country. Choose Manual to check only when you click Re-verify nodes. |
| `ui.settings.region_lock_probe_ipv6.explain` | 开启时节点要同时通过 IPv4 和 IPv6 两项检查才算合格；网络没有 IPv6 时可以关闭，状态会标注「仅核验 IPv4」。 | On: a node must pass both the IPv4 and IPv6 checks. Turn off if your network has no IPv6; the status then shows IPv4 only. |
| `ui.settings.region_lock_drift_action.explain` | 核验发现某个节点实际落在别的国家时怎么办。无论选哪项，该节点都会立刻被移出锁定范围，AI 不会改走其他国家。 | What to do when a node is found exiting from another country. In every case the node is removed from the lock immediately and AI never switches to another country. |
| `ui.settings.region_lock_sticky.explain` | 当前节点正常就一直用它，避免 AI 服务看到频繁变化的 IP；关闭后由内核按延迟自动挑选同国家的节点。 | Keep using the current node while it works, so AI services do not see a changing IP. Turn off to let the core pick the fastest node in the same country. |
| `ui.settings.region_lock_strict.explain` | 锁定期间，不符合条件的节点一律阻断，AI 分组不会改走其他国家。关闭会解除锁定并改为「仅提醒」。 | While locked, any node that does not qualify is blocked and AI never switches to another country. Turning this off unlocks and switches to notify-only. |
| `ui.settings.region_lock_align_general_exit.explain` | 让 AI 以外的代理分组（如 Google、Telegram）也只用锁定国家的节点；下面可以按分组单独设置。 | Make non-AI groups (such as Google or Telegram) use only nodes in the locked country; set each group below. |
| `ui.settings.region_lock_general_groups_header` | 参与的分组 | Participating groups |
| `ui.settings.region_lock_general_groups_hint` | 开：只使用锁定国家的节点；关：保持该分组原来的走法。 | On: use only nodes in the locked country. Off: leave the group unchanged. |
| `ui.settings.region_lock_general_groups_empty` | 当前配置没有可参与的代理分组 | No proxy groups available in the current configuration |
| `ui.settings.region_lock_general_groups_all_on` | 全部参与 | Include all |
| `ui.settings.region_lock_general_groups_all_off` | 全部不参与 | Exclude all |
| `ui.settings.region_lock_general_block_when_empty.explain` | 开启：某个参与的分组在锁定国家没有可用节点时直接阻断它，绝不改走其他国家。关闭：保持它原来的走法并持续提醒。 | On: block a participating group when it has no usable node in the locked country; never switch to another country. Off: keep its current route and keep reminding. |
| `ui.settings.region_lock_general_block_when_empty.disabled` | 需要先打开「其他代理分组也走同一国家」 | Turn on Route other groups through the same country first |
| `ui.settings.region_lock_account_region.explain` | 填写 AI 账号注册地的国家或地区后，当前出口与它不一致时会提醒；只作比较，不会自动改锁。 | Enter the country or region of your AI account; you are warned when the current exit differs. Comparison only; the lock never changes on its own. |
| `ui.settings.region_lock_verify_subtitle` | 锁定核验 | Lock verification |
| `ui.settings.region_lock_never_verified` | 尚未核验 | Not yet |
| `ui.proxy.region_lock_pending_progress` | 正在核验出口 %d/%d | Verifying exits %d/%d |
| `ui.settings.region_lock_blocked_reason.unknown` | 上次核验没有得到可信结果（查询服务异常或超时），节点暂不采信；点「重新核验节点」再试。 | The last verification returned no trustworthy result (query service error or timeout); nodes are not trusted yet. Click Re-verify nodes to try again. |
| `ui.settings.region_lock_blocked_reason.deviated` | 有节点实测落在其他国家（期望 `%1$@`，实测 `%2$@`），已被移出锁定范围；锁定不会改走其他国家。 | Some nodes exit from another country (expected %1$@, measured %2$@) and were removed from the lock; the lock never switches to another country. |
| `ui.settings.region_lock_blocked_reason.unavailable` | 锁定地区「`%1$@`」目前没有落地在 `%2$@` 的节点；锁定保持，不会改走其他国家。 | Region "%1$@" currently has no node exiting in %2$@; the lock stays and never switches to another country. |
| `ui.settings.region_lock_blocked_reason.option_invalid` | 锁定地区不可用，或所在分组无法判定；请改选锁定地区，或解除锁定。 | The locked region is unavailable or its group cannot be determined; choose another region or unlock. |
| `ui.settings.region_lock_status_apply_failed_hint` | 地区锁定的配置未能生效。首次启用失败会自动撤销，改锁失败会恢复原锁定；请检查内核连接后重试。 | The lock could not be applied. A failed first enable is undone automatically; a failed change restores the previous lock. Check the core connection and try again. |
| `ui.settings.region_lock_status_unconfirmed_hint` | 控制器失联或产物无法验证，正在持续告警；可点「重新核验节点」重试，或解除锁定。 | The controller is unreachable or the product cannot be verified; warnings continue. Click Re-verify nodes to retry, or unlock. |
| `ui.settings.region_lock_preflight_block_title` | 启用后 AI 将被阻断 | AI will be blocked after enabling |
| `ui.settings.region_lock_preflight_env_body` | 检测环境无法与主核一致——%@。在修正配置并通过核验之前，AI 分组会一直保持阻断。 | The verification environment cannot match the main core: %@. AI groups stay blocked until the configuration is fixed and verification passes. |
| `ui.settings.region_lock_preflight_binary_body` | 本机还没有可用于核验的内核程序，无法检查节点出口；在安装内核并通过核验之前，AI 分组会一直保持阻断。 | The core binary used for verification is not installed, so node exits cannot be checked. AI groups stay blocked until it is installed and verification passes. |
| `ui.settings.region_lock_preflight_continue_hint` | 你仍然可以开启，开启后按上述状态运行。 | You can still turn it on; it will run as described above. |
| `ui.settings.region_lock_enable_confirm_despite_block` | 继续启用 | Enable anyway |

### 9.2 改值（key 不变）

| key | 现值（zh） | 新值（zh） | 新值（en） |
|---|---|---|---|
| `ui.settings.region_lock_probe_interval` | 落地实测频率 | 自动核验频率 | Auto-verify frequency |
| `ui.settings.region_lock_probe_interval.hours` | %d 小时 | 每 %d 小时 | Every %d hours |
| `ui.settings.region_lock_probe_ipv6` | 校验 IPv6 出口 | 同时核验 IPv6 出口 | Also verify IPv6 exit |
| `ui.settings.region_lock_drift_action` | 偏离时 | 节点落到其他国家时 | When a node exits another country |
| `ui.settings.region_lock_drift_action.notify_recheck` | 提示＋重测 | 提示并重新核验 | Notify and re-verify |
| `ui.settings.region_lock_drift_action.notify_recheck_block` | 提示＋重测并保持阻断至确认 | 提示并保持阻断直到我确认 | Notify and stay blocked until I confirm |
| `ui.settings.region_lock_sticky` | 粘性出口 | 优先保持当前节点 | Keep the current node when healthy |
| `ui.settings.region_lock_align_general_exit` | 通用代理出口与 AI 同国 | 其他代理分组也走同一国家 | Route other groups through the same country |
| `ui.settings.region_lock_general_exclude.help` | 开＝参与同国收窄；关＝排除该组（不改写）。 | 同 `…general_groups_hint` | 同 `…general_groups_hint` |
| `ui.settings.region_lock_general_block_when_empty` | 通用组在锁定国家无节点时阻断 | 分组没有同国节点时阻断 | Block groups with no same-country node |
| `ui.settings.region_lock_account_region` | 账号所属地区（可选） | 账号所在国家或地区（可选） | Account country or region (optional) |
| `ui.settings.region_lock_last_verified` | 上次核验（本机） | 节点上次核验 | Nodes last verified |
| `ui.settings.region_lock_next_recheck` | 下次复核 | 下次自动核验 | Next auto-verify |
| `ui.settings.region_lock_blocked_reason.pending` | 尚无核验记录。 | 还没有核验过节点；核验通过前 AI 分组保持阻断。 | Nodes have not been verified yet; AI groups stay blocked until verification passes. |
| `ui.exit_region.action.check` | 一键检测 | 立即检测 | Check Now（不变） |
| `ui.exit_region.empty` | 尚未检测，点击「一键检测」发起。 | 尚未检测，点击「立即检测」发起。 | Not checked yet. Click Check Now to run.（不变） |
| `ui.proxy.region_lock_recheck` | 重新检测 | 重新核验节点 | Re-verify nodes |

`ui.settings.region_lock_strict`（严格模式（关闭将解除锁定））与各 `.help` 既有 key 不改值；help
继续作为悬停的正式说明，说明行是白话版。

### 9.3 删除

| key | 原用途 | 处置 |
|---|---|---|
| `ui.settings.region_lock_progress` | 状态区「核验进度 %d/%d」提示行 | 全仓唯一调用方是状态区（`SystemTabView+RegionLock.swift:352`）；进度并入状态行（`ui.proxy.region_lock_pending_progress`）后删除，并从测试 key 数组（`RegionLockSettingsUITests.swift:1516`）移除 |
| `ui.settings.region_lock_measured_country` | 状态区「实测国家」行 | 全仓唯一调用方是状态区（`SystemTabView+RegionLock.swift:338`）；该行删除后无调用方，删除并从测试 key 数组（`RegionLockSettingsUITests.swift:1513`）移除 |

被删除的独立行中，「期望国家」所用 key `ui.settings.region_lock_expected_country` 仍由选择器行
使用，不删。

## 10. 未确认事项与验证状态

| 事项 | 状态 | 确认方法 |
|---|---|---|
| 网络页内容高度超过 640 上限，折叠不改变面板高度 | 按代码路径推断，未运行应用实测 | 目检项 7 |
| 折叠动画期间 `reportHeight` 的中间值不引起面板尺寸变化 | 同上（`PanelLayoutSizing.panelHeight` 取 `min`） | 目检项 7；若出现抖动，改为在折叠动画期间冻结上报（技术细节，实施时定） |
| 环境摘要修复合入后的最终函数名与 key | 以其未提交改动为准，已实读 diff | 合入后按实读更新 §5 锚点 |
| 国家选择器 D-d 的账号地区列表范围 | 待拍板（`COUNTRY_PICKER_SPEC.md`） | 不影响本稿结构；A8 的选项以选择器件为准 |

本稿引用的全部代码位置均按 `09fe83b0` 实读；环境摘要修复的函数与 key 按其工作副本的未提交
改动实读。
