# 地区锁定「期望国家」国家选择器设计稿

> 状态：**初版，待 BOSS 拍板决策点 D-a／D-c／D-d，并走评审闭环；未定稿不得派实施**。
> 基准：`integration` 分支 `a379738e`。前提：并行修复（工作副本 `wt/l4-derivation`，新增
> `RegionCountryTable.suggestedCountryCode(forOption:)`）先于本稿合入。

## 阅读指引

本稿只覆盖地区锁定「期望国家」的输入形态：推导不出或有歧义时不再出现自由文本输入框，
改为国家选择器。期望国家的含义、核验流程、策略字段与编排均不变（见 `CORE_UPGRADE_SPEC.md`
件L）。全文分四块：交互与状态（§1～§2）、搜索与数据源（§3）、决策点（§4）、实施口径
（§5～§8）。

## 0. 范围与基准

### 0.1 范围

| 项 | 内容 |
|---|---|
| 输入形态 | 「期望国家」在**启用确认弹层、改锁确认弹层、设置页**三处统一为国家选择器：附着式弹出菜单＋顶部搜索框＋完整国家列表＋当前选中标记 |
| 推导 | 期望国家默认由锁定地区推导：先按**组名**推导，组名推导不出或有歧义时再按**组内节点名**推导（§3.5）；推导结果三态：推导成功／有歧义／推导不出 |
| 移除 | 自由文本输入框及其「多写法归一失败」提示不再出现；归一能力转为搜索的精确命中层（§3.4） |
| 不在范围 | 远程预览／纯远程（整区禁用的既有口径不变）；Windows 端（§8）；账号所属地区行（决策点 D-d） |

### 0.2 代码基线与前提

| 事实 | 位置（`a379738e`） |
|---|---|
| 启用弹层／改锁弹层由根视图以 `.sheet` 呈现 | `Views/MenuBar/Root/MenuBarRootView.swift:191-196` |
| 启用弹层：推导成功走只读值行、否则走文本输入行；初值与切换选项取 `regionLockSuggestedCountry(for:)` | `Views/MenuBar/SystemTabView+RegionLock.swift:532-684`（分支 :609-622，初值 :666-667，切换 :671-683） |
| 改锁弹层：同样的双分支；解析函数 `regionLockChangeCountryResolution` | 同文件 :688-789（分支 :737-750） |
| 设置页期望国家行是文本输入行，提交调 `requestRegionLockChange(option:proposedCountry:)` | 同文件 :471-491（:478 组件，:485-487 提交） |
| 只读／输入双态模型 `RegionLockCountryResolution`（`displayedCountry`／`draft`／`isReadOnly`／`effectiveCountry`／`isCountryFilled`） | `ViewModels/AppViewModel+RegionLockSettings.swift:69-89` |
| 确认入口接收自由文本并归一，失败置 `regionLockSettingsNotice` | 同文件 `confirmRegionLockEnable` :169-186、`confirmRegionLockChange` :306-314、`resolveRegionLockCountryInput` :328-346 |
| 组名推导只有「名称完全相等」一种规则（`countryCode(for:)`） | `Services/RegionLockCandidateDetection.swift:81-83` |
| 组名推导的三个调用点 | `AppViewModel+RegionLockSettings.swift:507-509`、`AppViewModel+RegionLockOrchestration.swift:281`、`AppViewModel+RegionLockLinkGraph.swift:200` |
| 候选计数遍历 `SubtreeWalker`（可拿到子树全部候选的 `name`） | `Services/RegionLockProbeGlue.swift:54-125` |
| 附着式弹出菜单默认不接键盘焦点、自带 ScrollView | `Core/UI/Components/AttachedPopoverMenu.swift:23-41`（:26-27） |
| 带搜索框的附着式弹出菜单先例（代理页节点列表） | `Views/MenuBar/ProxyProvidersAndGroupsView.swift:275-278`（`allowsKeyFocus: true, scrollsContent: false`）、:614-824（搜索框 :756-804、高度上报 :702-729、Esc :717-723） |
| 共享设置行组件：`SettingsMenuRow`／`SettingsValueRow`／`SettingsTextFieldRow` | `Core/UI/Components/SettingsRows.swift:48-150` |
| `SettingsValueRow` 与 `SettingsTextFieldRow` 的调用方只在期望国家行 | `SystemTabView+RegionLock.swift:478,610,615,738,743`（全仓无其它调用） |

并行修复尚未落地：`wt/l4-derivation` 与 `integration` 同在 `a379738e`、无新提交。本稿引用的
`suggestedCountryCode(forOption:)` 以任务书口径为准，**未在代码中实读**；确认方法：该分支合入后
在 `RegionLockCandidateDetection.swift` 内检索该方法。

### 0.3 与已定口径的关系

- **D28**（`CORE_UPGRADE_SPEC.md:508`）：「默认由所选锁定地区自动推导」保留；「只读展示」与
  「推导不出时手填」两部分由本稿更新为「推导并预选、可在选择器中改选（D-a）」与「推导不出时
  从国家选择器选择」。「同一个国家的多种写法」由手填归一转为搜索匹配（§3.3）。
- **D12**（`CORE_UPGRADE_SPEC.md:492`）：候选组识别不变；代理页一键开启仍进入同一个启用确认弹层，
  弹层内期望国家行的形态随本稿变化。

### 0.4 实测依据（本机，Foundation 独立脚本）

| 事实 | 结果 |
|---|---|
| `Locale.Region.isoRegions` | 292 项，其中含 24 个 UN M49 区域码（`001`～`419`）与 4 个超国家码 `EU`／`EZ`／`QO`／`UN`；两位字母码 261 个，剔除 4 个超国家码后为 **257 个国家** |
| `Locale.Region.isoCountries` | **不存在**（SDK 无此成员） |
| 本地化名称 | 292 项在 `zh-Hans` 与 `en` 下均有名称；两种语言内均无重名 |
| 中文名排序 | 用显式 `Locale(identifier: "zh-Hans")` 比较为拼音序；用 `en` locale 或纯 `<` 比较退化为码点序。`localizedStandardCompare` 跟随进程 locale，不能保证与界面语言一致 |
| 搜索样例 | 「美国」命中美国与美国本土外小岛屿；「America」在英文名中**匹配不到** United States，只能靠随包别名命中；「us」在英文名中包含命中 7 项，代码精确命中 1 项 |
| 现有两位码白名单 | `registeredTwoLetterCodes`（`RegionLockCandidateDetection.swift:146-147`）取自全部 `isoRegions`，会把 `UN`／`EU`／`EZ`／`QO` 当作国家码放行 |
| 随包对照表 | `region-country-codes.json` 共 106 个键、覆盖 27 个国家码 |

## 1. 交互设计

### 1.1 选择器形态

选择器由「锚点控件」与「弹层」两部分组成，三处接入使用同一组件 `RegionLockCountryPickerRow`。

**锚点控件**：沿用 `SettingsMenuRow` 的外观——图标＋标题在左，值文本＋右箭头在右，控件宽度取
`SettingsRowMetrics.menuControlWidth`（`SettingsRows.swift:23-26`）。值文本规则：

| 状态 | 值文本 |
|---|---|
| 已选国家 | `AppViewModel.regionLockCountryDisplayText(code, language:)`，即「国家名 (代码)」（`AppViewModel+RegionLockSettings.swift:295-301`） |
| 未选国家 | 占位「请选择国家」，次要色 |

**弹层**：`AttachedPopoverMenu(width: 260, maxHeight: 248, allowsKeyFocus: true, scrollsContent: false)`，
宽度经 `SettingsMenuRow.popoverWidth` 传入（锚点控件仍为 `menuControlWidth`）。内容自上而下：

1. 标题行「期望国家」＋计数徽标：未筛选显示总数，筛选中显示「命中数/总数」（先例
   `countBadgeText`，`ProxyProvidersAndGroupsView.swift:685-690`）。
2. 搜索框：放大镜图标＋无样式文本框＋清除按钮，高度 24，样式与先例搜索框一致（:756-804）。
3. 分隔线。
4. 国家列表：`ScrollView(.vertical)` 内逐行 `AttachedPopoverMenuItem`（前导对勾、标题
   「国家名 (代码)」、单行中间截断）。命中为空时显示一行「没有匹配的国家」（不可点）。

尺寸与滚动：

- 行高约 20（正文 13＋上下各 2），`maxHeight: 248` 下可见约 9 行，其余滚动；列表不足 9 行时
  弹层高度随内容收缩。`sideAttachedPlacement` 会按屏幕可用高度与宽度夹取（`Core/Utils/PanelGeometry.swift:133-187`）。
- 弹层高度由内容上报：顶部区域与列表分别 `reportHeight`，求和后经
  `SideAttachedPopoverFocus.updatePreferredContentHeight` 设定面板高度（先例 :702-729）。键入搜索词时
  列表高度随之变化，但弹层顶边锚定不变（`AttachedPopoverMenu.swift:551-592`）。
- 弹层是独立的 `SideAttachedMenuPanel`，不在菜单栏面板内，**不参与** `PopoverLayoutModel`／
  `HeightReportingModifier` 的面板高度上报；设置页把文本输入行换成菜单行后行高不变（两种行都是
  `menuRowPadding(vertical: T.space4)` 的单行内容），菜单栏面板高度不受影响。

行为：

| 操作 | 结果 |
|---|---|
| 悬停锚点 150ms 或点击锚点 | 打开弹层（既有行为，`AttachedPopoverMenu.swift:48-71,136-142`） |
| 打开时搜索框为空 | 显示完整列表；已选国家带对勾，并滚动到该行居中 |
| 点击搜索框 | `SideAttachedPopoverFocus.requestKeyFocus()` 取键盘焦点后开始输入（先例 :763-777）；打开时不自动取焦点 |
| 输入 | 即时筛选与排序（§3.3），计数徽标同步 |
| Esc | 搜索词非空则清空；否则关闭弹层（先例 :717-723） |
| 点击某国 | 记为已选、关闭弹层、通知接入方 |
| 鼠标移出锚点与弹层 | 关闭（既有行为） |

`SettingsMenuRow` 增加 `allowsKeyFocus`（默认 `false`）与 `scrollsContent`（默认 `true`）两个参数并
透传给 `AttachedPopoverMenu`，既有调用点行为不变。

### 1.2 三处接入

| 位置 | 初值 | 选中后 | 约束 |
|---|---|---|---|
| 启用确认弹层 `RegionLockEnableConsentView` | 打开时取当前地区的推导结果：推导成功则预选该国家，否则为空；切换分组或地区时按新地区的推导结果重置 | 更新本地已选国家 | 「开启」按钮可用条件：分组与地区非空、地区可选（非空池且可判定）、已选国家非空。不可用时按钮灰显，原因见提示行 |
| 改锁确认弹层 `RegionLockChangeConfirmView` | 同选项改国家：预选设置页选中的国家；换选项：按新地区的推导结果预选或为空 | 更新本地已选国家 | 「确认」按钮可用条件沿用 `regionLockChangeConfirmable`（`AppViewModel+RegionLockSettings.swift:268-275`），国家为空即不可用 |
| 设置页「期望国家」行（`regionLockConfigRows`，`SystemTabView+RegionLock.swift:160`） | 当前策略的期望国家 | 与现值相同则无操作；不同则调 `requestRegionLockChange(option: policy.option, proposedCountry: 选中码)` 进入改锁确认弹层（D16：先确认后写入） | 仅已启用且本地目标时可用 |

弹层内「期望国家」行下方设一个提示行（说明字，`nativeSecondaryLabel`；推导不出或有歧义时用
警示色图标），只显示一条，内容见 §2.2。两份弹层中原有的 `regionLockSettingsNotice` 文本行保留
（其它拦截提示仍经它显示）。

改锁确认请求 `RegionLockChangeRequest` 新增字段 `countrySuggestion`（新地区的推导三态），由
`requestRegionLockChange` 在创建请求时一并计算；改锁弹层只读请求字段，不在视图 `body` 内做推导。

### 1.3 能力—入口—操作路径—权限对照表

| 能力 | 入口 | 操作路径 | 权限／前提 |
|---|---|---|---|
| 开启时指定期望国家 | 系统页「AI 出口」开关；代理页候选提示条「一键开启」 | 开关或按钮 → 启用确认弹层「期望国家」行 → 打开选择器 → 搜索或滚动 → 点国家 → 「开启」 | 本地目标、未启用、非远程 |
| 改锁时指定期望国家 | 设置页「锁定地区」行改选；代理页右键改锁；链路图改锁入口 | 任一入口 → 改锁确认弹层「期望国家」行 → 打开选择器 → 点国家 → 「确认」 | 已启用、本地目标 |
| 仅改期望国家 | 设置页「期望国家」行 | 点开选择器 → 点国家 → 改锁确认弹层 → 「确认」 | 已启用、本地目标 |
| 自动推导（组名→节点名） | 无需操作 | 推导成功的国家已预选，提示行注明可改选 | 同上 |
| 按国家名／代码／别名搜索 | 选择器顶部搜索框 | 点击搜索框 → 输入 → 列表即时筛选 | 无 |

## 2. 状态与文案

### 2.1 推导三态

```swift
enum RegionLockCountrySuggestion: Equatable, Sendable {
    case derived(code: String)      // 推导成功：唯一国家
    case ambiguous(codes: [String]) // 有歧义：识别出多个国家且无一个达到采纳条件
    case unresolved                 // 推导不出
}
```

推导顺序与采纳条件见 §3.5。`RegionLockRegionOption` 新增 `countrySuggestion` 字段，与
`candidateCount` 在同一遍遍历中算出（§3.5）。

### 2.2 各处显示与按钮状态

选择器的已选状态（`selection: String?`）与推导三态共同决定显示：

| 推导状态 | 已选国家 | 选择器值 | 提示行 | 开启／确认 |
|---|---|---|---|---|
| `derived` | 等于推导值 | 国家名 (代码) | 「已按地区名自动推导，可改选」（D-c 采纳时显示；否则无提示行） | 可用（其它条件满足时） |
| `derived` | 改选为其它国家 | 国家名 (代码) | 无 | 可用 |
| `ambiguous` | 空 | 「请选择国家」 | 「地区名可能指向多个国家（候选列表），请选择期望国家」 | 灰显 |
| `ambiguous` | 用户已选 | 国家名 (代码) | 无 | 可用 |
| `unresolved` | 空 | 「请选择国家」 | 「无法从地区名识别国家，请选择期望国家」 | 灰显 |
| `unresolved` | 用户已选 | 国家名 (代码) | 无 | 可用 |

- 启用弹层中「地区不可选」（空池／不可判定）的原因沿用地区选项行的既有标注（「当前无节点」
  「无法判定候选」，`RegionLockRegionOption.labelText`，`AppViewModel+RegionLockSettings.swift:20-28`），
  不另设提示。
- 改锁弹层的「确认」按钮在同选项且已选国家等于现值时同样灰显（既有幂等口径）。
- 设置页行始终显示策略中的期望国家，不显示推导状态（策略不记录国家来自推导还是手选）。
- 候选列表文案用 `regionLockCountryDisplayText` 逐个生成，以「、」连接，最多列 3 个。

### 2.3 文案 key 清单

| key | zh-Hans | en | 用途 |
|---|---|---|---|
| `ui.settings.region_lock_country_pick_placeholder` | 请选择国家 | Choose a country | 选择器未选时的值文本 |
| `ui.settings.region_lock_country_pick_search_placeholder` | 搜索国家、代码或别名 | Search country, code or alias | 搜索框占位 |
| `ui.settings.region_lock_country_pick_clear_search` | 清除搜索 | Clear search | 清除按钮的无障碍标签与悬停提示 |
| `ui.settings.region_lock_country_pick_no_match` | 没有匹配的国家 | No matching country | 空结果行 |
| `ui.settings.region_lock_country_pick_hint_derived` | 已按地区名自动推导，可改选 | Derived from the region name; you can change it | 提示行（D-c 采纳时新增） |
| `ui.settings.region_lock_country_pick_hint_ambiguous` | 地区名可能指向多个国家（%@），请选择期望国家 | The region name could match several countries (%@); choose the expected country | 提示行 |
| `ui.settings.region_lock_country_pick_hint_unresolved` | 无法从地区名识别国家，请选择期望国家 | The region name does not identify a country; choose the expected country | 提示行 |
| `ui.settings.region_lock_expected_country.help`（改写） | 期望国家用于核验该地区的出口；默认按地区名推导，可在列表中改选。 | The expected country is used to verify this region's exit. It is derived from the region name by default and can be changed in the list. | 设置页行与弹层行的悬停说明 |

删除（自由文本入口移除后无引用）：`ui.settings.region_lock_country_placeholder`、
`ui.settings.region_lock_country_unrecognized`、`ui.settings.region_lock_country_multiple`
（`zh-Hans.lproj/Localizable.strings:1134,1136,1137`，`en.lproj` 同行号）。两份语言包成对增删；
`RegionLockSettingsUITests.testNewLocalizationKeysPairedAndNonEmpty` 的 key 清单同步增删。

## 3. 搜索与数据源

### 3.1 列表来源与过滤

完整列表取**系统数据**：`Locale.Region.isoRegions` 过滤为「两位 ASCII 字母且不属于
{`EU`, `EZ`, `QO`, `UN`}」的国家码（本机 257 项）。不使用已废弃的 `Locale.isoRegionCodes`，
也不把数量写死在代码或测试里。

每个国家构成一个条目：

```swift
struct RegionCountrySearchEntry: Equatable, Sendable {
    let code: String
    let localizedName: String   // 界面语言名称；取不到名称时为代码
    let otherLanguageName: String
    let aliases: [String]        // 随包对照表中指向该码的全部键（装载时已归一：小写、去空白）
}
```

- 名称：`Locale(identifier: 界面语言 == .zhHans ? "zh-Hans" : "en").localizedString(forRegionCode:)`，
  与 `regionLockCountryDisplayText` 同一口径（不用 `AppLanguage.localeIdentifier`，原因见该函数注释）。
- 别名：`RegionCountryTable.load()?.regions` 按值分组（随包表作别名补充，不作为列表来源）。
- 条目集按界面语言缓存（`@MainActor` 静态缓存，与 `RegionCountryTable.load()` 同法），
  界面语言切换时重建。

### 3.2 排序

空搜索时按界面语言的国家名排序，同名以代码决胜：
`localizedName.compare(other, options: [.caseInsensitive, .diacriticInsensitive], range: nil, locale: Locale(identifier: 界面语言标识))`。
**必须显式传入界面语言 locale**：纯 `<` 或 `en` locale 下中文名退化为码点序（§0.4）。筛选结果按「命中层级 → 排序序」排列。

XK（科索沃）等用户自分配码：系统给出名称（本机 zh「科索沃」）即照常显示；本稿不对单个码做
特殊处理，列表与系统数据保持一致。

### 3.3 搜索语义

| 项 | 口径 |
|---|---|
| 分词 | 输入去首尾空白后按空白切分，空串丢弃；**每个词都要命中**同一条目（与先例 `ProxyNodeSearchFilter` 一致，`ProxyProvidersAndGroupsView.swift:604-612`） |
| 归一 | 词与被匹配文本都做：去首尾空白→全角转半角→去变音符号→小写→去空格与制表符（首尾空白、小写、去空白三步与 `RegionCountryTable.normalize` 一致，`RegionLockCandidateDetection.swift:85-91`；全角转半角与去变音符号为新增） |
| 匹配范围 | 界面语言名、另一支持语言名、两位码、随包别名 |
| 命中层级（数值小者优先） | 1 词经 `resolveCountryInput` 精确归一到该码（代码、中英文名、别名如 America／usa／狮城，「US, 美国」这类并列写法同样命中）；2 界面语言名前缀；3 另一语言名前缀；4 界面语言名包含；5 另一语言名或别名包含 |
| 条目层级 | 取各词命中的最小层级；任一词无层级则不命中 |
| 结果排序 | 层级升序，同层按 §3.2 排序序 |
| 空结果 | 显示「没有匹配的国家」 |

实现为纯函数 `RegionCountrySearchFilter.rank(entry:tokens:) -> Int?` 与
`RegionCountrySearchFilter.filter(entries:tokens:) -> [RegionCountrySearchEntry]`，条目由调用方注入，
不依赖系统 Locale，便于单测。

### 3.4 多写法归一能力的去向与函数处置

「同一国家的多种写法归一」不再服务于自由文本输入，转为两层用途：搜索的第 1 层精确命中（§3.3）
与确认入口的防御校验。处置如下，不留无调用方的代码：

| 函数／类型 | 现状 | 处置 |
|---|---|---|
| `RegionCountryTable.resolveCountryInput`（`RegionLockCandidateDetection.swift:121-141`） | 自由文本归一，调用方为三个确认／请求入口 | **保留**：搜索精确命中层＋确认入口防御校验 |
| `RegionLockCountryInputResolution`（:97-106） | 归一结果枚举 | **保留**；`.unrecognized`／`.multipleCountries` 在搜索层表示「无精确命中」 |
| `fallbackTwoLetterCode`／`registeredTwoLetterCodes`（:146-157） | 两位码回退，白名单含超国家码 | **保留并收窄**：白名单改为 §3.1 的国家码集合（单一来源 `RegionCountryTable.countryCodes`），`UN`／`EU` 等不再被当作国家 |
| `AppViewModel.resolveRegionLockCountryInput`（`AppViewModel+RegionLockSettings.swift:328-346`） | 归一并置 `regionLockSettingsNotice` | **删除**（自由文本失败提示随入口消失） |
| `confirmRegionLockEnable(group:option:country:)`（:169-186） | 接收自由文本 | **签名不变**：`country` 语义改为两位码；经 `resolveCountryInput` 不是 `.resolved` 时与空输入同路——关闭弹层、零写入 |
| `confirmRegionLockChange(country:)`（:306-314） | 接收自由文本 | **签名不变**：语义改为两位码；不是 `.resolved` 时不推进、弹层保持（与 `regionLockChangeConfirmable` 为假同路） |
| `requestRegionLockChange(option:proposedCountry:)`（:229-263） | 设置页文本行提交时调用 | **保留**：设置页选择器选中即调用，`proposedCountry` 传两位码；归一失败分支（:239-243）保留为防御 |
| `RegionLockCountryResolution`、`regionLockChangeCountryResolution`（:69-89, :279-291） | 只读／输入双态 | **删除**：由 `selection: String?` 与 `RegionLockCountrySuggestion` 替代 |
| `regionLockSuggestedCountry(for:)`（:507-509） | 组名完全相等推导 | **删除**：由 `RegionLockRegionOption.countrySuggestion` 替代 |
| `RegionLockCountryRow`（`SystemTabView+RegionLock.swift:471-491`） | 设置页文本输入行 | **改写**为选择器行 |
| `SettingsTextFieldRow`（`SettingsRows.swift:128-150`） | 仅期望国家行使用 | **删除**（改后无调用方） |
| `SettingsValueRow`（`SettingsRows.swift:108-126`） | 仅推导成功的只读展示使用 | D-a 采纳（允许改选）时**删除**；D-a 否决时保留给推导成功的只读展示 |
| `RegionLockCandidateSuggestion.suggestedCountry` | 启用弹层初值 | **保留**：取三态推导的 `derived` 投影（有歧义／推导不出为 nil） |

### 3.5 节点名推导（D-b，BOSS 已拍板纳入首版）

推导入口为纯函数 `RegionLockCountryDerivation.suggest(option:catalog:table:) -> RegionLockCountrySuggestion`，
顺序：

1. **组名推导**：`RegionCountryTable.countrySuggestion(forOption:)`（并行修复规则：旗帜表情优先 →
   精确匹配 → 英文与代码按词边界 → 中文按包含；多于一个国家即歧义）。返回 `derived` 即结束。
   并行修复的 `suggestedCountryCode(forOption:)` 为该三态方法的 `derived` 投影，两者共用同一组
   匹配函数（匹配函数须为 `internal`）。
2. **节点名推导**（组名 `ambiguous` 或 `unresolved` 时）：取该选项子树的全部候选节点名，逐个用
   第 1 步同一匹配器识别；无法识别的节点不计入分母。按识别出的国家计数：
   - 可识别节点为 0 → `unresolved`（与候选计数口径一致：节点名为空或全部无法识别不是错误）；
   - 只识别出 1 个国家 → `derived(该码)`；
   - 识别出多个国家 → 最高票占比达到采纳门槛且唯一最高则 `derived(最高票码)`，否则
     `ambiguous(按票数降序、同票按代码的国家码列表)`。
3. 目录为 `nil` 或选项不在目录内 → `unresolved`。

**采纳门槛是数据不是代码**：`region-country-codes.json` 增加可选顶层字段
`nodeCountryAdoptionRatio`（数值，缺省 0.8；出现时须在 (0, 1] 区间，否则按缺省处理并由随包数据表
测试报错；`schemaVersion` 不变，字段为增量可选）。`RegionCountryTable` 以 `nodeCountryAdoptionRatio`
暴露，判定用整数比较：`最高票 × 100 ≥ 可识别总数 × ratio × 100` 取整。

**数据来源与性能**：节点名与候选计数共用同一遍遍历。`RegionLockProbeTargetCollector` 新增
`subtreeCandidates(option:catalog:) -> RegionSubtreeCandidates { candidateCount: Int?; nodeNames: [String] }`，
`SubtreeWalker` 在累加 `candidateCount` 的同一循环里收集 `candidate.name`（按名字去重）；
`candidateCount(option:catalog:)` 改为调用它并只取计数（签名不变，既有调用方与测试不受影响）。
`AppViewModel.regionLockRegionOptions(names:catalog:)`（`AppViewModel+RegionLockSettings.swift:494-504`）
为每个选项调用一次并填充 `countrySuggestion`。因此推导只在弹层打开、切换分组或地区、发起改锁
请求时各计算一次，结果存于 `@State` 或请求对象；视图 `body` 不做遍历。

**一致性**：组名推导的三个既有调用点（§0.2）统一切换到同一推导入口——代理页候选建议
（`AppViewModel+RegionLockOrchestration.swift:281`）与链路图改锁选项
（`AppViewModel+RegionLockLinkGraph.swift:186-203`，后者同样改为用 `subtreeCandidates` 一次遍历
同时取计数与建议），保证弹层、代理页与链路图显示的国家一致。

## 4. 决策点

| # | 决策 | 建议 | 理由 | 状态 |
|---|---|---|---|---|
| D-a | 推导成功时是否允许用户改选别的国家 | **允许**：选择器默认选中推导值，可直接改选，不另设「修改」入口 | 选择器输出的必定是合法国家码，D28 采用「只读展示」的初衷（避免手填错误）已由选择器保证；推导只依据名称，存在推错的可能（如名为「美国AI」的地区实际落地在别处），不允许改选会让用户无法纠正；设置页本来就支持仅改期望国家（`requestRegionLockChange(option:proposedCountry:)` 同选项路径），启用弹层不允许而设置页允许会造成口径不一致。D28 相应更新为「默认推导并预选，可在选择器中改选」 | **待 BOSS 拍板** |
| D-b | 组名看不出国家时是否按组内节点名推导 | 按 §3.5 纳入首版：组名优先，组名推导不出或有歧义时按节点名；可识别节点中同一国家占比 ≥ 80% 且唯一最高才采纳，否则有歧义／推导不出 | 组名不含国家信息的地区（如「专线」「高级」）目前只能让用户手选；节点名通常带国家或旗帜，可省去多数手选；80% 门槛避免混合地区被误判 | **BOSS 已拍板：加**（2027-01-02） |
| D-c | 列表中是否把推导值标注为「自动推导」 | **标注**，但只标注一处：弹层内选择器下方的提示行显示「已按地区名自动推导，可改选」；列表行不加额外角标（对勾已标明选中） | 用户需要知道预选值是猜出来的、可以改；提示行是三态共用的位置（推导不出／有歧义也在这里提示），不新增列表内的视觉元素。设置页不标注：策略不记录国家来源，要标注需改策略记录结构 | **待 BOSS 拍板** |
| D-d | 设置页「账号所属地区」行是否同样换成选择器 | **换成同一选择器**，列表首位加「不设置」项（对应当前的空值选项） | 该行目前只列随包表覆盖的 27 个国家码、只显示代码不显示名称（`SystemTabView+RegionLock.swift:258-265`），与新的期望国家行并排时体验落差明显；复用同一组件增量很小。此项超出任务书点名范围，故列为决策点 | **待 BOSS 拍板** |

## 5. 改动面与测试

### 5.1 改动面

| 文件 | 改动 | 估算 |
|---|---|---|
| `Resources/ConfigTemplates/region-country-codes.json` | 增加可选顶层字段 `nodeCountryAdoptionRatio: 0.8` | +1 |
| `Services/RegionLockCandidateDetection.swift` | 新增 `RegionLockCountrySuggestion`、三态 `countrySuggestion(forOption:)`、`nodeCountryAdoptionRatio` 读取与校验、`countryCodes` 白名单并收窄 `registeredTwoLetterCodes` | +45 |
| `Services/RegionCountryPickerData.swift`（新文件） | `RegionCountrySearchEntry`、`RegionCountrySearchFilter`、条目集构建与缓存、`RegionLockCountryDerivation` | +120 |
| `Services/RegionLockProbeGlue.swift` | 新增 `RegionSubtreeCandidates` 与 `subtreeCandidates`，`candidateCount` 改为委托 | +25 |
| `ViewModels/AppViewModel+RegionLockSettings.swift` | `RegionLockRegionOption.countrySuggestion`、`RegionLockChangeRequest.countrySuggestion`、确认入口改防御校验；删除 `RegionLockCountryResolution`、`regionLockChangeCountryResolution`、`resolveRegionLockCountryInput`、`regionLockSuggestedCountry` | +30 / −60 |
| `ViewModels/AppViewModel+RegionLockOrchestration.swift`、`AppViewModel+RegionLockLinkGraph.swift` | 推导调用点切到统一入口 | ±15 |
| `Core/UI/Components/SettingsRows.swift` | `SettingsMenuRow` 增加 `allowsKeyFocus`／`scrollsContent`；删除 `SettingsTextFieldRow`、`SettingsValueRow`（后者视 D-a） | +8 / −45 |
| `Core/UI/Components/CountryPickerPopoverContent.swift`（新文件） | 选择器弹层内容（标题、搜索框、列表、高度上报）与 `RegionLockCountryPickerRow` | +170 |
| `Views/MenuBar/SystemTabView+RegionLock.swift` | 三处接入改为选择器行，新增提示行；删除文本版 `RegionLockCountryRow` | +70 / −60 |
| `Resources/Localization/{zh-Hans,en}.lproj/Localizable.strings` | 新增 8 个 key、改写 1 个、删除 3 个 | ±22 |
| `CHANGELOG.md` | Unreleased 增一条 | +1 |
| D-d 采纳时追加 | 账号所属地区行换选择器＋「不设置」项 key | +20 |

### 5.2 测试清单

涉及系统 Locale 数据的测试一律不写死本地化名称与数量：筛选函数以注入的条目为输入；条目集
构建只断言结构性质（数量下限、包含／排除的代码、名称非空）。

| 测试文件 | 用例 | 断言 |
|---|---|---|
| `RegionCountrySearchFilterTests`（新） | 代码精确 | 输入 `us`／`US`／` us ` 只命中 US，层级 1 |
| | 别名精确 | 注入别名 `america`→US，输入 `America` 层级 1 命中 US |
| | 并列写法 | 输入 `US, 美国` 命中 US |
| | 中文名前缀优先于包含 | 注入「美国」US 与「美国本土外小岛屿」UM，输入「美国」两条都命中且 US 在前 |
| | 另一语言名匹配 | 界面语言 zh 的条目输入 `united` 命中英文名含 united 的条目 |
| | 多词全命中 | 输入 `united states` 只命中两名都匹配的条目；`us jp` 无命中 |
| | 归一 | 全角 `ＵＳ`、带变音 `aland`、多余空格均按预期命中 |
| | 空输入 | 空白输入返回全部条目且保持原序 |
| | 排序稳定性 | 同层结果保持注入顺序 |
| `RegionCountryCatalogTests`（新） | 条目集结构 | 条目数 ≥ 200；包含 `US`／`JP`／`CN`；不含 `EU`／`UN`／`001`；每条两种名称均非空；别名与随包表一致（`america` 属于 US）。不断言 XK 等用户自分配码是否存在（随系统数据） |
| | 排序 | 以注入的名称序列验证「按名称、显式 locale、代码决胜」的比较器（不取系统名称） |
| `RegionLockCountryDerivationTests`（新，注入 `ratio = 0.8` 的表） | 组名推导成功 | 选项「美国AI」→ `derived("US")`（以并行修复落地后的规则为准） |
| | 组名歧义、节点名一致 | 组名识别出两国，节点名 5/5 指向 JP → `derived("JP")` |
| | 占比恰为门槛 | 4/5 指向 US、1/5 指向 JP → `derived("US")` |
| | 占比低于门槛 | 11/14 指向 US → `ambiguous`，列表首位 US |
| | 门槛取自数据 | 注入 `ratio = 0.9` 时 4/5 → `ambiguous`；随包文件缺省值读出为 0.8，区间外的值按缺省处理 |
| | 并列最高 | 4/4 US＋4/4 JP → `ambiguous(["JP","US"])` |
| | 全部无法识别 | 节点名均不含国家信息 → `unresolved` |
| | 可识别节点为空 | 子树无候选 → `unresolved`，与 `candidateCount == 0` 一致 |
| | 单一节点 | 10 个节点只有 1 个可识别为 SG → `derived("SG")`（不可识别不计入分母） |
| | 目录缺失 | `catalog: nil` → `unresolved` |
| | 同一遍历 | `subtreeCandidates` 的 `candidateCount` 与 `candidateCount(option:catalog:)` 在空池／不可判定／正常三种夹具上逐一相等 |
| `RegionLockCountryPickerStateTests`（替代 `RegionLockCountryResolutionTests`） | 提示行选择 | 三态 × 已选／未选的提示 key 与 §2.2 表逐格一致 |
| | 按钮可用 | `regionLockChangeConfirmable`：国家为空为假；同选项同国家为假；换选项同国家为真 |
| | 展示文本 | `regionLockCountryDisplayText("US", .zhHans)` 以「(US)」结尾且非纯代码；空码返回空串（不断言具体名称） |
| | 文案 key 成对 | §2.3 新增 key 两份语言包均存在且非空；被删 key 两份语言包均不存在 |
| `RegionLockSettingsUITests`（修改） | 启用确认 | `confirmRegionLockEnable(country: "us")` 仍归一为 US 并启用到 locked（防御校验保留） |
| | 非法输入 | `confirmRegionLockEnable(country: "US, JP")` 关闭弹层、不写策略；`confirmRegionLockChange(country: "火星")` 不推进、请求保持 |
| | 仅改国家路径 | `requestRegionLockChange(option: "美国AI", proposedCountry: "JP")` 请求携带 `proposedCountry == "JP"` 且 `countrySuggestion` 为该选项的推导值（替代原多写法用例） |
| | 请求层防御 | `proposedCountry: "US, JP"` 不弹请求、不写策略（替代原「提示且不弹」断言） |
| | key 清单 | `testNewLocalizationKeysPairedAndNonEmpty` 增删 §2.3 的 key |
| `RegionLockCountryInputTests` | 保留 | `resolveCountryInput` 仍为搜索与防御层，现有用例不变；`testUnregisteredTwoLetterCodeRejected` 增加 `UN`／`EU` 被拒的断言 |
| `SettingsRowsComponentsTests` | 新增 | `SettingsMenuRow` 默认 `allowsKeyFocus == false`、`scrollsContent == true`（既有调用点行为不变） |
| `RegionLockOrchestrationTests` | 修改 | `:1435-1444` 的 `countryCode(for:)` 断言随并行修复调整；候选建议 `suggestedCountry` 为三态推导的投影 |

## 6. 验证计划

四步验证缺一不可：`swiftformat --lint`／`swiftlint`（对照基线计数零恶化）、`swift build`、
`swift test`；改动涉及格式时先 `make format`。

BOSS 真机目检清单：

| # | 检查项 | 通过标准 |
|---|---|---|
| 1 | 启用弹层，地区名可推导（如「美国AI」） | 期望国家行显示「美国 (US)」，提示行显示自动推导（D-c 采纳时），「开启」可点 |
| 2 | 启用弹层，地区名不可推导 | 期望国家行显示「请选择国家」，提示行说明原因，「开启」灰显；选国家后提示消失、按钮可点 |
| 3 | 启用弹层，地区名有歧义 | 提示行列出候选国家；其余同 2 |
| 4 | 搜索 | 输入「美国」「US」「America」都能筛出美国且美国排首位；输入无匹配词显示「没有匹配的国家」；清除后恢复完整列表 |
| 5 | 弹层尺寸 | 键入搜索词时弹层顶边不移动、宽度不变；列表超过 9 行可滚动；小屏幕上不超出屏幕 |
| 6 | 焦点 | 点击搜索框可输入中文与英文；Esc 先清空再关闭；关闭后焦点回到弹层，可用键盘继续操作 |
| 7 | 面板高度 | 设置页从「期望国家」文本行变为选择器行后，系统页面板高度与改前一致，打开／关闭选择器时菜单栏面板不抖动 |
| 8 | 改锁 | 设置页「期望国家」行选另一国家 → 改锁确认弹层预选该国家 → 确认后策略国家更新；选相同国家无反应 |
| 9 | 节点名推导 | 组名不含国家的地区，节点名带旗帜或国家且占比 ≥ 80% 时预选；混合地区显示歧义提示 |
| 10 | 英文界面 | 切换到英文后列表按英文名排序、名称与代码成对显示、搜索英文名可命中；切回中文后恢复拼音序 |
| 11 | 一致性 | 代理页候选提示条一键开启、链路图改锁选项与弹层显示的国家一致 |
| 12 | 账号地区（D-d 采纳时） | 行值显示国家名，列表首位为「不设置」，清空后策略 `accountRegion == nil` |

## 7. 风险

| 风险 | 说明 | 处置 |
|---|---|---|
| 系统国家数据随 macOS 版本变化 | 本机 257 项；最低支持系统上的集合与名称可能略有差异 | 代码与测试不写死数量与名称；只依赖「两位字母＋排除超国家码」的过滤规则与 `localizedString(forRegionCode:)` 的代码回退 |
| 弹出菜单在 sheet 内的呈现 | 启用／改锁弹层内的分组与地区行本来就是非键盘焦点的附着式菜单（既有基线）；本稿新增的是**在 sheet 内接键盘焦点**（面板 `makeKey()`，`AttachedPopoverMenu.swift:541-549`） | 目检项 5～6 专项验证；若 sheet 内取焦点异常，回退方案为弹层内改为不取焦点的纯滚动列表（搜索框只在设置页行提供） |
| 与并行修复合并顺序 | 本稿依赖 `suggestedCountryCode(forOption:)` 的匹配规则；两批都改 `RegionLockCandidateDetection.swift` 与 `RegionLockOrchestrationTests.swift:1435-1470` | 并行修复先合入 integration，本稿在其之上实施；本稿的三态方法复用其匹配函数，不另写规则 |
| 白名单收窄改变既有行为 | `UN`／`EU` 等不再被当作国家码（此前可经自由文本写入） | 属缺陷修正：这些码不在任何国家的出口核验范围内；`RegionLockCountryInputTests` 补断言 |
| 自动滚动到已选行 | 列表在 `NSHostingController` 内，首次布局后滚动可能引起高度上报抖动 | 以 `hasLockedVisibleFrame` 锁定面板框架（`AttachedPopoverMenu.swift:480-482`）；目检项 5 不通过则取消自动滚动、只保留对勾 |
| 应用失活 | 弹层面板 `hidesOnDeactivate = true`（:398） | 既有行为；切回应用后重新打开即可，不写入任何状态 |

## 8. Windows 对等

Windows 端目前**没有地区锁定功能**（`windows/` 下 284 个 `.cs`／`.axaml` 文件无一引用地区锁定，
各对等规格文档亦未列入），因此本稿没有 Windows 侧的即时改动。地区锁定移植到 Windows 时，
期望国家的对等范围如下：

- 输入形态对等：推导不出或有歧义时用国家选择器（搜索框＋完整列表＋选中标记），不提供自由文本输入。
- 数据源对等：列表取系统区域数据（.NET `CultureInfo`／`RegionInfo` 或等价来源），按界面语言显示
  「国家名 (代码)」，随包对照表作别名补充；过滤规则与 Mac 一致（两位字母、排除超国家码）。
- 推导对等：组名优先、节点名兜底的三态推导与 80% 采纳门槛，与 Mac 共用同一份数据表与阈值。
- 是否移植地区锁定本身、何时移植：**未确认**，不在本稿范围。

## 9. 评审处置台账

| 编号 | 意见摘要 | 核实结果与处置 | 状态 |
|---|---|---|---|
| | | | |
