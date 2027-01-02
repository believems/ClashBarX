# 地区锁定「期望国家」国家选择器设计稿

> 状态：**已定稿（BOSS 2027-01-02 拍板：D-a 允许改选、D-c 标注、D-d 复用选择器＋精简列表，均同建议）；评审闭环见 §9**。
> 基准：`integration` 分支 `01545829`（已含期望国家推导增强的两笔修正 `fbf0fa02`、`27a1c0b5`，经
> `39577248` 合入）；本稿全部代码事实均按该提交实读。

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

| 事实 | 位置 |
|---|---|
| 启用弹层／改锁弹层由根视图以 `.sheet` 呈现 | `Views/MenuBar/Root/MenuBarRootView.swift:191-196` |
| 启用弹层：推导成功走只读值行、否则走文本输入行；初值与切换选项取 `regionLockSuggestedCountry(for:)` | `Views/MenuBar/SystemTabView+RegionLock.swift:532-684`（分支 :609-622，初值 :666-667，切换 :671-683） |
| 改锁弹层：同样的双分支；解析函数 `regionLockChangeCountryResolution` | 同文件 :688-789（分支 :737-750） |
| 设置页期望国家行是文本输入行，提交调 `requestRegionLockChange(option:proposedCountry:)` | 同文件 :471-491（:478 组件，:485-487 提交） |
| 只读／输入双态模型 `RegionLockCountryResolution`（`displayedCountry`／`draft`／`isReadOnly`／`effectiveCountry`／`isCountryFilled`） | `ViewModels/AppViewModel+RegionLockSettings.swift:69-89` |
| 确认入口接收自由文本并归一，失败置 `regionLockSettingsNotice` | 同文件 `confirmRegionLockEnable` :169-186、`confirmRegionLockChange` :306-314、`resolveRegionLockCountryInput` :328-346 |
| 组名推导 `func suggestedCountryCode(forOption option: String) -> String?`：旗帜表情 → 精确匹配（命中即短路）→ 英文与代码类键词边界 ＋ 中文类键包含两层合并去重；任一层得到多于一个不同国家即返回 nil。两位码键命中须满足形态约束之一：窗口原文全大写，或所在原始词为字母数字混写（宁漏勿错）。分层匹配函数为该类型的 `private static` 辅助函数 | `Services/RegionLockCandidateDetection.swift:91-98`（辅助函数族 :101-104、:109-136、:147-196、:202-229；形态约束实现 :187-190，约束说明见注释 :143-146） |
| 组名推导的三个调用点（均已切换到 `suggestedCountryCode(forOption:)`） | `AppViewModel+RegionLockSettings.swift:508-510`、`AppViewModel+RegionLockOrchestration.swift:281`、`AppViewModel+RegionLockLinkGraph.swift:201` |
| 两位码白名单已剔除十个异常保留码 UN／EU／EZ／QO／AC／CP／DG／EA／IC／TA | `RegionLockCandidateDetection.swift:296-302` |
| 候选计数遍历 `SubtreeWalker`（可拿到子树全部候选的 `name`；探测目标按 identity 去重，计数按名累加） | `Services/RegionLockProbeGlue.swift:54-125` |
| 附着式弹出菜单默认不接键盘焦点、自带 ScrollView | `Core/UI/Components/AttachedPopoverMenu.swift:23-41`（:26-27） |
| 带搜索框的附着式弹出菜单先例（代理页节点列表） | `Views/MenuBar/ProxyProvidersAndGroupsView.swift:275-278`（`allowsKeyFocus: true, scrollsContent: false`）、:614-824（搜索框 :756-804、高度上报 :702-729、Esc :717-723） |
| 共享设置行组件：`SettingsMenuRow`／`SettingsValueRow`／`SettingsTextFieldRow` | `Core/UI/Components/SettingsRows.swift:48-150` |
| `SettingsValueRow` 与 `SettingsTextFieldRow` 的调用方只在期望国家行 | `SystemTabView+RegionLock.swift:478,610,615,738,743`（全仓无其它调用） |
| 文案 key 成对测试的 key 数组 | `Tests/ClashBarTests/RegionLockSettingsUITests.swift:1481-1572` |

### 0.3 与已定口径的关系

- **D28**（`CORE_UPGRADE_SPEC.md:508`）：「默认由所选锁定地区自动推导」保留；「只读展示」与
  「推导不出时手填」两部分由本稿更新为「推导并预选、可在选择器中改选（D-a）」与「推导不出时
  从国家选择器选择」。「同一个国家的多种写法」由手填归一转为搜索匹配（§3.3）。
- **D12**（`CORE_UPGRADE_SPEC.md:492`）：候选组识别不变；代理页一键开启仍进入同一个启用确认弹层，
  弹层内期望国家行的形态随本稿变化。

### 0.4 实测依据（本机，Foundation 独立脚本）

| 事实 | 结果 |
|---|---|
| `Locale.Region.isoRegions` | 292 项＝31 个 UN M49 区域码（`001`～`419`，均为三位数字）＋ 10 个异常保留码 `EU`／`EZ`／`QO`／`UN`／`AC`／`CP`／`DG`／`EA`／`IC`／`TA`（**十个全部出现**）＋ **251 个国家**（两位字母码 261−10）。各项数量随系统 CLDR 版本而异，代码不硬编码 |
| `Locale.Region.isoCountries` | **不存在**（SDK 无此成员） |
| `Locale.isoRegionCodes`（已废弃） | 257 项，其中含 AC／CP／DG／EA／IC／TA 六个异常保留码——257 不是国家数，不能作为列表依据 |
| 本地化名称 | 292 项在 `zh-Hans` 与 `en` 下均有名称；两种语言内均无重名 |
| 中文名排序 | 用显式 `Locale(identifier: "zh-Hans")` 比较为拼音序；用 `en` locale 或纯 `<` 比较退化为码点序。`localizedStandardCompare` 跟随进程 locale，不能保证与界面语言一致 |
| 搜索样例 | 「美国」命中美国与美国本土外小岛屿；「America」在英文名中**匹配不到** United States，只能靠随包别名命中；「us」在英文名中包含命中约 7～8 项（随系统版本变化），代码精确命中 1 项 |
| 两位码白名单 | `a379738e` 的 `registeredTwoLetterCodes` 取自全部 `isoRegions`，会把异常保留码当作国家码放行；`fbf0fa02` 剔除 4 个，`27a1c0b5` 补齐为 10 个（`RegionLockCandidateDetection.swift:296-302`）。两位字母码经十个剔除后为 251 个，与系统数据剔除异常保留码后的国家集合一致（白名单集合另含 31 个三位数字串；本稿定义的 `countryCodes` 在定义处只取两位 ASCII 字母码并转大写，数字串由该过滤承担，不依赖调用方的长度守卫） |
| 日志等级（本稿实施前的基线） | 应用自身日志只用 `error`／`info`／`warning` 三级；日志界面把非 error／warning 的等级归一显示为 INFO（`Views/MenuBar/LogsTabView.swift:265-274`）。本稿实施后新增 `debug` 一级用于防御层日志，界面仍按 INFO 显示 |
| 随包对照表 | `region-country-codes.json` 共 106 个键、覆盖 27 个国家码；**中国（CN）与阿联酋（AE）整体缺失**（中英文键都没有），英国缺 `england`、韩国缺 `republicofkorea`、俄罗斯缺 `russianfederation`、乌克兰（UA）缺失 |
| 推导函数两笔修正（已合入 integration） | `fbf0fa02`：选项名按分层降级推导；`27a1c0b5`：两位码 token 加形态约束（窗口原文全大写或与数字连写才采信，首字母大写的普通单词与全小写的独立两位码 token 不采信——「宁漏勿错」）、词边界层与包含层合并判歧义、异常保留码补齐为 ISO 3166-1 的 10 个。两笔均已实读，本稿引用其行为时以此为准 |

## 1. 交互设计

### 1.1 选择器形态

选择器由「锚点控件」与「弹层」两部分组成，三处接入使用同一组件 `RegionLockCountryPickerRow`。

**锚点控件**：沿用 `SettingsMenuRow` 的外观——图标＋标题在左，值文本＋右箭头在右，控件宽度取
`SettingsRowMetrics.menuControlWidth`（`SettingsRows.swift:23-26`）。值文本规则：

| 状态 | 值文本 |
|---|---|
| 已选国家 | `AppViewModel.regionLockCountryDisplayText(code, language:)`，即「国家名 (代码)」（`AppViewModel+RegionLockSettings.swift:295-301`）；系统取不到名称时退化为纯代码 |
| 未选国家 | 占位「请选择国家」，次要色 |

已选国家不在当前国家列表内（策略中保存的码在当前系统数据里不存在）时：锚点控件照常显示该码；
选择器打开时把该码作为条目插到列表首位，带对勾并标注「当前值」；筛选时该条目始终保留，不因
不匹配搜索词而被排除。

**弹层**：`AttachedPopoverMenu(width: 260, maxHeight: 248, allowsKeyFocus: true, scrollsContent: false)`，
宽度经 `SettingsMenuRow.popoverWidth` 传入（锚点控件仍为 `menuControlWidth`）。内容自上而下：

1. 标题行「期望国家」＋计数徽标：未筛选显示总数，筛选中显示「命中数/总数」（先例
   `countBadgeText`，`ProxyProvidersAndGroupsView.swift:685-690`）。
2. 搜索框：放大镜图标＋无样式文本框＋清除按钮，高度 24，样式与先例搜索框一致（:756-804）。
3. 分隔线。
4. 国家列表：`ScrollView(.vertical)` 内逐行 `AttachedPopoverMenuItem`（前导对勾、标题
   「国家名 (代码)」、单行中间截断）。命中为空时显示一行「没有匹配的国家」（不可点）。

尺寸与滚动：

- 行高约 20（正文 13＋上下各 2），`maxHeight: 248` 下可见约 10 行，其余滚动；列表不足 10 行时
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

`SettingsMenuRow` 增加 `allowsKeyFocus`（默认 `false`）、`scrollsContent`（默认 `true`）与 `maxHeight`
（默认 `nil`）三个参数并透传给 `AttachedPopoverMenu`（它在 `SettingsMenuRow` 内部构建，`SettingsRows.swift:82`，
不透传则高度上限无法生效），既有调用点行为不变。

### 1.2 三处接入

| 位置 | 初值 | 选中后 | 约束 |
|---|---|---|---|
| 启用确认弹层 `RegionLockEnableConsentView` | 打开时取当前地区的推导结果：推导成功则预选该国家，否则为空；切换分组或地区时按新地区的推导结果重置 | 更新本地已选国家 | 「开启」按钮可用条件：分组与地区非空、地区可选（非空池且可判定）、已选国家非空。不可用时按钮灰显，原因见提示行 |
| 改锁确认弹层 `RegionLockChangeConfirmView` | 同选项：请求带 `proposedCountry`（设置页刚选的新值）时预选该值，否则显示策略中的当前国家；两种情况都不重新推导。换选项：按新选项的推导结果预选或为空 | 更新本地已选国家 | 「确认」按钮可用条件沿用 `regionLockChangeConfirmable`（`AppViewModel+RegionLockSettings.swift:268-275`），国家为空即不可用 |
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

选择器的已选状态（`selection: String?`）、推导三态与所处位置共同决定显示。各位置的「额外约束」（与已选
国家无关，任一不满足按钮即灰显）：

| 代号 | 位置 | 额外约束 |
|---|---|---|
| E | 启用确认弹层 | 分组非空、地区非空且可选（非空池、候选可判定，`SystemTabView+RegionLock.swift:548-557`） |
| C | 改锁确认弹层 | `regionLockChangeConfirmable` 为真：国家非空；同选项时国家须异于现值（`AppViewModel+RegionLockSettings.swift:268-275`） |
| S | 设置页「期望国家」行 | 已启用、本地目标、非远程（`requestRegionLockChange` 入口守卫，同文件 :230-232） |

下表按 D-a 采纳口径书写；D-a 否决时，`derived` 且已选等于推导值的行改为只读值行（`SettingsValueRow`，
不可点开，见 §3.4），其余行不变。

| 推导状态 | 已选国家 | 选择器值 | 提示行 | 按钮 | 额外约束 |
|---|---|---|---|---|---|
| `derived` | 等于推导值 | 国家名 (代码) | 「已按地区名或节点名自动推导，可改选」（D-c 采纳时显示；否则无提示行） | 可用 | E／C |
| `derived` | 改选为其它国家 | 国家名 (代码) | 无 | 可用 | E／C |
| `ambiguous` | 空 | 「请选择国家」 | 「地区名可能指向多个国家（候选列表），请选择期望国家」 | 灰显 | E／C |
| `ambiguous` | 用户已选 | 国家名 (代码) | 无 | 可用 | E／C |
| `unresolved` | 空 | 「请选择国家」 | 「无法从地区名识别国家，请选择期望国家」 | 灰显 | E／C |
| `unresolved` | 用户已选 | 国家名 (代码) | 无 | 可用 | E／C |
| 任意（设置页不推导） | 策略当前国家 | 国家名 (代码) | 无（设置页无提示行） | 行可用即可点开 | S |

- 启用弹层中「地区不可选」（空池／不可判定）的原因沿用地区选项行的既有标注（「当前无节点」
  「无法判定候选」，`RegionLockRegionOption.labelText`，`AppViewModel+RegionLockSettings.swift:20-28`），
  不另设提示。
- 改锁弹层的「确认」按钮在同选项且已选国家等于现值时同样灰显（约束 C，既有幂等口径）。
- 设置页行始终显示策略中的期望国家，不显示推导状态（策略不记录国家来自推导还是手选）。
- 候选列表文案用 `regionLockCountryDisplayText` 逐个生成，以「、」连接，最多列 3 个。

### 2.3 文案 key 清单

| key | zh-Hans | en | 用途 |
|---|---|---|---|
| `ui.settings.region_lock_country_pick_placeholder` | 请选择国家 | Choose a country | 选择器未选时的值文本 |
| `ui.settings.region_lock_country_pick_search_placeholder` | 搜索国家、代码或别名 | Search country, code or alias | 搜索框占位 |
| `ui.settings.region_lock_country_pick_clear_search` | 清除搜索 | Clear search | 清除按钮的无障碍标签与悬停提示 |
| `ui.settings.region_lock_country_pick_no_match` | 没有匹配的国家 | No matching country | 空结果行 |
| `ui.settings.region_lock_country_pick_current` | 当前值 | Current value | 已选国家不在当前列表内时，插入首位的条目标注 |
| `ui.settings.region_lock_country_pick_hint_derived` | 已按地区名或节点名自动推导，可改选 | Derived from the region or node names; you can change it | 提示行（D-c 采纳时新增） |
| `ui.settings.region_lock_country_pick_hint_ambiguous` | 地区名可能指向多个国家（%@），请选择期望国家 | The region name could match several countries (%@); choose the expected country | 提示行 |
| `ui.settings.region_lock_country_pick_hint_unresolved` | 无法从地区名识别国家，请选择期望国家 | The region name does not identify a country; choose the expected country | 提示行 |
| `ui.settings.region_lock_expected_country.help`（改写） | 期望国家用于核验该地区的出口；默认按地区名或节点名推导，可在列表中改选。 | The expected country is used to verify this region's exit. It is derived from the region or node names by default and can be changed in the list. | 设置页行与弹层行的悬停说明（英文沿用同组 help key 的完整句式与句末句号） |

删除（自由文本入口移除后无引用）：`ui.settings.region_lock_country_placeholder`、
`ui.settings.region_lock_country_unrecognized`、`ui.settings.region_lock_country_multiple`
（`zh-Hans.lproj/Localizable.strings:1134,1136,1137`，`en.lproj` 同行号）。操作步骤：

1. 两份 `Localizable.strings` 各删除上述 3 个 key，各新增本表 8 个 key（`country_pick_current` 计入；
   `country_pick_hint_derived` 仅 D-c 采纳时新增，否决时为 7 个）并改写
   `ui.settings.region_lock_expected_country.help`。
2. 打开 `Tests/ClashBarTests/RegionLockSettingsUITests.swift`，在
   `testNewLocalizationKeysPairedAndNonEmpty` 的 `keys` 数组中删除这三个 key 所在行（当前行号 1522／1524／1525，
   自上而下删除时后续行号随之减一；以 key 名定位，不按行号定位），并在同一数组末尾追加本表新增 key
   （`country_pick_hint_derived` 同样只在 D-c 采纳时追加）。
3. 运行 `swift test --filter RegionLockSettingsUITests`，确认成对测试通过且两份语言包无残留。

## 3. 搜索与数据源

### 3.1 列表来源与过滤

完整列表取**系统数据**：`Locale.Region.isoRegions` 过滤为「两位 ASCII 字母且不属于 ISO 3166-1
异常保留码」的国家码（本机 251 项＝两位字母码 261−异常保留码 10）。不使用已废弃的
`Locale.isoRegionCodes`（257 项，含 6 个异常保留码），也不把数量写死在代码或测试里。异常保留码集合以
`RegionCountryTable` 的 `exceptionallyReservedCodes`（10 个，`RegionLockCandidateDetection.swift:296-302`）
为单一来源——本机系统数据里十个全部出现，剔除后才是国家。列表过滤与两位码白名单是同一规则，本稿把它以
`RegionCountryTable.countryCodes` 暴露，列表过滤与确认入口的防御校验共用这一处定义。

随包对照表只作别名补充，按 §5.1 补齐主要节点地区的中英文名与常用缩写（中国、阿联酋为整体补入），
补入的键同时服务组名／节点名推导与别名搜索。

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
- 已选国家不在条目集内时，按 §1.1 作为额外条目插入首位（名称按同一规则取系统名称，取不到用代码；
  别名为空），筛选时始终保留。

### 3.2 排序

空搜索时按界面语言的国家名排序，同名以代码决胜：
`localizedName.compare(other, options: [.caseInsensitive, .diacriticInsensitive], range: nil, locale: Locale(identifier: 界面语言标识))`。
**必须显式传入界面语言 locale**：纯 `<` 或 `en` locale 下中文名退化为码点序（§0.4）。筛选结果按「命中层级 → 排序序」排列。

XK（科索沃）等用户自分配码：系统给出名称（本机 zh「科索沃」）即照常显示；本稿不对单个码做
特殊处理，列表与系统数据保持一致。

### 3.3 搜索语义

| 项 | 口径 |
|---|---|
| 分词 | 输入去首尾空白后按空白切分，空串丢弃；**每个词都要命中**同一条目。分词方式与先例 `ProxyNodeSearchFilter` 一致（`ProxyProvidersAndGroupsView.swift:604-612`）；归一化、命中层级与别名匹配为本稿新逻辑，先例没有 |
| 归一 | 词与被匹配文本都做：去首尾空白→全角转半角→去变音符号→小写→去空格与制表符（首尾空白、小写、去空白三步与 `RegionCountryTable.normalize` 一致，`RegionLockCandidateDetection.swift:231-237`；全角转半角与去变音符号为新增） |
| 匹配范围 | 界面语言名、另一支持语言名、两位码、随包别名 |
| 命中层级（数值小者优先） | 1 词经 `resolveCountryInput` 精确归一到该码（代码、中英文名、别名如 America／usa／狮城，「US, 美国」这类并列写法同样命中）；2 界面语言名前缀；3 另一语言名前缀；4 界面语言名包含；5 另一语言名或别名包含 |
| 条目层级 | 取各词命中的最小层级；任一词无层级则不命中 |
| 结果排序 | 层级升序，同层按 §3.2 排序序 |
| 空结果 | 显示「没有匹配的国家」 |

实现为纯函数 `RegionCountrySearchFilter.rank(entry:tokens:) -> Int?` 与
`RegionCountrySearchFilter.filter(entries:tokens:) -> [RegionCountrySearchEntry]`，条目由调用方注入，
不依赖系统 Locale，便于单测。

### 3.4 多写法归一能力的去向与函数处置

「同一国家的多种写法归一」不再服务于自由文本输入，只保留一个用途：搜索的第 1 层精确命中（§3.3）。
确认与请求入口不再做自由文本归一，改为白名单校验：**只接受非空且在登记白名单
（`RegionCountryTable.countryCodes`）内的两位码；否则忽略本次确认、清除 `regionLockSettingsNotice`
并记一条 debug 日志**（`appendLog(level: "debug", …)`，不用 `fatalError`——程序调用传入非法值不应
崩溃应用）。处置如下，不留无调用方的代码：

| 函数／类型 | 现状 | 处置 |
|---|---|---|
| `RegionCountryTable.resolveCountryInput`（`RegionLockCandidateDetection.swift:267-287`） | 自由文本归一，调用方为三个确认／请求入口 | **保留**：调用方只剩搜索精确命中层；`.unrecognized`／`.multipleCountries` 在搜索层表示「无精确命中」 |
| `RegionLockCountryInputResolution`（:243-252） | 归一结果枚举 | **保留**（随上一行） |
| `registeredTwoLetterCodes`／`fallbackTwoLetterCode`（:296-312） | 两位码白名单，已剔除十个异常保留码 | **保留**；以 `countryCodes`（白名单中两位 ASCII 字母码转大写，251 项；三位数字串在定义处过滤）暴露给列表过滤与确认入口的防御校验，不再另改 |
| `AppViewModel.resolveRegionLockCountryInput`（`AppViewModel+RegionLockSettings.swift:328-346`） | 归一并置 `regionLockSettingsNotice` | **删除**；其在确认路径上的 `.unrecognized`／`.multipleCountries` 分支随自由文本入口消失而不可达，一并删除 |
| `confirmRegionLockEnable(group:option:country:)`（:169-186） | 接收自由文本并归一 | **签名不变**：`country` 去空白、转大写后不在 `countryCodes` 内（含空串）→ 关闭弹层、零写入、清提示、记 debug 日志；否则以两位码推进 |
| `confirmRegionLockChange(country:)`（:306-314） | 接收自由文本并归一 | **签名不变**：同样校验；不合法 → 不推进、请求保持、清提示、记 debug 日志 |
| `requestRegionLockChange(option:proposedCountry:)`（:229-263） | 设置页文本行提交时调用，草稿经归一 | **保留**：`proposedCountry` 去空白后非空且不在 `countryCodes` 内 → 忽略请求、清提示、记 debug 日志（原归一失败分支 :239-243 改为此校验）；设置页选择器选中即调用，传两位码 |
| `RegionLockCountryResolution`、`regionLockChangeCountryResolution`（:69-89, :279-291） | 只读／输入双态 | **删除**：由 `selection: String?` 与 `RegionLockCountrySuggestion` 替代 |
| `regionLockSuggestedCountry(for:)`（:508-510） | 组名推导（已按 `suggestedCountryCode(forOption:)`） | **删除**：由 `RegionLockRegionOption.countrySuggestion`（含节点名兜底）替代 |
| `RegionLockCountryRow`（`SystemTabView+RegionLock.swift:471-491`） | 设置页文本输入行 | **改写**为选择器行 |
| `SettingsTextFieldRow`（`SettingsRows.swift:128-150`） | 仅期望国家行使用 | **删除**（改后无调用方） |
| `SettingsValueRow`（`SettingsRows.swift:108-126`） | 仅推导成功的只读展示使用 | **视 D-a**：采纳（允许改选）→ 删除（改后无调用方）；否决 → 保留，推导成功时弹层仍用它只读展示 |
| `RegionLockCandidateSuggestion.suggestedCountry` | 启用弹层初值 | **保留**：取三态推导的 `derived` 投影（有歧义／推导不出为 nil） |

### 3.5 节点名推导（D-b，BOSS 已拍板纳入首版）

推导入口为纯函数 `RegionLockCountryDerivation.suggest(option:catalog:table:) -> RegionLockCountrySuggestion`，
顺序：

1. **组名推导**：`RegionCountryTable.countrySuggestion(forOption:)`（三态）。规则与已合入的
   `suggestedCountryCode(forOption:)`（`RegionLockCandidateDetection.swift:91-98`）相同：旗帜表情 →
   精确匹配（命中即短路）→ 英文与代码类键词边界 ＋ 中文类键包含两层合并去重；任一层得到多于一个国家即
   `ambiguous`，皆无命中即 `unresolved`。两位码键命中须满足形态约束之一：窗口原文全大写，或所在原始词为
   字母数字混写（首字母大写的普通单词与全小写的独立两位码 token 不采信——宁漏勿错）。返回 `derived`
   即结束。随包表补入的小写两位码键（如 `cn`、`ua`）只用于整名精确匹配与搜索别名；组名或节点名里
   全小写的独立两位码 token 不参与词边界推导（「cn 01」不推导），全大写形态（「CN 01」）才参与。
2. **节点名推导**（组名 `ambiguous` 或 `unresolved` 时）：取该选项子树**按 identity 去重的候选集合**
   （与探测目标装配同一套去重，见下文「数据来源」），逐个候选名用**保留候选的变体**
   `candidateCountries(forName:) -> [String]` 识别，占比统计口径为「**候选唯一才计入某国；多国候选
   或无候选均不计入**」——不能直接用歧义时返回 nil 的 `suggestedCountryCode(forOption:)`，否则
   「一个节点名含多国」的候选会被当成无候选而丢失判别信息。按计入的候选计数：
   - 计入候选为 0（节点名为空、全部无候选或全部多国候选）→ `unresolved`（与候选计数口径一致：
     不是错误）；
   - 只计入 1 个国家 → `derived(该码)`；
   - 计入多个国家 → 最高票占比达到采纳门槛且唯一最高则 `derived(最高票码)`，否则
     `ambiguous(按票数降序、同票按代码的国家码列表)`。
3. 目录为 `nil` 或选项不在目录内 → `unresolved`。

**推导函数的接口**：`candidateCountries(forName:)` 为 `RegionCountryTable` 的新增实例方法
（`internal`），与 `suggestedCountryCode(forOption:)` 共用同一组分层匹配函数并保持同样的分层顺序，
但**保留候选**：旗帜层非空则返回旗帜候选（去重）；整名精确命中则返回单元素；否则返回**词边界层与
包含层合并去重后**的候选（两层合并后再判，与 `suggestedCountryCode(forOption:)` 第 95-97 行的合并口径
一致——「US 日本」词边界层给出 US、包含层给出 JP，合并为 `[US, JP]`，不会被词边界层短路成只有 US）；
四层皆空返回空数组。现有分层匹配的内部函数（旗帜 :109、词边界 :147、包含 :202）由 `private` 改为
`internal` 供其复用，匹配规则本身不改。`countrySuggestion(forOption:)` 与 `suggestedCountryCode(forOption:)`
都建立在它之上：前者按「1 个→`derived`、多个→`ambiguous`、0 个→`unresolved`」映射，后者是前者的
`derived` 投影（签名与既有调用方、既有测试不变）。节点名推导对多国候选「不计入」而不是「判歧义」，
与推导函数「宁漏勿错」的口径一致。

**采纳门槛是数据不是代码**：`region-country-codes.json` 增加可选顶层字段
`nodeCountryAdoptionRatio`（数值，缺省 0.8；出现时须在 (0, 1] 区间，否则按缺省处理并由随包数据表
测试报错；`schemaVersion` 不变，字段为增量可选）。数据装载时先算
`thresholdPercent = Int((ratio × 100).rounded())`（四舍五入避免 0.29 一类浮点表示误差被截断为 28；本机缺省即 80），
判定全程用整数：`最高票 × 100 ≥ 计入候选总数 × thresholdPercent`，不在判定时做浮点乘法。

**数据来源与去重口径**：节点名与候选计数共用同一遍遍历。`RegionLockProbeTargetCollector` 新增
`subtreeCandidates(option:catalog:) -> RegionSubtreeCandidates { candidateCount: Int?; nodeNames: [String] }`，
`SubtreeWalker.walk` 在累加 `candidateCount` 的同一次进入（`RegionLockProbeGlue.swift:71-82`）里，
于 `seenIdentities.insert(candidate.identity).inserted` 成立的循环体内收集 `candidate.name`——
即与探测目标装配同一套按 identity 去重的候选集合，且不受 `identities` 过滤与 `nodeJSON` 有效性两道
守卫影响。去重集合按 identity：同名同 identity 只计一次，**同名不同 identity 各计一次**。占比的
分母＝其中**计入**的候选数（候选唯一者，§3.5 第 2 步），多国候选与无候选不计入。
`candidateCount` 是另一口径（按名累加、含目录缺失引用的 +1，:72 与 :91-94），只用于空池判定，
不保证等于分母；节点名推导只看去重集合。`candidateCount(option:catalog:)` 改为调用
`subtreeCandidates` 并只取计数（签名不变，既有调用方与测试不受影响）。
`AppViewModel.regionLockRegionOptions(names:catalog:)`（`AppViewModel+RegionLockSettings.swift:494-504`）
为每个选项调用一次并填充 `countrySuggestion`。因此推导只在弹层打开、切换分组或地区、发起改锁
请求时各计算一次，结果存于 `@State` 或请求对象；视图 `body` 不做遍历。

**一致性**：组名推导的三个既有调用点（§0.2，已切到 `suggestedCountryCode(forOption:)`）
统一切换到本节的三态推导入口——代理页候选建议（`AppViewModel+RegionLockOrchestration.swift:281`）与
链路图改锁选项（`AppViewModel+RegionLockLinkGraph.swift:186-203`，后者同样改为用 `subtreeCandidates`
一次遍历同时取计数与建议），保证弹层、代理页与链路图显示的国家一致。

## 4. 决策点

| # | 决策 | 建议 | 理由 | 状态 |
|---|---|---|---|---|
| D-a | 推导成功时是否允许用户改选别的国家 | **允许**：选择器默认选中推导值，可直接改选，不另设「修改」入口。改选的效力范围：启用弹层内的改选只对本次启用有效并写入策略；改锁弹层每次打开时，同选项默认显示策略中的当前国家（请求带有设置页刚选的新值时显示该值），**不重新推导覆盖**，换选项则默认显示新选项的推导值；设置页行显示策略值 | 选择器输出的必定是合法国家码，D28 采用「只读展示」的初衷（避免手填错误）已由选择器保证；推导只依据名称，存在推错的可能（如名为「美国AI」的地区实际落地在别处），不允许改选会让用户无法纠正；设置页本来就支持仅改期望国家（`requestRegionLockChange(option:proposedCountry:)` 同选项路径），启用弹层不允许而设置页允许会造成口径不一致；同选项不重新推导，保证用户手选过的国家不会被推导值悄悄换掉。D28 相应更新为「默认推导并预选，可在选择器中改选」 | **已拍板（2027-01-02，同建议）** |
| D-b | 组名看不出国家时是否按组内节点名推导 | 按 §3.5 纳入首版：组名优先，组名推导不出或有歧义时按节点名；节点名候选唯一才计入某国（多国候选与无候选不计入），计入候选中同一国家占比达门槛（缺省 80%）且唯一最高才采纳，否则有歧义／推导不出 | 组名不含国家信息的地区（如「专线」「高级」）目前只能让用户手选；节点名通常带国家或旗帜，可省去多数手选；门槛避免混合地区被误判 | **BOSS 已拍板：加**（2027-01-02） |
| D-c | 列表中是否把推导值标注为「自动推导」 | **标注**，但只标注一处：弹层内选择器下方的提示行显示「已按地区名或节点名自动推导，可改选」（同时覆盖组名推导与节点名推导两种来源）；列表行不加额外角标（对勾已标明选中） | 用户需要知道预选值是推导出来的、可以改；提示行是三态共用的位置（推导不出／有歧义也在这里提示），不新增列表内的视觉元素。设置页不标注：策略不记录国家来源，要标注需改策略记录结构 | **已拍板（2027-01-02，同建议）** |
| D-d | 设置页「账号所属地区」行是否同样换成选择器，以及列表范围 | **复用同一选择器组件**；列表范围两种做法并列，协调席倾向②，由 BOSS 定：① 完整列表（系统全部国家，本机 251 个）——覆盖全部国家，但须同样提供别名搜索，否则多数国家只能按界面语言名称搜到（随包别名只覆盖 27 个国家）；② 精简列表（随包表覆盖的国家码＋首位「不设置」项；补键前 27 个，本稿 §5.1 补键后 30 个）——与该行当前数据源一致、增量最小、别名搜索覆盖完整，但账号所在国家不在 27 个之内时无法选择 | 该行目前只列随包表覆盖的 27 个国家码、只显示代码不显示名称（`SystemTabView+RegionLock.swift:258-265`），与新的期望国家行并排时体验落差明显；两种做法都消除这一落差，差别在覆盖范围。此项超出任务书点名范围，故列为决策点 | **已拍板（2027-01-02，同建议）** |

## 5. 改动面与测试

### 5.1 改动面

| 文件 | 改动 | 估算 |
|---|---|---|
| `Resources/ConfigTemplates/region-country-codes.json` | 增加可选顶层字段 `nodeCountryAdoptionRatio: 0.8`；补齐主要节点地区的中英文名与常用缩写键（`schemaVersion` 不变）：**CN** 中国、中国大陆、china、cn、prc；**AE** 阿联酋、阿拉伯联合酋长国、uae、unitedarabemirates；**GB** england、greatbritain；**KR** republicofkorea；**RU** russianfederation；**UA** 乌克兰、ukraine、ua（CN／AE／UA 为整体补入，其余为补键；键名在装载时归一，写入文件用小写去空格形态） | +20 |
| `Services/RegionLockCandidateDetection.swift` | 新增 `RegionLockCountrySuggestion`、保留候选的 `candidateCountries(forName:)`（分层匹配内部函数改 `internal`）、三态 `countrySuggestion(forOption:)`、`nodeCountryAdoptionRatio` 读取、校验与 `thresholdPercent` 换算、`countryCodes` 暴露；`suggestedCountryCode(forOption:)` 改为建立在 `candidateCountries(forName:)` 之上的 `derived` 投影 | +55 |
| `Services/RegionCountryPickerData.swift`（新文件） | `RegionCountrySearchEntry`、`RegionCountrySearchFilter`、条目集构建与缓存、`RegionLockCountryDerivation` | +120 |
| `Services/RegionLockProbeGlue.swift` | 新增 `RegionSubtreeCandidates` 与 `subtreeCandidates`，`candidateCount` 改为委托 | +25 |
| `ViewModels/AppViewModel+RegionLockSettings.swift` | `RegionLockRegionOption.countrySuggestion`、`RegionLockChangeRequest.countrySuggestion`、确认与请求入口改白名单校验；删除 `RegionLockCountryResolution`、`regionLockChangeCountryResolution`、`resolveRegionLockCountryInput`、`regionLockSuggestedCountry` | +30 / −60 |
| `ViewModels/AppViewModel+RegionLockOrchestration.swift`、`AppViewModel+RegionLockLinkGraph.swift` | 推导调用点切到三态推导入口 | ±15 |
| `Core/UI/Components/SettingsRows.swift` | `SettingsMenuRow` 增加 `allowsKeyFocus`／`scrollsContent`／`maxHeight`（默认 `nil`）三个透传参数（`AttachedPopoverMenu` 在其内部 :82 构建，不透传则高度上限失效），既有调用点行为不变；删除 `SettingsTextFieldRow`；`SettingsValueRow` **视 D-a**：采纳 → 删除（合计 +10 / −45）；否决 → 保留（+10 / −23） | +10 / −45 或 −23 |
| `Core/UI/Components/CountryPickerPopoverContent.swift`（新文件） | 选择器弹层内容（标题、搜索框、列表、高度上报、首位「当前值」条目）与 `RegionLockCountryPickerRow` | +180 |
| `Views/MenuBar/SystemTabView+RegionLock.swift` | 三处接入改为选择器行，新增提示行；删除文本版 `RegionLockCountryRow`。**视 D-a**：采纳 → 弹层只保留选择器分支（+70 / −60）；否决 → 推导成功分支保留只读值行（+70 / −50） | +70 / −60 或 −50 |
| `Resources/Localization/{zh-Hans,en}.lproj/Localizable.strings` | 新增 8 个 key（`country_pick_hint_derived` 仅 D-c 采纳时新增，否决时为 7 个）、改写 1 个、删除 3 个 | ±24 |
| `Tests/ClashBarTests/RegionCountrySearchFilterTests.swift`（新） | §5.2 | +90 |
| `Tests/ClashBarTests/RegionCountryCatalogTests.swift`（新） | §5.2 | +50 |
| `Tests/ClashBarTests/RegionLockCountryDerivationTests.swift`（新） | §5.2 | +140 |
| `Tests/ClashBarTests/RegionLockCountryPickerStateTests.swift`（新，替代并删除 `RegionLockCountryResolutionTests.swift`） | §5.2 | +90 / −127 |
| `Tests/ClashBarTests/RegionLockSettingsUITests.swift`（修改） | 多写法用例改为白名单校验与选择器路径；key 数组增删 | ±60 |
| `Tests/ClashBarTests/RegionLockCountryInputTests.swift`（修改） | 保留；`resolveCountryInput` 调用方说明改为搜索层 | ±5 |
| `Tests/ClashBarTests/SettingsRowsComponentsTests.swift`（修改） | 新增默认参数断言 | +12 |
| `Tests/ClashBarTests/RegionLockOrchestrationTests.swift`（修改） | 候选建议补节点名兜底用例 | +20 |
| `CHANGELOG.md` | Unreleased 增一条 | +1 |
| D-d 采纳时追加 | 账号所属地区行换选择器（列表范围按 BOSS 选定）＋「不设置」项 key | +20 |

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
| | 多词全命中 | 输入 `united states` 只命中两词都匹配的条目；`us jp` 无命中 |
| | 归一 | 全角 `ＵＳ`、带变音 `aland`、多余空格均按预期命中 |
| | 空输入 | 空白输入返回全部条目且保持原序 |
| | 排序稳定性 | 同层结果保持注入顺序 |
| `RegionCountryCatalogTests`（新） | 条目集结构 | 条目数 ≥ 200（只设下限）；包含 `US`／`JP`／`CN`／`AE`；不含 `EU`／`UN`／`001`；每条两种名称均非空；别名与随包表一致（`america` 属于 US，补键后 `china` 属于 CN）。不断言 XK 等用户自分配码是否存在（随系统数据） |
| | 排序 | 以注入的名称序列验证「按名称、显式 locale、代码决胜」的比较器（不取系统名称） |
| | 白名单同源 | 条目集的全部代码 == `RegionCountryTable.countryCodes`（大写） |
| | 不在列表内的当前值 | 已选码不在条目集内 → 构建列表时该码插到首位、带「当前值」标记；任意搜索词下该条目始终在结果内 |
| `RegionLockCountryDerivationTests`（新，注入 `ratio = 0.8` 的表） | 组名推导成功 | 选项「美国AI」→ `derived("US")`；「美国/日本」→ `ambiguous`；「AI-Pool」→ `unresolved`（与 `RegionLockOrchestrationTests` 现有选项名推导用例同口径） |
| | 组名歧义、节点名一致 | 组名识别出两国，去重候选 5/5 指向 JP → `derived("JP")` |
| | 占比恰为门槛 | 4/5 指向 US、1/5 指向 JP → `derived("US")` |
| | 占比低于门槛 | 11/14 指向 US → `ambiguous`，列表首位 US |
| | 门槛取自数据 | 注入 `ratio = 0.9` 时 4/5 → `ambiguous`；随包文件缺省值读出为 0.8，区间外的值按缺省处理 |
| | 并列最高 | 4/4 US＋4/4 JP → `ambiguous(["JP","US"])` |
| | 全部不计入 | 候选名均无候选（如「专线」「Plus」）或均为多国候选（如「美国/日本」）→ `unresolved` |
| | 多国候选不计入 | 3 个候选唯一指向 US、1 个为多国候选「美国/日本」、2 个无候选 → 3/3 → `derived("US")`；若去掉 1 个 US 候选则为 2/2 → 仍 `derived("US")`（多国候选既不计分子也不计分母） |
| | 宁漏勿错 | 候选名「cn 01」「Plus」「in」「Do It」不计入任何国家；「CN 01」「US01」「🇨🇳 上海」计入 CN／US／CN（与 `suggestedCountryCode(forOption:)` 的形态约束同口径） |
| | 保留候选的变体 | `candidateCountries(forName:)`：「🇺🇸 美国」→ ["US"]（旗帜层）；「美国」→ ["US"]（整名精确）；「美国/日本」→ ["US","JP"]；「US 日本」→ ["US","JP"]（词边界层给 US、包含层给 JP，合并不短路）；「印度尼西亚」→ ["ID"]（最长匹配吸收）；「AI-Pool」→ []；`suggestedCountryCode(forOption:)` 对「US 日本」返回 nil，与合并判歧义一致 |
| | 可识别候选为空 | 子树无候选 → `unresolved`，此时 `candidateCount == 0` |
| | 去重口径 | 同名不同 identity 的两个候选（如「🇺🇸 US」来自两个提供者）各计一次：再加 2 个指向 JP 的候选时 2/4 → `ambiguous`；同名同 identity 只计一次：1/1 → `derived` |
| | 单一可识别候选 | 10 个候选只有 1 个可识别为 SG → `derived("SG")`（不可识别不计入分母） |
| | 目录缺失 | 组名不可推导的选项（如「AI-Pool」）且 `catalog: nil` → `unresolved`；组名可推导的选项在组名推导处即返回 `derived`，不读目录 |
| | 同一遍历 | `subtreeCandidates` 的 `candidateCount` 与 `candidateCount(option:catalog:)` 在空池／不可判定／正常三种夹具上逐一相等 |
| `RegionLockCountryPickerStateTests`（替代 `RegionLockCountryResolutionTests`） | 提示行选择 | 三态 × 已选／未选的提示 key 与 §2.2 表逐格一致 |
| | 额外约束 | 约束 E：地区空池或不可判定时为假；约束 C：`regionLockChangeConfirmable` 国家为空为假、同选项同国家为假、换选项同国家为真；约束 S：远程或未启用时设置页行不可用 |
| | 展示文本 | `regionLockCountryDisplayText("US", .zhHans)` 以「(US)」结尾且非纯代码；空码返回空串（不断言具体名称） |
| | 文案 key 成对 | §2.3 新增 key 两份语言包均存在且非空（`country_pick_hint_derived` 仅 D-c 采纳时断言）；被删 key 两份语言包均不存在 |
| `RegionLockSettingsUITests`（修改） | 启用确认 | `confirmRegionLockEnable(country: "us")` 转大写后在白名单内，归一为 US 并启用到 locked |
| | 非法输入（防御层） | `confirmRegionLockEnable(country: "US, JP")`：关闭弹层、不写策略、`regionLockSettingsNotice == nil`、日志含一条 debug 记录；`confirmRegionLockChange(country: "火星")`：请求保持、不写策略、提示为 nil、debug 日志；`confirmRegionLockChange(country: "")` 同样不推进 |
| | 请求层防御 | `requestRegionLockChange(option: "美国AI", proposedCountry: "US, JP")`：不弹请求、不写策略、提示为 nil、debug 日志（替代原「提示且不弹」断言） |
| | 仅改国家路径 | `requestRegionLockChange(option: "美国AI", proposedCountry: "JP")` 请求携带 `proposedCountry == "JP"` 且 `countrySuggestion` 为该选项的推导值（替代原多写法用例） |
| | key 清单 | `testNewLocalizationKeysPairedAndNonEmpty` 按 §2.3 步骤 2 增删 |
| `RegionLockCountryInputTests`（修改） | 保留并补随包表断言 | `resolveCountryInput` 的调用方只剩搜索层，现有用例不变（含 `testExceptionallyReservedCodesRejected`，:125）；随包表补键后新增断言：`china`／`中国`／`cn` → CN，`uae`／`united arab emirates`／`阿联酋` → AE，`england` → GB，`ukraine` → UA；`suggestedCountryCode(forOption:)` 对「china 01」「United Arab Emirates」分别给出 CN、AE |
| `SettingsRowsComponentsTests`（修改） | 默认参数 | `SettingsMenuRow` 未传参时 `allowsKeyFocus == false`、`scrollsContent == true`、`maxHeight == nil`（既有调用点行为不变） |
| `RegionLockOrchestrationTests`（修改） | 候选建议兜底 | 现有选项名推导用例（:1475、:1537）不变；本稿补「组名不中、节点名一致时候选建议 `suggestedCountry == "JP"`」与「组名歧义、节点名一致时同样给出该值」两例 |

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
| 5 | 弹层尺寸 | 键入搜索词时弹层顶边不移动、宽度不变；列表超过 10 行可滚动；小屏幕上不超出屏幕 |
| 6 | 焦点 | 点击搜索框可输入中文与英文；Esc 先清空再关闭；关闭后焦点回到弹层，可用键盘继续操作 |
| 7 | 面板高度 | 设置页从「期望国家」文本行变为选择器行后，系统页面板高度与改前一致，打开／关闭选择器时菜单栏面板不抖动 |
| 8 | 改锁 | 设置页「期望国家」行选另一国家 → 改锁确认弹层预选该国家 → 确认后策略国家更新；选相同国家无反应；改锁弹层同选项再次打开时显示策略当前国家而非推导值 |
| 9 | 节点名推导 | 组名不含国家的地区，节点名带旗帜或国家且占比达门槛时预选；混合地区显示歧义提示 |
| 10 | 英文界面 | 切换到英文后列表按英文名排序、名称与代码成对显示、搜索英文名可命中；切回中文后恢复拼音序 |
| 11 | 一致性 | 代理页候选提示条一键开启、链路图改锁选项与弹层显示的国家一致 |
| 12 | 不在列表内的当前值 | 策略国家码在当前系统数据中不存在时（可用测试夹具或旧策略模拟），设置页行仍显示该码，选择器首位为带「当前值」标注的该项，任意搜索词下都保留 |
| 13 | 账号地区（D-d 采纳时） | 行值显示国家名，列表首位为「不设置」，清空后策略 `accountRegion == nil`；列表范围与 BOSS 选定的做法一致 |

## 7. 风险

| 风险 | 说明 | 处置 |
|---|---|---|
| 系统国家数据随 macOS 版本变化 | 本机 251 项；国家总数与名称随系统 CLDR 更新变化，最低支持系统上的集合可能略有差异 | 代码与测试不写死数量与名称；条目数测试只设下限（≥ 200），只依赖「两位字母＋排除异常保留码」的过滤规则与 `localizedString(forRegionCode:)` 的代码回退 |
| 弹出菜单在 sheet 内的呈现 | 启用／改锁弹层内的分组与地区行本来就是非键盘焦点的附着式菜单（既有基线）；本稿新增的是**在 sheet 内接键盘焦点**（面板 `makeKey()`，`AttachedPopoverMenu.swift:541-549`） | 目检项 5～6 专项验证；若 sheet 内取焦点异常，回退方案为弹层内改为不取焦点的纯滚动列表（搜索框只在设置页行提供） |
| 与推导增强提交的关系 | 本稿以已合入 `integration` 的推导增强（`fbf0fa02`、`27a1c0b5`）为前提：三态方法与 `candidateCountries(forName:)` 复用其分层匹配函数，白名单沿用其十个异常保留码剔除；本稿在其之上实施 | 实施分支从当前 `integration` 拉出；`candidateCountries(forName:)` 不另写匹配规则，只改内部函数可见性 |
| 策略中的国家码不在当前系统列表 | 系统 CLDR 更新或码不再登记时，策略里保存的码可能不在条目集内 | §1.1 规定插入首位并标注「当前值」、筛选不排除；目检项 12 验证 |
| 自动滚动到已选行 | 列表在 `NSHostingController` 内，首次布局后滚动可能引起高度上报抖动 | 以 `hasLockedVisibleFrame` 锁定面板框架（`AttachedPopoverMenu.swift:480-482`）；目检项 5 不通过则取消自动滚动、只保留对勾 |
| 应用失活 | 弹层面板 `hidesOnDeactivate = true`（:398） | 既有行为；切回应用后重新打开即可，不写入任何状态 |

## 8. Windows 对等

Windows 端目前**没有地区锁定功能**（`windows/` 下 284 个 `.cs`／`.axaml` 文件无一引用地区锁定，
各对等规格文档亦未列入），因此本稿没有 Windows 侧的即时改动。地区锁定移植到 Windows 时，
期望国家的对等范围如下：

- 输入形态对等：推导不出或有歧义时用国家选择器（搜索框＋完整列表＋选中标记），不提供自由文本输入。
- 数据源对等：列表取系统区域数据（.NET `CultureInfo`／`RegionInfo` 或等价来源），按界面语言显示
  「国家名 (代码)」，随包对照表作别名补充；过滤规则与 Mac 一致（两位字母、排除异常保留码）。
- 推导对等：组名优先、节点名兜底的三态推导与随包数据文件中的采纳门槛（缺省 0.8），与 Mac 共用同一份数据文件。
- 是否移植地区锁定本身、何时移植：**未确认**，不在本稿范围。

## 9. 评审处置台账

来源：设计稿 `42de3172` 的评审结论（修后可通过：1 Critical＋8 Important＋6 Minor，另含两处决策点
补充）、协调席随后转达的两条与推导修复衔接的要求（另加一条按第二笔修正口径引用的要求），以及对
`945b5366` 的聚焦复验结论（前述意见全部闭环；新增 3 Important＋6 Minor），以及对 `3bfd7867` 的聚焦复验
结论（前述 9 条全部闭环；新增 1 Important＋4 Minor，另附一条取整观察）。逐条先在代码或实测上核实，
再处置；全部采纳，无反驳。

| 编号 | 意见摘要 | 核实结果与处置 | 状态 |
|---|---|---|---|
| C1 | §0.4「24 个 UN M49 区域码」数字错误 | **成立**。复核探测输出中的数字码清单：001～419 共 31 个。§0.4 改为 31 个并注明「数量随系统 CLDR 版本而异，代码不硬编码」（国家数算式随后按 N1 更正为 292−31−10＝251） | 已修 |
| I1 | §0.2 并行修复状态已过时 | **成立**。`wt/l4-derivation` 已有提交 `fbf0fa02`：`func suggestedCountryCode(forOption option: String) -> String?` 位于 `RegionLockCandidateDetection.swift:91-100`，规则为旗帜表情 → 精确匹配 → 英文与代码类键词边界 → 中文类键包含，任一步多国即返回 nil；三个调用点（`AppViewModel+RegionLockSettings.swift:508-510`、`+Orchestration.swift:281`、`+LinkGraph.swift:201`）已切换；同提交以 `exceptionallyReservedCodes`（:275-279）剔除 UN／EU／EZ／QO。头部基准、§0.2、§0.4、§3.4、§3.5、§7 按该提交实读改写；三态方法与保留候选的变体复用其分层匹配函数（可见性处置见「补 1」） | 已修 |
| I2 | 节点名收集的去重口径有歧义 | **成立**。`SubtreeWalker.walk` 的探测目标在 `seenIdentities.insert(...).inserted` 成立的循环体内装配（`RegionLockProbeGlue.swift:73-81`），而 `candidateCount` 按名累加且含目录缺失引用的 +1（:72、:91-94），两者口径不同。按协调席裁定：节点名推导沿用按 identity 去重的候选集合，分母＝计入的候选数（候选唯一者），同名不同 identity 各计一次；§3.5 写明收集位置与两口径的差别，§5.2 补「去重口径」边界用例 | 已修 |
| I3 | 状态表与可用性约束分散 | **成立**。§2.2 增加约束代号表（E 启用弹层＝分组非空＋地区可选，`SystemTabView+RegionLock.swift:548-557`；C 改锁弹层＝`regionLockChangeConfirmable`，`AppViewModel+RegionLockSettings.swift:268-275`；S 设置页＝已启用且本地目标，同文件 :230-232），状态表增加「额外约束」列并补设置页一行；§5.2 补约束用例 | 已修 |
| I4 | `SettingsValueRow` 去留依赖 D-a，缺两种分支估算 | **成立**。§3.4 该行标为「视 D-a」并写明两种结果；§5.1 对 `SettingsRows.swift` 与 `SystemTabView+RegionLock.swift` 分别给出采纳（−45／−60）与否决（−23／−50）两组估算 | 已修 |
| I5 | 删除 3 个文案 key 须同步从测试 key 数组删除 | **成立**。`RegionLockSettingsUITests.swift` 第 1522、1524、1525 行即这三个 key。§2.3 改为三步操作指令（语言包增删改、测试数组删三加八、运行筛选测试） | 已修 |
| I6 | 「与先例 `ProxyNodeSearchFilter` 一致」表述过宽 | **成立**。先例（`ProxyProvidersAndGroupsView.swift:604-612`）只按空白分词且要求每词命中，没有归一化、层级与别名。§3.3 改为「分词方式与先例一致；归一化、命中层级与别名匹配为本稿新逻辑」 | 已修 |
| I7 | §5.1 缺测试文件行 | **成立**。补新增 4 个（含替代 `RegionLockCountryResolutionTests` 的文件）、修改 4 个测试文件的行与估算 | 已修 |
| I8 | 策略中已存国家码不在当前系统列表时的显示 | **成立**，原稿未覆盖。§1.1 补规定：锚点仍显示该码（取不到名称退化为纯代码），选择器打开时插到列表首位并标注「当前值」，筛选时不排除；§2.3 增 key `ui.settings.region_lock_country_pick_current`；§3.1、§5.2、§6（目检项 12）、§7 同步补齐 | 已修 |
| m1 | 可见行数「约 9 行」改「约 10 行」 | **成立**。§1.1 与 §6 目检项 5 改为约 10 行 | 已修 |
| m2 | 「us 命中 7 项」改为约 7～8 项 | **成立**，该数字随系统版本变化。§0.4 改为「约 7～8 项（随系统版本变化）」 | 已修 |
| m3 | 确认入口防御层不用 `fatalError`，改为白名单校验＋忽略＋清提示＋debug 日志 | **成立**。按协调席裁定改写 §3.4：只接受非空且在 `countryCodes` 内的两位码，否则忽略本次确认、清提示、记 debug 日志；确认路径上不可达的 `.unrecognized`／`.multipleCountries` 分支随 `resolveRegionLockCountryInput` 删除；`resolveCountryInput` 只剩搜索层调用。核实 `appendLog(level:)` 接受任意等级字串（`AppViewModel+Logging.swift:21-33`），debug 日志在日志界面按 INFO 归一显示，不按错误显示（`LogsTabView.swift:265-274`）；§0.4 记录该事实并注明「三级日志」是本稿实施前的基线 | 已修 |
| m4 | D-d 理由补充数据源差异，两种做法并列 | **成立**。§4 D-d 改为并列两种做法（① 完整列表：覆盖全部国家但须同样提供别名搜索；② 精简列表＝随包表覆盖的国家码（补键前 27 个、补键后 30 个）＋「不设置」：与当前数据源一致、别名覆盖完整，但 27 个之外的国家无法选择），注明协调席倾向 ②、由 BOSS 定 | 已修 |
| m5 | §7 补「国家总数随 CLDR 更新变化；条目数测试只设下限」 | **成立**。§7 首行补齐；§5.2 条目集用例注明「只设下限」 | 已修 |
| m6 | 改写后的英文 help 文案与既有 help key 语调一致 | **成立**。地区锁定各 help key 的英文为完整句式、句末带句号（`en.lproj/Localizable.strings:1095-1135`）。§2.3 的英文 help 保持两句、句末句号的写法，并在用途列注明 | 已修 |
| D-a 补充 | 写明「改选」的效力范围 | **采纳**。§1.2 与 §4 D-a 写明：启用弹层内的改选只对本次启用有效并写入策略；改锁弹层同选项默认显示策略中的当前国家（请求带设置页刚选的新值时显示该值），不重新推导覆盖；换选项默认显示新选项的推导值；设置页行显示策略值。其中「请求带新值时显示该值」是为兼容既有「设置页仅改期望国家」路径（`requestRegionLockChange(option:proposedCountry:)` 同选项分支，`AppViewModel+RegionLockSettings.swift:244-246`）所作的精确化；§6 目检项 8 补对应检查 | 已修 |
| D-c 补充 | 提示文案覆盖节点名推导成功的情形 | **采纳**。§2.2、§2.3、§4 D-c 的提示文案改为「已按地区名或节点名自动推导，可改选」，英文同步；help 文案同步提及节点名 | 已修 |
| 补 1 | 节点名推导应使用保留候选的变体，不能直接用歧义时返回 nil 的 `suggestedCountryCode(forOption:)` | **成立**。`suggestedCountryCode(forOption:)` 经 `uniqueCountry`（`RegionLockCandidateDetection.swift:103-106`）在多国时返回 nil，候选集合丢失。§3.5 新增 `candidateCountries(forName:) -> [String]`（取第一个非空层的去重候选；分层匹配内部函数改 `internal`），占比统计按「候选唯一才计入某国，多国候选或无候选不计入」；`countrySuggestion(forOption:)` 与 `suggestedCountryCode(forOption:)` 均建立在它之上。§5.2 补「多国候选不计入」「保留候选的变体」用例 | 已修 |
| 补 2 | 随包对照表缺 `china`、`uae`／`unitedarabemirates`，须补主要节点地区的英文名与缩写并补测试 | **成立，且缺口更大**：实查随包表，中国（CN）与阿联酋（AE）中英文键整体缺失，英国缺 `england`，韩国缺 `republicofkorea`，俄罗斯缺 `russianfederation`，乌克兰（UA）缺失。§0.4 记录缺口；§3.1 与 §5.1 列出补键清单（CN／AE／UA 整体补入，GB／KR／RU 补键）；§5.2 在 `RegionLockCountryInputTests` 与 `RegionCountryCatalogTests` 补断言；补入键同时服务推导与别名搜索 | 已修 |
| 补 3 | 推导函数第二笔修正（两位码大小写形态、两层合并判歧义、异常保留码补齐 10 个），设计稿按修正后口径引用 | **采纳**。修正当时尚未落地，§0.4 曾标注「未实读」；§3.5 组名推导规则按修正后口径描述（宁漏勿错），并注明补入的小写两位码键只用于整名精确匹配与搜索别名；§3.1 异常保留码集合改以其 `exceptionallyReservedCodes` 为单一来源（10 个）；§5.2 补「宁漏勿错」用例；§7 合并顺序行同步。该修正现已合入 `integration`（`27a1c0b5`，经 `39577248`），全文改为按 `01545829` 实读（见 N1） | 已修 |
| N1 | 国家数量事实错误（五处写成 257） | **成立**。独立脚本复测：`Locale.Region.isoRegions` 292 项中十个异常保留码 `EU／EZ／QO／UN／AC／CP／DG／EA／IC／TA` 全部出现，两位字母码 261−10＝251；此前的 257 是已废弃 API `Locale.isoRegionCodes` 的数量（含其中 6 个异常保留码），被误当成国家数。§0.4、§3.1、§4 D-d、§7、§9 C1 全部更正为 251，算式改为 292−31−10＝251，并在 §0.4 单列一行说明 `isoRegionCodes` 不能作为依据；推导增强第二笔 `27a1c0b5` 已合入 `integration`（`39577248`），头部基准改为 `01545829`，§0.2／§0.4 中「未实读」的部分改为已实读并更新行号（`suggestedCountryCode` :91-98、辅助函数 :101-229、`exceptionallyReservedCodes` :296-298（与 `registeredTwoLetterCodes` :300-302 合计区间 :296-302）、`normalize` :231-237、`resolveCountryInput` :267-287） | 已修 |
| N2 | `SettingsMenuRow` 未透传 `maxHeight`，按 §5.1 实施会漏掉高度收敛 | **成立**。`AttachedPopoverMenu` 在 `SettingsMenuRow` 内部构建（`SettingsRows.swift:82`），原稿只给了 `allowsKeyFocus`／`scrollsContent` 两个透传参数。§1.1 末段与 §5.1 补「`SettingsMenuRow` 增加 `maxHeight`（默认 `nil`）并透传，既有调用点行为不变」；§5.2 默认参数用例补 `maxHeight == nil` | 已修 |
| N3 | `candidateCountries(forName:)`「取第一个非空层」与「两层合并判歧义」矛盾 | **成立**。按前者实现时「US 日本」会被词边界层短路为只有 US，与 `suggestedCountryCode(forOption:)` 第 95-97 行的合并口径不一致。§3.5 接口段改为：旗帜层非空则返回旗帜候选；整名精确命中返回单元素；否则返回词边界层与包含层合并去重后的候选；§5.2「保留候选的变体」用例补「US 日本 → [US, JP]」 | 已修 |
| n1 | §2.3 步骤 2 按行号删 key 会错位 | **采纳**。改为「删除这三个 key 所在行（当前行号 1522／1524／1525，自上而下删除时后续行号随之减一；以 key 名定位，不按行号定位）」 | 已修 |
| n2 | `hint_derived` 仅 D-c 采纳时新增，key 数量应为 8／7 两种 | **采纳**。§2.3 步骤 1、2 与 §5.1、§5.2 注明条件 | 已修 |
| n3 | §2.2 状态表按 D-a 采纳口径书写，须注明 | **采纳**。§2.2 表前注明「本表按 D-a 采纳口径；D-a 否决时 derived 且已选等于推导值的行改为只读值行」 | 已修 |
| n4 | 台账 I2 的分母表述与正文不一致 | **采纳**。统一为「分母＝计入的候选数（候选唯一者）」 | 已修 |
| n5 | 占比判定的浮点风险 | **采纳**。§3.5 改为「数据装载时先算 `thresholdPercent = Int(ratio × 100)`，判定用 最高票 × 100 ≥ 计入候选总数 × thresholdPercent」；§5.1 同步 | 已修 |
| n6 | m3 台账表述与 §0.4 基线说明 | **采纳**。台账 m3 改为「debug 日志界面按 INFO 归一显示，不按错误显示」；§0.4 日志等级行注明「三级日志」是本稿实施前的基线事实 | 已修 |
| P1 | 对 `3bfd7867` 复验新提：§0.2「形态约束 :143-146」指向的是文档注释，实现代码在 :187-190 | **成立**（协调席实读 143-146 为注释、187-190 为实现）。改为「形态约束实现 :187-190，约束说明见注释 :143-146」；辅助函数改为逐个列出 :101-104、:109-136、:147-196、:202-229（上一轮「差一行应为 :101-230」的意见本身有误，:229 即闭合括号，第四轮复验已纠正） | 已修 |
| p1 | §5.2「目录缺失」用例缺前提，与 §3.5「组名推导返回 derived 即结束」有歧义 | **成立**。用例注明须为组名不可推导的选项（如「AI-Pool」）；组名可推导的选项不读目录 | 已修 |
| p2 | `countryCodes` 口径模糊：白名单另含 31 个三位数字串，直接暴露全集会使 §5.2「条目集 == countryCodes」失败 | **成立**。§0.4 与 §3.4 明确 `countryCodes` 在定义处只取两位 ASCII 字母码并转大写（251 项），数字串由该过滤承担 | 已修 |
| p3 | 台账 N1 行号（:296-298）与正文（:296-302）不一致 | **不成立**（第四轮复验纠正：台账原写的 :296-298 精确指向该常量，正文的 :296-302 是两个常量的合计区间，二者引用对象不同）。台账恢复为 `exceptionallyReservedCodes` :296-298，并注明与 `registeredTwoLetterCodes` :300-302 合计区间 :296-302 | 已修 |
| p4 | 复验附带观察：`Int(ratio × 100)` 对部分小数会因浮点表示误差截断（原举例 0.85 不准确，实为 0.29 → 28.999… → 28） | **采纳**。§3.5 改为 `Int((ratio × 100).rounded())` | 已修 |
| q1 | 对 `eff5fc25` 复验新提：辅助函数范围与台账行号各多含一个空行、取整举例不准 | **成立**（协调席实读：:229 为闭合括号、:230 空行；:296-298 为常量、:299 空行；0.85×100 精确得 85，0.29×100 得 28.999…）。已按本表 P1／p3／p4 更新后的表述修正 | 已修 |
