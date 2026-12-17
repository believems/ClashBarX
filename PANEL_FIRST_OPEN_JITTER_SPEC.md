# ClashBarX 面板首开抖动治理设计规格（路线 A：持久化布局分量）

状态：**已收口＋已入库**（BOSS 2026-12-16 裁定「这样收口吧，不用发新版本，保证本机的是最新的就行」→ **2026-12-17 追加裁定「随 v1.3.1 入库发货」**）——评审-修复闭环完成、路线 A 已实施并本机验证通过；**B/C 不重议**。
> **裁定语境澄清（2026-12-17）**：原状态行「**不发 v1.3.1 新版本**」指的是**不为面板件单独发版**（当时无在途发版计划），不是「v1.3.1 这个号永不发布」。BOSS 2026-12-17 拍定**下一版号＝v1.3.1**（承载 Windows 清债＋平移批，见 `WPF_RETIREMENT_SPEC.md` D12），该前提已变更 → 面板件**搭车入库、零额外发版成本**，7 个文件（4 改 3 新）随该版发货。原留档 `~/cbx-patches/` 保留作历史备份。
适用版本：**v1.3.1（Mac 侧，随该版发货）**
基线：integration @ 89dcb8a + 提速②③（**已于 2026-12-17 入库**；入库前本机验证正常，PID 92364）
入库验证（2026-12-17，协调席亲跑四步）：`swiftformat --lint` **0/160**／`swiftlint` **零输出**／`swift build` **Build complete、warning 0**／`swift test` **218 tests, 7 skipped, 0 failures**。
> 入库时顺手清一条**既有** build warning（非本件引入，HEAD 即有）：`StatusItemController.togglePopover` 内两个重复 `guard let button = statusItem.button`，前者被后者 shadow 致未用 → 删后者重复 guard，前者绑定贯穿到 `openPopover`（同步段内 `statusItem.button` 稳定，语义等价）。同族全文件查：另两处 guard（`:300`／`configureStatusItem`）的 button 均有使用，无残留。
修订：r3（处置复验 3 条 Minor：单测构造纪律+8b、日志 `--info` 与会话分隔、一处措辞精确化，见 §9.3）

## 0. 基线与纪律

- 四步验证缺一不可：`swiftformat --lint` / `swiftlint`（基线归零不恶化）/ `swift build` / `swift test`（当前基线 **201 tests, 7 skipped, 0 failures**，新增测试只增不减）。
- 修复治本不治标：同族问题（首开跳、切页签跳、min-clamp 底部空白）全量覆盖，不做单点修。
- 禁复活死路：**不得**用 `NSHostingController.view.fittingSize` / `layoutSubtreeIfNeeded` 同步量高作面板初始高度（2026-12-16 实证翻车，见 §1.3）。
- 不引入第三方依赖、不新增用户可见文案（无本地化改动）、不新增设置项。
- 并发口径不变：全部 `@MainActor`；新增存储抽象须 `Sendable`，不在 `Task` 里捕获非 Sendable 可变状态。

## 1. 根因与代码实证（评审可逐条抽验）

### 1.1 抖动链（首开 320 → 真实高度一帧硬跳）

1. `StatusItemController.openPopover` 先 `applyPopoverSize(preferredHeight: popoverLayoutModel.resolvedPanelHeight)`（`StatusItemController.swift:346`），冷启动模型初值 **320**（`PopoverLayoutModel.swift:14`）；紧接 `makeKeyAndOrderFront`（`:348`）——**窗口此刻已按 320 可见**。
2. 真实高度由四个分量决定：header / modeAndTab / footer / 页签内容，全部经 `reportHeight`（`MenuBarRootView.swift:100/104/115/215`）→ `HeightReportingModifier` 的 `GeometryReader + Color.clear.task(id: geometry.size.height)`（`HeightReportingModifier.swift:7-13`）。**`.task` 只能在首帧之后异步执行**，这是「先显示后知道高度」的机制性根源。
3. 四分量齐备才 `hasResolvedCurrentTabLayout`（`MenuBarRoot+Layout.swift:8-10`）→ `resolvedPanelHeight`（`:29-32`）→ `onChange(of: resolvedPanelHeight)` 发布（`MenuBarRootView.swift:156-158`）→ `publishPreferredPanelHeight` → `requestPanelHeight`（`MenuBarRoot+Layout.swift:68-71`）→ `$resolvedPanelHeight` sink（`StatusItemController.swift:471`）→ `applyPopoverSize` → `setFrame(display: true, animate: false)`（`:654-659`）= **可见硬跳**。
4. 面板内容自身也在同一 pass 从 320 变为真实高度（`MenuBarRootView.swift:123-126` 的 `.frame(height: resolvedPanelHeight)`），窗口与内容同步跳。

### 1.2 同族：切页签也跳 + 两侧公式不恒等

- `onChange(of: rootViewModel.currentTab)` 与 `onChange(of: appViewModel.activeMenuTab)` 都把 `currentTabContentHeight = 0`（`MenuBarRootView.swift:146/153`）→ `hasResolvedCurrentTabLayout` 转 false → 回退 `popoverLayoutModel.resolvedPanelHeight`（上一页签高度）→ 新页签量完再跳一档。
- 静态页签（`rules` / `connections` / `logs`，`tabUsesDynamicHeight == false`，`MenuBarRootView.swift:200-207`）**从不报告内容高度** → `publishPreferredPanelHeight` 的 guard 永不通过 → 沿用上次面板高度（既有语义，本设计保留）。
- **既有缺陷（评审 C1 抓出，本设计一并治）**：两侧公式今天就不恒等——
  - 模型侧：`min(maxPanelHeight, max(min(minPanelHeight, maxPanelHeight), requested.rounded(.up)))`（`PopoverLayoutModel.swift:40-46`，**含 ceil + min 下限**）
  - 视图侧：`max(1, min(fixedSectionHeight + tabScrollAreaHeight, maxPanelHeight))`（`MenuBarRoot+Layout.swift:29-32`，**无 ceil、无 min 下限**）
  → 实测分量含小数时差 <1pt；总高 < `minPanelHeight`(280) 时窗口 280、内容框更矮 → **底部空白**（今天稳态即存在）。

### 1.3 上次翻车的确切原因（死路定性，禁复活）

`PanelGlassContainerController.loadView` 冷构建时造的是 `side = shadowMargin * 2 + 100 = 140` 的容器、glass 为 `100 × 100`（`PanelGlassContainer.swift:52-54`），子 hosting view 随 glass 只有 **100 × 100**；容器 frame 要到 `ensurePopoverContent` 后段（`StatusItemController.swift:417`）才被设为面板尺寸。在该时刻做 `layoutSubtreeIfNeeded() + fittingSize` 等于**在 100pt 宽的盒子里量理想尺寸**：`MenuBarRootView` 强制 `width = T.panelWidth = 360`（`:91`）溢出、动态页签内容带 `.fixedSize(horizontal: false, vertical: true)`（`:227`）使 ScrollView 理想高度 = 全部内容展开高度 → 量出垃圾值 → 面板巨幅空白 + 左右裁切（BOSS 2026-12-16 截图实证，已全撤）。

**结论**：真实高度只能来自「渲染过的 GeometryReader 实测值」。路线 A 的本质是**把上一次实测值持久化，作为本次首帧的初值**，不做任何同步测量。

## 2. 决策点（BOSS 已拍板，勿改）

| 编号 | 决策 | 状态 |
| --- | --- | --- |
| D1 | 走路线 A：持久化上次真实布局分量，首帧即按真实高度显示 | BOSS 2026-12-16 拍板 |
| D2 | 不做 B（首帧隐形闸门）——与提速目标对冲 | 已否 |
| D3 | 不做 C（视图树常驻/原优化①）——内存权衡 | 已否（沿用先前裁定） |
| D4 | 禁 fittingSize / 同步量高路线 | 铁律（翻车实证） |
| D5 | 提速②③保留不动（刷新链推迟首帧后、稳定 pass 11→4） | 已本机验证正常 |
| D6 | 两侧高度公式统一为模型式（ceil + min/max clamp），内容区高度由生效总高反推 | r2 采纳评审 C1 方案 (a) 并加强，见 §3.1 |

## 3. 方案设计

### 3.1 核心不变量（防抖动的充要条件，必须可单测）

> **首帧窗口高度 == 首帧 SwiftUI 内容高度。**

窗口高度来自 `PopoverLayoutModel.resolvedPanelHeight`（种子），内容高度来自 `MenuBarRootView.resolvedPanelHeight`（分量计算）。两者在**没有任何实测值到达时**必须算出同一个数。

**r2 修订（处置 C1）**：原稿「视图公式与今天逐字等价」与「两侧公式完全一致」互斥（今天两侧本就不同式，§1.2）。定稿取**统一公式**：

```
fixed      = effectiveHeader + effectiveModeAndTab + effectiveFooter
available  = max(0, maxPanelHeight - fixed)
content    = effectiveTabContentHeight            // 实测 > 0 用实测，否则用记忆
hasResolved = 三固定分量均 > 0 && content > 0
rawTotal   = hasResolved ? fixed + min(max(1, content), available)
                         : modelResolvedHeight
resolved   = clampRequested(rawTotal, minPanelHeight, maxPanelHeight)   // 与模型同式：ceil + min/max
scrollArea = max(0, resolved - fixed)                                    // 由生效总高反推，恰好填满
```

- **明示偏离今天行为**（视觉等价 + 一处改善）：
  - ceil 引入 ≤1pt 差额（`MenuBarRootView.swift:89` 的 `Spacer(minLength: 0)` 与 `.frame(alignment: .topLeading)` 吸收，不可见）；
  - `scrollArea` 由 `min(content, available)` 改为 `resolved - fixed`：content ≤ available 时差额 ≤1pt；**总高被 min clamp 抬高时内容区填满内容框**（`fixed + scrollArea == resolved` 恒成立），消除今天「窗口 280 / 内容框 250 → 框外 30pt 死区」的既有错位。**精确表述**：min-clamp 下剩余空间落在 ScrollView 内部（footer 贴面板底），这是 `minPanelHeight` 的固有语义、不是新增空白；今天则是死区落在内容框之外（footer 下方）。content > available 时 `resolved = max` → `scrollArea = available`，与今天一致。
  - 未解析分支（静态页签/无记忆）：`rawTotal = modelResolved` → `clamp` 幂等（模型 resolved 恒为 clamp+ceil 后的区间内整数）→ `scrollArea = modelResolved - fixed`。**公式形态与今天 `fallbackTabScrollAreaHeight` 等价，但 `fixed` 改取 effective**：无记忆时（分量全 0）与今天逐字相同；有记忆时首帧 ScrollView = resolved − 记忆固定高（今天是 resolved − 0 全高），属**有意改善**（首帧即按记忆固定分量收缩，footer 不再被 clip 后弹入），不是等价表述。
- **parity 证明要点**（单测 8 钉死）：记忆总高按 I1 记的是**模型生效值** `clamp(rawTotal_last)`；首帧 `rawTotal_new` 在屏幕不变时等于 `rawTotal_last`（分量同源），故 `clamp(rawTotal_new) == 种子`。min-clamp / max-clamp / 换屏（max 变化）三种情形两侧同式同 clamp → 仍恒等。
- effective 回退**必须保留**：否则首帧 `hasResolved` 为 false，ScrollView 走 fallback 全高、footer 被 clip 后弹入，内部布局层面打折（评审 C1 修法 (a) 的要求）。

### 3.2 持久化 schema

- 键：`clashbar.panel.layout.v1`（UserDefaults，domain `com.clashbar`，与 `Scripts/package_app.sh:6` BUNDLE_ID 一致），值为 JSON `Data`。
- 结构（`PanelLayoutMemory: Codable, Equatable, Sendable`）：

```swift
struct PanelLayoutMemory: Codable, Equatable, Sendable {
    var schemaVersion: Int = 1
    var header: CGFloat = 0            // 固定分量：顶栏
    var modeAndTab: CGFloat = 0        // 固定分量：模式+页签条
    var footer: CGFloat = 0            // 固定分量：页脚
    var tabContentHeight: [String: CGFloat] = [:]   // 动态页签内容实测高（RootTab.rawValue 键）
    var tabPanelHeight: [String: CGFloat] = [:]     // 各页签上次「模型生效」面板总高（含静态页签）
}
```

- **`tabPanelHeight` 语义收紧（处置 I1）**：一律记 `requestPanelHeight` 之后的 `popoverLayoutModel.resolvedPanelHeight`（**clamp + ceil 后的生效值**），不得记视图侧未 clamp 的原始和——否则矮面板记忆永远偏低、每次首帧复现 mismatch 并自我强化。
- **不持久化** `maxPanelHeight`（屏幕相关，每次 `refreshPopoverMaximumHeight` 现算）、不持久化宽度（常量 360）。
- 载入消毒（`sanitized()`）：`schemaVersion != 1` → 整份丢弃回落空记忆；每个 CGFloat 须 `isFinite && 1...4096`，否则**丢弃该字段**（其余保留）；未知 tab 键丢弃；`tabContentHeight` 只接受 `RootTab.usesDynamicHeight == true` 的键、`tabPanelHeight` 只接受 `RootTab.allCases` 键（动态判定单源见 §3.10）。
- 空记忆语义 = 今天的行为（320 起步、首帧后上报），保证首次安装不劣化。

### 3.3 存储抽象（可测；沿用「协议 + 默认实现 + init 参数注入」的既有模式）

> r2 措辞修正（M5）：`PopoverLayoutModel` 不经 `AppDependencies` 装配（全仓唯一构造点 `StatusItemController.swift:195` 直接 new），故此处只沿用协议注入模式，不声称走 AppDependencies。

```swift
protocol PanelLayoutMemoryStoring: Sendable {
    func load() -> Data?
    func save(_ data: Data)
}

struct UserDefaultsPanelLayoutMemoryStore: PanelLayoutMemoryStoring {
    static let key = "clashbar.panel.layout.v1"
    func load() -> Data? { UserDefaults.standard.data(forKey: Self.key) }
    func save(_ data: Data) { UserDefaults.standard.set(data, forKey: Self.key) }
}
```

测试用内存假存储（计数 load/save）注入，验证「record 不写盘、flush 才写」。

### 3.4 共用纯函数（把高度数学从 SwiftUI 抽出，两侧同式单一来源）

新文件 `Sources/ClashBar/ViewModels/PanelLayoutSizing.swift`：

```swift
struct PanelLayoutBounds: Equatable, Sendable {   // 参数收敛值类型（swiftlint 上限 5 参，见 §10.2）
    let minPanelHeight: CGFloat
    let maxPanelHeight: CGFloat
}

enum PanelLayoutSizing {
    /// 与 PopoverLayoutModel.recalculate 同式：min(max, max(min(minPanel, max), ceil(requested)))。
    static func clampRequested(_ requested: CGFloat, bounds: PanelLayoutBounds) -> CGFloat

    /// §3.1 的 rawTotal → resolved（唯一权威公式，模型与视图都调它）。
    static func panelHeight(fixedSectionHeight: CGFloat, contentHeight: CGFloat,
                            bounds: PanelLayoutBounds,
                            modelResolvedHeight: CGFloat, hasResolved: Bool) -> CGFloat

    /// 内容区高度由生效总高反推，恰好填满：max(0, resolved - fixed)。
    static func scrollAreaHeight(resolvedPanelHeight: CGFloat, fixedSectionHeight: CGFloat) -> CGFloat

    /// 分量回退单源：实测 > 0 用实测，否则用记忆（视图与单测共用）。
    static func effectiveHeight(measured: CGFloat, remembered: CGFloat) -> CGFloat
}
```

`MenuBarRoot+Layout` 与 `PopoverLayoutModel` 都改为调用它（消除公式漂移）。`requestPanelHeight` / `updateMaximumPanelHeight` 的 **0.5pt 阈值语义不变**。

### 3.5 模型侧记忆与 API（`PopoverLayoutModel`）

```swift
init(initialTab: RootTab = .proxy,
     maxPanelHeight: CGFloat = 640,
     preferredPanelHeight: CGFloat? = nil,     // nil = 用记忆种子；显式值优先（测试/兜底）
     minPanelHeight: CGFloat = 280,
     memoryStore: PanelLayoutMemoryStoring = UserDefaultsPanelLayoutMemoryStore())
```

- 载入并消毒记忆 → `private(set) var memory: PanelLayoutMemory`。
- 种子：`requestedPanelHeight = preferredPanelHeight ?? memory.tabPanelHeight[initialTab.rawValue] ?? 320`。
- 新增 API（全部 `@MainActor`，`record*` 只改 RAM 不写盘）：
  - `func recordFixedSection(_ kind: PanelFixedSection, height: CGFloat)`（`enum PanelFixedSection { case header, modeAndTab, footer }`）
  - `func recordTabContentHeight(_ height: CGFloat, for tab: RootTab)`（仅 `usesDynamicHeight` 页签）
  - `func recordResolvedPanelHeight(for tab: RootTab)`：**无高度参数**，内部一律取 `self.resolvedPanelHeight`（生效值，处置 I1，杜绝调用方传错值）
  - `func seedPanelHeight(for tab: RootTab)`：`requestPanelHeight(memory.tabPanelHeight[tab.rawValue] ?? resolvedPanelHeight)` → 随后 `recordResolvedPanelHeight(for: tab)`（静态页签据此留记忆）
  - `func flushMemory()`：`try? JSONEncoder().encode(memory)` → `store.save`；**编码失败静默跳过**（M2：NaN/±inf 会抛错，sanitize 只防读不防写；下次 flush 自愈），幂等
- 记忆读取供视图回退：`func rememberedContentHeight(for tab: RootTab) -> CGFloat`、`memory.header/modeAndTab/footer`。
- `recalculateResolvedPanelHeight` 改调 `PanelLayoutSizing.clampRequested`（语义逐字保留）。

### 3.6 视图侧有效分量回退 + 统一公式（`MenuBarRoot+Layout.swift`）

```swift
private var effectiveHeaderHeight: CGFloat { topHeaderHeight > 0 ? topHeaderHeight : popoverLayoutModel.memory.header }
private var effectiveModeAndTabHeight: CGFloat { modeAndTabSectionHeight > 0 ? modeAndTabSectionHeight : popoverLayoutModel.memory.modeAndTab }
private var effectiveFooterHeight: CGFloat { footerBarHeight > 0 ? footerBarHeight : popoverLayoutModel.memory.footer }
private var effectiveTabContentHeight: CGFloat {
    currentTabContentHeight > 0 ? currentTabContentHeight
        : popoverLayoutModel.rememberedContentHeight(for: rootViewModel.currentTab)
}
```

- `hasMeasuredFixedSections` / `hasResolvedCurrentTabLayout` / `fixedSectionHeight` 改用 effective 值。
- `resolvedPanelHeight` → `PanelLayoutSizing.panelHeight(...)`（§3.1 统一式，**含 ceil + min clamp**，明示偏离今天视图公式）。
- `tabScrollAreaHeight` → `PanelLayoutSizing.scrollAreaHeight(resolvedPanelHeight:fixedSectionHeight:)`（两分支统一，删除 `fallbackTabScrollAreaHeight` / `availableTabScrollAreaHeight` 的重复数学；`available` 仅在 `panelHeight` 内部用）。
- `updateSectionHeight`：设 `@State` 后调 `recordFixedSection`（`SectionHeightTarget` → `PanelFixedSection` 映射）。
- `updateCurrentTabContentHeight`：设 `@State` 后调 `recordTabContentHeight`（保留 `tab == currentTab` 守卫与 0.5pt 阈值）。
- `publishPreferredPanelHeight`：`requestPanelHeight(...)` 后调 `recordResolvedPanelHeight(for: rootViewModel.currentTab)`（**取模型生效值**）；guard 保留（静态页签仍不发布，由 §3.7 seed 留记忆）。

### 3.7 切页签同族覆盖（`MenuBarRootView.swift`）

两处 `onChange`（`:145-149` currentTab、`:150-155` activeMenuTab）在 `currentTabContentHeight = 0` 之后**立即** `popoverLayoutModel.seedPanelHeight(for: tab)`：

- 动态页签：先按该页签记忆总高显示 → 实测到达后微调（记忆准确则 0 跳）。
- 静态页签：记忆总高即最终高度（无内容实测），并留记忆供下次。
- `onAppear`（`:135-144`）逻辑不变（`publishPreferredPanelHeight` 因记忆回退在首帧即可通过 guard）。
- **不会形成两次 resize**（评审风险面 6 已核）：seed 与随后实测发布之间被 `requestPanelHeight` 与 `recalculate` 的 **0.5pt 双阈值**挡住；记忆准确时 `applyPopoverSize` 的 `guard frame != panel.frame`（`:658`）直接跳过 setFrame。

### 3.8 控制器侧（`StatusItemController.swift`）

1. `init`：`PopoverLayoutModel()` 保持无参构造（默认 `.proxy` 种子），在 `init` 体内 `bindPopoverLayout()` 之前调 `seedPanelHeight(for: appViewModel.activeMenuTab)`——避开存储属性初始化器不能引用实例成员/协变 Self 的限制。
   - **注明（M3）**：`panel` 存储属性（`:245-253`）以构造时 `resolvedPanelHeight` 建 contentRect；init 体内 seed 后 `panel.frame` 暂为旧值，由 `openPopover` 的 `applyPopoverSize`（`guard frame !=` 触发 setFrame）兜底，**不需要动存储属性初始化器**。
2. `openPopover`：在 `refreshPopoverMaximumHeight`（`:345`）之后、`applyPopoverSize`（`:346`）之前插 `popoverLayoutModel.seedPanelHeight(for: appViewModel.activeMenuTab)`——覆盖「经快捷操作/Panel 菜单先切页签再开面板」与 `presentPopover(tab:)` 路径。sink 经 `RunLoop.main` 异步派发，但 `resolvedPanelHeight` 在 `requestPanelHeight` 内**同步**更新，故 `:346` 读到的已是种子值；随后 sink 同值到达被 `guard frame !=` 挡掉，无二次 setFrame。
3. `closePopover`：`unloadPopoverContent()`（`:373`）之前插 `flushMemory()`。`closePopover` 是所有关闭路径的唯一出口（toggle `:307-309`、外部点击 `:598-600`、屏幕丢失 `:632-634`，评审已核全仓无其它 orderOut 路径）。
4. `shutdown`：`unloadPopoverContent()`（`:288`）之前插 `flushMemory()`（覆盖「面板开着直接退出」）。
5. **settle-flush（处置 I2）**：`schedulePanelStabilizationPasses` 尾轮（`pass == 3` 且 `panel.isVisible`，此时高度已 settle）追加一次 `flushMemory()` → 首次会话即被强杀/崩溃也有记忆，不再「该类用户永远每次首开都跳」。每会话最多 2 次写盘（尾轮 + 关闭），churn 可忽略；close flush 仍是权威兜底（尾轮之后数据到达引起的高度变化由它覆盖）。
6. **客观判据日志（处置 M8 替代录屏，r3 按复验 Minor 2 修正）**：`applyPopoverSize` 在 `setFrame` 成功后 `Self.panelLog.info("panel size applied: h=\(preferredHeight, privacy: .public)")`（subsystem `com.clashbar` / category `panel`，`:228` 已有 logger）。取日志命令**必须带 `--info`**（`log show` 默认级别不含 info）：

   ```sh
   log show --info --predicate 'subsystem == "com.clashbar" && category == "panel"' --last 10m --style compact
   ```

   **判据按会话分隔计数**：以既有 `openPopover`（`:342`）/ `closePopover`（`:367`）info 日志为界，数一次 open→close 会话内的 `panel size applied` 条数。屏幕参数变化经 `refreshPopoverScreenGeometry`（`:629-644`）会额外调 `applyPopoverSize`、pin 常驻同理，**不按会话分隔会误判 S1/S2**。小M 无屏幕录制权限，日志比目检/录屏更可核。
7. **不动**：`ensurePopoverContent`、玻璃容器、`HeightReportingModifier`、提速②③的轮次与时机（第 5 条只在尾轮加一次 flush，不改轮数/睡眠/placePopoverPanel 收敛）。

### 3.9 写入时机与失效自愈

- 写盘点：**尾轮 settle-flush + closePopover + shutdown**（每会话 ≤2 次，零 churn）；`record*` 只改 RAM。
- 强杀/崩溃：尾轮已 flush → 有记忆（I2 已治）；尾轮前崩溃 → 回落上一次已存记忆（不劣于今天）。
- 换语言 / 换外观 / 字体变化 → 记忆分量略偏 → **一次校正跳**，随后 flush 自愈（明示为已知残留，非缺陷）。
- 换屏 / 屏幕可用高度变化 → `maxPanelHeight` 现算 + 两侧同式 clamp，记忆总高被钳到当前 max，首帧仍 parity。
- 数据量剧变（换配置、分组数大变）→ 一次校正跳（内容真的变了，属合理 resize；首帧可能短暂空白，见 S8）。
- schema 升版：改 `schemaVersion` 即整份失效，无需迁移代码。

### 3.10 动态页签判定单源（处置 M6）

- 在 `RootTab` 定义处（`MenuBarRootView.swift:6-35`）加 `var usesDynamicHeight: Bool { switch self { case .proxy, .system, .network: true; case .rules, .connections, .logs: false } }`。
- `MenuBarRootView.tabUsesDynamicHeight(_:)`（`:200-207`）改为委托 `tab.usesDynamicHeight`（保留方法签名，调用点不动）。
- `PanelLayoutMemory.sanitized()` 与 `recordTabContentHeight` 都用 `RootTab.usesDynamicHeight` 判定 → **单一权威来源**，未来新增页签不会两处漂移。
- 跨层引用合法性：`RootTab` 虽定义在 Views 目录，但是全局枚举、同一 target，ViewModels 层已有引用先例（`AppViewModel+Polling.swift:108/117/128`），不新增模块边界问题。

## 4. 改动面清单（实施单源）

| 文件 | 改动 |
| --- | --- |
| `Sources/ClashBar/ViewModels/PanelLayoutMemory.swift`（新） | `PanelLayoutMemory` + `sanitized()` + `PanelLayoutMemoryStoring` + `UserDefaultsPanelLayoutMemoryStore` + `PanelFixedSection` |
| `Sources/ClashBar/ViewModels/PanelLayoutSizing.swift`（新） | §3.4 三个纯函数（唯一权威公式） |
| `Sources/ClashBar/ViewModels/PopoverLayoutModel.swift` | 记忆载入/种子/record*/seed/flush；recalculate 改调纯函数 |
| `Sources/ClashBar/Views/MenuBar/Root/MenuBarRoot+Layout.swift` | effective 分量回退 + 统一公式 + record 调用 |
| `Sources/ClashBar/Views/MenuBar/Root/MenuBarRootView.swift` | `RootTab.usesDynamicHeight`（新）、`tabUsesDynamicHeight` 委托、两处 onChange 加 seed |
| `Sources/ClashBar/Views/StatusBar/StatusItemController.swift` | init seed、openPopover seed、close/shutdown flush、尾轮 settle-flush、applyPopoverSize 日志（6 处） |
| `Tests/ClashBarTests/PopoverLayoutMemoryTests.swift`（新） | §6 单测 |

不改：`HeightReportingModifier.swift`、`PanelGlassContainer.swift`、`MenuBarLayoutTokens.swift`、本地化 strings、任何 Windows 侧文件。

## 5. 边界（明确不做）

- 不做 B 隐形闸门、不做 C 视图树常驻、不做固定高度档、不做 resize 动画化。
- 不改 `unloadPopoverContent` 的销毁语义（每次打开仍冷构建，提速①另案）。
- 不新增设置开关/文案；回滚靠 git（见 §8）。
- 不碰系统代理/TUN/Helper/内核任何链路。

## 6. 测试计划

### 6.1 纯逻辑单测（新增，`PopoverLayoutMemoryTests`）

1. 空存储 → 种子 320、记忆分量全 0（等价今天行为）。
2. round-trip：record 三分量 + 页签内容 + 生效总高 → flush → 新模型载入一致。
3. `schemaVersion` 失配 → 整份丢弃回落空记忆。
4. 非法值（NaN / ±inf / 0 / 负数 / >4096）→ 丢该字段、其余保留。
5. 未知 tab 键 / 静态页签出现在 `tabContentHeight` → 忽略（判定走 `RootTab.usesDynamicHeight` 单源）。
6. `initialTab` 种子生效；该页签无记忆 → 320；显式 `preferredPanelHeight` 优先于记忆。
7. clamp：记忆 613 + max 500 → resolved 500；min > max 时取 `min(minPanel, max)`（既有语义）。
8. **首帧 parity 不变量**（核心，先红后绿）：同一份记忆下 `PanelLayoutSizing.panelHeight(...)`（视图侧，hasResolved 由记忆分量成立）== 模型种子经 clamp 的 `resolvedPanelHeight`。
   - **记忆构造纪律（r3 按复验 Minor 1）**：测试数据必须走 `record → flush → load` 的 round-trip **自洽构造**（总高 == clamp(分量和)），此时同式同输入必然相等 → 用**精确 `==`** 断言。
   - 覆盖组合：动态页签整数分量 / **动态页签小数分量（ceil 差）** / **总高 < minPanelHeight（min clamp）** / 内容高于 max（max clamp）/ 静态页签 / 无记忆 / 换屏 max 变小 / fixed > max 极小屏。
   - **8b 不自洽输入边界**：构造「分量新、总高旧」（0.5pt 阈值与 ceil 不对称导致的漂移，上界 ≤1pt）→ 断言两侧差 **<1pt** 且模型不 publish（无第二次 resize）。视觉无感、不影响 S1 判据。
9. **内容框恰好填满**：`scrollAreaHeight(resolved:fixed:) == resolved - fixed`，且 `fixed + scrollArea == resolved` 恒成立（min-clamp 时 scrollArea > 实测内容高 → 断言框外无死区）；`fixed > resolved` 时为 0（极小屏）。
10. 有效分量回退：实测 > 0 用实测；实测 0 用记忆；两者 0 → 0（不发布）。
11. `seedPanelHeight`：有记忆用记忆、无记忆保持当前；0.5pt 阈值内不触发变更（无多余 resize）；seed 后 `tabPanelHeight` 记的是**模型生效值**（I1）。
12. flush 语义：多次 record 期间 save 计数 0；flush 后 1；重复 flush 幂等；**record 拒 NaN/inf/超界故记忆恒可编码**（`try?` 静默失败为防御性分支，经 API 不可达，见 §10.2）。
13. 新测试覆盖既有阈值行为：`requestPanelHeight` / `updateMaximumPanelHeight` 的 0.5pt 阈值与 clamp（r2 措辞修正 M4：`Tests/` 原无 `PopoverLayoutModel` 测试，故不是「既有测试零回归」而是「新测试覆盖既有行为」）。

### 6.2 四步验证

`swiftformat --lint`（0/157）→ `swiftlint`（0 violations）→ `swift build` → `swift test`（201 + 新增，7 skipped，0 failures）。

### 6.3 真机验证（BOSS 目检 + 小M 日志客观判据）

> 小M 无法程序化点开面板（macOS 27 状态项窗口归 MenuBarAgent，AX 无 menu bar 2，Panel 菜单只切页签不开面板），故场景由 BOSS 触发；**判定不靠肉眼**，用 §3.8 第 6 条的 `panel size applied` 日志序列核（命令带 `--info`，**按 open→close 会话分隔计数**）。

| 场景 | 期望与判据 |
| --- | --- |
| S1 重启 app 后**首次**打开面板（有记忆） | 该次 open→close 会话内 `panel size applied` **≤1 条**且高度==记忆种子；无 320→真实 的两段高度序列 |
| S2 切页签（proxy↔rules↔network↔system） | 每次切页签 ≤1 条（记忆准确时 0 条）；无「回退上一页签高度再跳」两段序列 |
| S3 反复开关面板 + 开关期间切页签 | 尺寸稳定、无空白、无左右裁切（BOSS 目检） |
| S4 清记忆（`defaults delete com.clashbar clashbar.panel.layout.v1`）后首开 | 允许**一次**校正跳（已知残留）；第二次开起 ≤1 条 |
| S5 换语言（中↔英）后首开 | 允许一次校正跳，之后稳定 |
| S6 小屏/外接屏切换 | 面板钳到当前可用高度，无溢出、无空白；两侧同式故日志 ≤1 条 |
| S7 提速体感（②③） | 不劣于当前基线（BOSS 体感） |
| **S8 切换配置/订阅后首开**（r2 补，M7） | 允许一次校正跳（**含首帧短暂底部空白**，路线 A 固有边界）；第二次打开稳定、空白消失 |
| **S9 矮内容面板**（r2 补，C1 加强项） | 内容总高 < 280 时面板 280，**内容框高度==窗口高度、footer 贴底、框外无死区**（今天框外有死区）；剩余空间在 ScrollView 内属 min 高度固有语义 |

## 7. 验收口径

- 四步全绿、新增单测全过、既有 201 测试零回归。
- **S1/S2 以日志序列为主判据**（`log show --info`，按 open→close 会话分隔，`panel size applied` ≤1 条/次 open），S3/S7 BOSS 目检/体感；S4/S5/S8 的一次跳为**明示已知残留**，不算失败；S9 为新增改善项须通过。
- 无巨幅空白、无左右裁切（§1.3 死路不得复现）。
- 记忆写盘点 = 尾轮 settle-flush + close + shutdown（代码审查 + 单测 12 双证）；记录值 = 模型生效值（单测 11）。
- 评审闭环记录附本文件 §9，Critical/Important 全修或带证据反驳、**复验通过**后方可实施。

## 8. 风险与回滚

| 风险 | 处置 |
| --- | --- |
| 记忆陈旧 → 一次校正跳（含短暂空白） | 自愈（下次 flush 覆盖）；S8 明示残留 |
| UserDefaults blob 损坏 | `sanitized()` 全量消毒 + schema 版本闸门 → 回落今天行为 |
| 两侧公式漂移 → parity 破坏 | 唯一权威纯函数 + 单测 8 先红后绿钉死 |
| 统一公式改动今天视图行为 | ceil ≤1pt 由 Spacer 吸收；min-clamp 改为填满（改善）；单测 9 + S9 双证 |
| init 顺序（存储属性初始化器限制） | 无参构造 + init 体内 seed；panel contentRect 旧值由 openPopover 兜底（M3 注明） |
| 编码失败（NaN/inf） | `try?` 静默跳过，下次 flush 自愈（M2 + 单测 12） |
| 尾轮 flush 记到未 settle 的值 | close flush 权威兜底；尾轮只是崩溃保险 |
| 回滚 | 未提交：`git checkout -- <改动文件>` + 删新文件；已提交：revert 单提交。记忆键残留无害（旧代码不读） |

## 9. 评审记录（闭环）

### 9.1 评审发起

- 技艺：`superpowers:requesting-code-review`（模板 code-reviewer.md）
- 评审席：`review-worker`（deepseek 系 pro 档，只读、禁派生子代理、带抽验权）
- 输入：设计稿全文 + 需求基准（BOSS 拍板 A / 禁 fittingSize / 保留②③ / 四步基线 201）+ 工作区状态说明（②③未提交，行号按工作区）+ 五维口径 + 7 项重点攻击面
- 回执结论：**Ready to implement? No** —— 1 Critical + 2 Important + 8 Minor；7 项风险面判定：①非 Critical（固有边界+自愈）②**不恒等**③入口无遗漏但有崩溃缺口④闭环成立⑤消费面安全⑥两次 resize 不成立⑦记录值语义错位

### 9.2 意见逐条处置（receiving-code-review：先验证再改）

| 编号 | 验证结论 | 处置 | 落点 |
| --- | --- | --- | --- |
| C1 首帧 parity 不恒等 | **成立**（实读 `PopoverLayoutModel.swift:40-46` 含 ceil+min clamp vs `MenuBarRoot+Layout.swift:29-32` 无） | 采纳方案 (a) 并加强：两侧统一权威公式；`scrollArea = resolved - fixed` 一并治 min-clamp 底部空白；明示偏离今天行为 | §1.2 / §3.1 / §3.4 / §3.6 / D6 / 单测 8-9 / S9 |
| I1 记录值非生效值 | **成立**（原稿 record 视图未 clamp 值，语义错位会自我强化） | 采纳：`recordResolvedPanelHeight(for:)` 去掉高度参数，内部一律取模型 `resolvedPanelHeight` | §3.2 / §3.5 / §3.6 / 单测 11 |
| I2 首会话崩溃永远无记忆 | **成立**（flush 仅 close/shutdown，强杀路径丢记忆 → 对该类用户治本零达成） | 采纳：尾轮 `pass == 3` settle-flush + close 兜底（每会话 ≤2 次写盘） | §3.8 第 5 条 / §3.9 / §8 |
| M1 锚点 :431 应为 :417 | **成立**（grep 实证容器 frame 赋值在 :417） | 采纳修正 | §1.3 |
| M2 编码失败路径未定义 | 成立 | 采纳：`try?` 静默跳过 + 单测覆盖 | §3.5 / 单测 12 |
| M3 panel 存储属性 contentRect 未注明 | 成立 | 采纳注明（不动存储属性初始化器，openPopover 兜底） | §3.8 第 1 条 / §8 |
| M4 单测 12「既有测试零回归」措辞不实 | **成立**（grep `Tests/` 无 `PopoverLayoutModel`） | 采纳改为「新测试覆盖既有阈值行为」 | §6.1 第 13 条 |
| M5 「遵循 AppDependencies 注入惯例」不符 | **成立**（唯一构造点直接 new，不经 AppDependencies） | 采纳改措辞为「协议+默认实现+init 参数注入」 | §3.3 |
| M6 动态页签判定两处漂移风险 | 成立 | 采纳**单源**方案（`RootTab.usesDynamicHeight`，`tabUsesDynamicHeight` 委托）；跨层引用有先例故不需注入键集合 | §3.10 / §4 |
| M7 数据剧变场景缺失 | 成立 | 采纳补 S8（含首帧短暂空白明示） | §6.3 S8 / §8 |
| M8 S1 目检粒度不足（建议录屏逐帧） | **部分采纳 + 强化替代**：小M 无屏幕录制权限，录屏不可行 | 改**客观日志判据**：`applyPopoverSize` 记 `panel size applied`，S1/S2 数以 ≤1 条/次 open 判定，辅以 BOSS 目检 | §3.8 第 6 条 / §6.3 / §7 |

**Declined to judge 逐条裁定**（评审搁置项，执行席裁定）：
1. 「②③已本机验证显示正常」——采信 BOSS 现场声明（「现在正常了」）+ 小M 健康核验（PID/SHA/连通 204），成立。
2. 「7 skipped 精确数无法静态核」——以 `swift test` 实跑输出为准（201/7/0），成立。
3. 「`FloatingPanel.visualInset` 对 setFrame 几何的精确影响」——本设计不动该链路；parity 断言是窗口 frame 与内容 frame 相等，visualInset 只影响玻璃绘制内缩，不破坏该等式；搁置成立，S3 目检兜底。
4. 「真机场景实际通过与否」——属实施后验收，评审阶段搁置成立。

**技术反驳**：本轮无（C1/I1/I2 与 M1/M4/M5/M6 均经实读证实；M8 为可行性替代而非反驳）。

### 9.3 复验与定稿

**复验（第 2 轮，同一评审席）**：r2 全文重读 + 9 项复核点逐一攻击 + 抽验 r2 新增锚点（`AppViewModel+Polling.swift:108/117/128`、`ProxyGroupsViewModel.swift:6/:9`、`AppViewModel.swift:199`、`tabUsesDynamicHeight` 全仓仅 `:214/:226` 两调用点）。结论：**无新增 Critical/Important，Ready to implement? Yes**。

九项判定：①parity 在**自洽记忆**下严格恒等（小数分量/min clamp/max clamp/换屏含 max<minPanel/静态/无记忆/fixed>max 极小屏逐组合推演通过）；不自洽输入差 ≤1pt → 不构成 Critical/Important；②`scrollArea = resolved - fixed` 无新回归（逐案比对今天 `MenuBarRoot+Layout.swift:24-27`，1pt 下限在已解析分支本就冗余）；③clamp 幂等恒真（模型 resolved 恒为 recalculate 输出；init 初值 1 在 recalculate 前无读者；openPopover 顺序无中间窗）；④单测口径=自洽输入精确 `==`、边界输入容差 <1pt；⑤I1 去参数化 API 够用（request 被阈值挡时 record 旧值正是窗口实际值，语义正确）；⑥尾轮 flush 成立、写盘恒为自洽快照（主 actor 串行无竞态）、未 settle 矮值不自我强化（每次首开必实测校正 + close flush 覆盖）→ **不需 hasResolved 前置判据**；⑦日志判据可执行但须补 `--info` 与会话分隔；⑧M6 单源无编译/分层问题、无遗漏调用点；⑨M1–M5/M7 落点如实。

**遗留 3 条 Minor 处置（r3 全采纳，不留尾巴）**：

| 编号 | 处置 | 落点 |
| --- | --- | --- |
| 复验 Minor 1：单测 8 缺记忆构造纪律与不自洽输入口径 | 采纳：声明 round-trip 自洽构造 + 精确 `==`；补 **8b**（分量新/总高旧 → 差 <1pt 且不 publish） | §6.1 第 8 条 |
| 复验 Minor 2：日志判据须补 `--info` + 会话分隔 | 采纳：命令写全 `log show --info --predicate … --last 10m`；判据以 `openPopover`(:342)/`closePopover`(:367) 既有 info 日志为会话界（屏幕参数变化 `:629-644`/pin 会额外记条） | §3.8 第 6 条 / §6.3 / §7 |
| 复验 Minor 3：「与今天 fallback 逐字等价」表述不准确 | 采纳：改「公式形态等价；fixed 改取 effective——无记忆时相同，有记忆时首帧即按记忆固定分量收缩 ScrollView，属有意改善」 | §3.1 未解析分支 bullet |

**定稿放行**：r3（本版）= 实施单源。Critical/Important 全修并经复验、Minor 全采纳落稿，评审-修复闭环完成，**可进入实施**。实施顺序按评审建议：先抽 `PanelLayoutSizing` + 写 parity 单测（先红）→ 改两侧公式（转绿）→ 再落 record/seed/flush 与控制器改动。

## 10. 实施记录（r3 落地，含偏差与反驳）

### 10.1 落地顺序与验证结果

1. 新文件 `PanelLayoutSizing.swift`（唯一权威公式）+ `PanelLayoutMemory.swift`（记忆/消毒/存储抽象）→ `PopoverLayoutModel` 记忆化 → **先落 17 条单测并跑绿**（含 parity 七组合、C1 既有缺陷见证、min-clamp 填满）→ 再接视图侧（`MenuBarRoot+Layout` 统一公式 + effective 回退 + record；`MenuBarRootView` 两处 onChange seed、`RootTab.usesDynamicHeight` 单源）与控制器六处（init seed / openPopover seed / close flush / shutdown flush / 尾轮 settle-flush / applyPopoverSize 日志）。
2. 四步验证：`swiftformat --lint` **0/160**、`swiftlint` **0 violations**、`swift build` 过、`swift test` **218 tests / 7 skipped / 0 failures**（基线 201 + 新增 17，零回归）。
3. 出包 `make build APP_VERSION=1.3.1` 替换 /Applications 并重启：PID 12407、mihomo 12440、SHA `f8d0d296…` 与 dist 同源；controller `v1.19.34`；连通双路 204（直连 0.04s / 经 7890 0.88s）。**诚实记录**：替换后首次连通核验返回 000（内核刚启动的瞬时超时），6s 后复测双路 204 正常。
4. 记忆键 `clashbar.panel.layout.v1` 部署后为空（面板未开过）→ 首次打开属 S4 已知残留（一次跳），关闭后写盘，第二次起 S1/S2 生效。

### 10.2 实施偏差（均为等价或加强，公式语义未变）

| 偏差 | 原因 | 处置 |
| --- | --- | --- |
| 引入值类型 `PanelLayoutBounds { minPanelHeight, maxPanelHeight }`，`clampRequested(_:bounds:)` 2 参、`panelHeight(fixedSectionHeight:contentHeight:bounds:modelResolvedHeight:hasResolved:)` 5 参；模型加 `bounds` 计算属性 | `swiftlint function_parameter_count` 上限 5，原稿 6 参违规；项目禁新增规则/覆盖项 | 参数收敛，公式逐字不变；单测与视图调用点同步 |
| 新增 `PanelLayoutSizing.effectiveHeight(measured:remembered:)` | 原稿把「实测>0 用实测否则用记忆」内联在视图，无法单测 | 抽成纯函数，视图调它，单测 `testEffectiveHeightFallback` 覆盖 |
| `hasMeasuredFixedSections` → `hasEffectiveFixedSections` | 语义已改为 effective（含记忆回退），旧名误导 | private 无外部引用，直接更名 |
| 日志插值用 `Double(preferredHeight)` | os_log 插值不直接支持 CGFloat | 等价数值，`privacy: .public` |
| 单测 12 改为「record 拒非法值 + flush 正常写盘」 | 原稿「注入 NaN 测编码失败」**经 API 不可达**：`recordFixedSection`/`recordTabContentHeight` 已 guard 拒 NaN/inf/超界，记忆恒可编码 | `flushMemory` 的 `try?` 静默失败保留为防御性分支；测试覆盖真实可达路径 |

### 10.3 技术反驳（带证据，非表演性肯定）

**对复验 Minor 1「不自洽输入差 <1pt」口径的修正**：ceil 会把 <1pt 的分量漂移放大为**整 1pt**，故上界应为 **≤1pt** 而非 <1pt。
证据（已落单测 `testInconsistentMemoryDriftUnderOnePoint`）：记忆分量 content=480 → 总高 `clamp(134+480)=614`；把分量改成 480.4（漂移 0.4 < 0.5pt 阈值）而总高仍旧 → 视图侧 `clamp(134+480.4)=ceil(614.4)=615`，与模型种子 614 差 **1.0pt**。断言用 `XCTAssertLessThanOrEqual(…, 1)`。视觉无感、不触发可见跳、不影响 S1「≤1 条日志」判据（0.5pt 阈值挡住 publish）。

### 10.4 验收取证（实测，2026-12-16 19:35–19:42）

**记忆内容自洽核验**（`defaults export` + 解码）：`header 57 / modeAndTab 70 / footer 30.65`（固定分量和 157.65）、`tabContentHeight.proxy 532.95`、`tabPanelHeight.proxy 640`——157.65 + 532.95 = 690.6 被 max 640 钳制，种子与分量同式一致 ✓。

**日志序列判据**（`/usr/bin/log show --info --predicate 'subsystem == "com.clashbar" && category == "panel"'`）：

| 时刻 | 场景 | 序列 | 判定 |
| --- | --- | --- | --- |
| 19:35:31.633 | 部署后首开（**记忆为空**） | open → `h=320`(+50ms) → `h=640`(+558ms) | **S4 残留实证**：两段跳、间隔 508ms |
| 19:35:33.993 / 19:35:35.109 | 记忆写盘后重开 | 各**一条** `h=640`（+139/+140ms） | 无 320 段 ✓ |
| 19:37:24.976 | **冷启动重启后首开**（记忆在位） | open → `h=640`(**+5ms**) | **S1 通过**：首帧即真实高度，无 320 段 |
| 19:40:06 / 19:40:10 / 19:40:15 | 三次重开 | 各一条 `h=640` | **S3 窗口层通过** |

**逐帧几何取证**（CGWindowList 探针，25ms 采样，无需录屏权限）：19:40 那三次打开期间面板窗口 `x=920 y=33 w=400 h=680` **全程恒定**（= 内容 360×640 + 玻璃阴影边距 20×2），无高度/位置跳变。BOSS 目检回执「可以了」= S3 主观通过。

**工具口径修正（诚实记录两处小M 误判）**：
1. `log` 在 zsh 下被**内建命令**劫持（`zsh:log:3: too many arguments`），必须用 **`/usr/bin/log`**；此前「info 级不落盘故 log show 取不到」的判断**是错的**，真实原因是命令没跑到系统二进制。
2. 首版探针去重逻辑用 `dropFirst(6)` 截时间戳导致每帧重复打印，已改为只比较几何串 + 绝对时间戳 + CLOSED 标记（`panelwatch2/3`）。

**余项（待触发取证，非缺陷）**：S2 各页签**首次**打开各一次校正跳（按页签建记忆，设计明示）；S5 换语言 / S6 换屏 / S8 换配置 / S9 矮内容填满 待造场景核。

**S1 逐帧终证（2026-12-16 19:46，PID 19323 冷启动 + 记忆在位，BOSS 触发三次打开）**：10ms 采样探针（只记变化）捕获序列——

```
19:45:32.055 CLOSED
19:46:43.611 layer=25 x=920.0 y=33.0 w=400.0 h=680.0   ← 冷启动首开：一出现即终态
19:46:44.597 CLOSED
19:46:45.342 layer=25 x=920.0 y=33.0 w=400.0 h=680.0
19:46:46.283 CLOSED
19:46:47.442 layer=25 x=920.0 y=33.0 w=400.0 h=680.0
19:46:48.427 CLOSED
```

三次打开窗口几何**零变化**（无中间态高度/位置）；同期日志首开 `openPopover 19:46:42.915 → panel size applied h=640 @42.977`（**+62ms、单条、无 320 段**）。**S1 通过（逐帧 + 日志双证）**，S3 窗口层通过。

**附带观察（另案，不属本设计范围）**：点击到窗口出现在 on-screen 列表约 700ms（19:46:42.915 → 43.611），属冷构建渲染成本（每次打开销毁视图树，即原优化①的靶子）；若 BOSS 在意打开速度，那是另一条链，须另案评估。

**结论**：路线 A 在「有记忆」路径上**已达成治本**（首帧即真实高度、窗口层零跳变，日志 + 逐帧几何双证）；「无记忆首次」的一次跳为设计明示残留，若要消除须重议 B（隐形闸门）或 C（视图树常驻），二者 BOSS 先前已否。