# ClashBarX 设计稿：弹层（sheet）底色与主面板统一

> 状态：**评审环闭合（Important 5＋Minor 10 全部处置，见 §11），待 BOSS 确认决策点（§10）后可派工**。
> 代码基准：`integration a379738e`（行号以此为准，路径相对 `Sources/ClashBar/`）。
> BOSS 2027-01-02 真机目检反馈：「锁定AI出口地区的背景色怎么是白色的呀？感觉跟主体颜色没对应啊」；同日拍板方案 A：五个弹层统一改成与主面板一致的底色——macOS 26 及以上用玻璃底色，更早系统用半透明材质，圆角与描边沿用主面板的做法；做成公共修饰符，以后新增弹层自动沿用。
> 本文只写最终形态、约束与具体事实。凡标注「待真机确认」的渲染行为，均无法在不启动应用的前提下于本机证实，须在真机目检（§8.3）中逐项勾销；每项都配有退路（§2）。

## 0. 范围与基准

### 0.1 范围

- **纳入**：仓库现有全部 5 个 `.sheet` 弹层（全仓检索 `\.sheet(` 仅此 5 处，`Sources/` 下无其他）。
- **不纳入**（均为系统绘制，不是 SwiftUI `.sheet`，无法也不需要施加本稿的表面）：链路图弹层内的两处 `.alert`（`RegionLockLinkGraphView.swift:54–89`）；`ProcessPanel.swift:68、75、85` 的三处 `.confirmationDialog`；`AppViewModel+Alerts.swift:15–32` 的 `NSAlert.runModal`；`AppViewModel+LocalConfig.swift:122` 的 `NSOpenPanel` 与 `ProcessPicker.swift:87`、`ProcessEditor.swift:184` 的两处 `.fileImporter`（系统文件面板）。订阅合并编辑器是带标题栏的独立窗口（`SubscriptionMergeEditorView.swift:109–122`，经 `SubscriptionMergeEditorWindowController.shared.show` 打开，见 `AppViewModel+SubscriptionMerge.swift:67–69`），不是 sheet，是否对齐见决策点 D3。
- **不改**：弹层的尺寸逻辑、内容布局、文案、业务流程；主面板的高度上报与布局记忆。

### 0.2 代码基线（实读核实）

| 事实 | 依据 |
|---|---|
| 主面板在 macOS 26+ 的玻璃来自**窗口层**的 AppKit `NSGlassEffectView`（圆角 `T.panelCornerRadius`＝14，`.regular` 风格），SwiftUI 侧 `rootPanelSurface` 在 26+ 直接返回 `self`；更早系统用 `AppMaterialSurface` 画 `.regularMaterial` 填充＋`nativeSeparator` 描边（线宽 `T.stroke`＝0.65） | `PanelGlassContainer.swift:33–57`；`AppMaterialStyle.swift:8–41`；`MenuBarRootView.swift:137` |
| `panelSurface` 的 26 分支（SwiftUI `glassEffect`）**在运行时没有调用者**：唯一调用点是 `rootPanelSurface:39` 的旧系统分支。仓内经真机验证的玻璃路径只有 AppKit 包装这一条 | 全仓检索 `.panelSurface(` |
| 主面板窗口：`isOpaque = false`、`backgroundColor = .clear`、无边框、`level = .statusBar`；26+ 关闭系统阴影，由玻璃在 20pt 透明边距内自绘阴影 | `StatusItemController.swift:387–400`；`PanelGlassContainer.swift:3–16` |
| 侧挂弹出菜单（面板内的次级表面）先例：独立透明 `NSPanel` ＋ `PanelGlassContainerController.wrapping` 玻璃包装，内容侧用 `rootPanelSurface` | `AttachedPopoverMenu.swift:392–410`、`:124` |
| 五个弹层均为标准 `.sheet`，内容视图未指定任何窗口级底色 | `MenuBarRootView.swift:191–196`；`SystemTabView+RegionLock.swift:53–55`；`ExitRegionSectionView.swift:31–33`；`MenuBarHeaderView.swift:107–118` |
| 远程机器管理弹层自带一层**不透明的全幅底色** `.background(nativeControlFill)`，`nativeControlFill`＝`Color(nsColor: .windowBackgroundColor)`（不透明） | `RemoteMachineManagerView.swift:94`；`MenuBarCommonViews.swift:427–429` |
| 五个弹层的宽度均由内容显式给定：启用确认／改锁确认／隐私说明 340，链路图 420，远程机器管理 `T.panelWidth`×500 | `SystemTabView+RegionLock.swift:658、786`；`ExitRegionSectionView.swift:367`；`RegionLockLinkGraphView.swift:53`；`RemoteMachineManagerView.swift:95` |
| 主面板高度上报只挂在主面板的三段与 tab 内容上；弹层修饰符挂在呈现视图上，不参与上报 | `MenuBarRootView.swift:101–124`；`HeightReportingModifier.swift:3–16`；`PopoverLayoutModel.swift` |
| 主面板上已有「不透明卡片落在玻璃上」和「原生圆角输入框落在玻璃上」的先例 | `SystemTabView.swift:205`（带阴影的提示卡，`nativeControlFill`）、`OverrideTabView.swift:127`（编辑器底）；`MenuBarCommonViews.swift:691`（`FilterTextField` 的 `.roundedBorder`） |

### 0.3 API 可用性核实（`swiftc -typecheck`，SDK 27.3，目标 `arm64-apple-macosx13.0`）

| API | 结果 | 对设计的约束 |
|---|---|---|
| `.presentationBackground(_:)`（ShapeStyle 与 View 两种重载） | **macOS 13.3+**，13.0 报错 | 13.0–13.2 需 `#available(macOS 13.3, *)` 分支 |
| `.presentationCornerRadius(_:)` | **macOS 13.3+** | 同上 |
| `.glassEffect(.regular, in: shape)` | macOS 26+，受 `#available(macOS 26.0, *)` 守卫时在 13 目标下通过 | 沿用 `panelSurface` 的守卫写法 |
| `.containerBackground(.clear, for: .presentation)` | **macOS 不存在** `.presentation` 放置位 | 不可用 |
| `.presentationSizing(.fitted)` | macOS 15+ | 本稿不使用，不改尺寸 |
| `NSGlassEffectView`（`cornerRadius`／`style`／`tintColor`／`contentView`）、`NSGlassEffectContainerView` | macOS 26+ | 退路 B1／B2 的 AppKit 路径可用 |
| `NSWindow.cornerRadius`／`NSWindow.cornerCurve`／`NSView.cornerCurve` | **不存在**（AppKit 头文件无 `cornerCurve`，仅 `CALayer.cornerCurve`） | 窗口圆角无公开 API 可直接设置，只能靠 `presentationCornerRadius`（13.3+）或接受系统默认裁切 |
| `NSWindow.isOpaque`／`backgroundColor`／`hasShadow`／`isSheet`／`sheetParent`、`NSView.viewDidMoveToWindow` | macOS 13 | 窗口透明化配置器的 API 在全部支持系统可用；其在 13.0–13.2 的透明化有效性另见 T10 |
| `.buttonStyle(.glass)`／`.glassProminent` | macOS 26+ | 本稿不使用，按钮样式不换 |

### 0.4 能力—入口—操作路径—前置条件对照表

| 弹层 | 入口 | 操作路径 | 前置条件 |
|---|---|---|---|
| 锁定启用确认 `RegionLockEnableConsentView` | 系统页「AI 出口」区「启用地区锁定」开关；代理页地区锁定徽章的一键开启 | 开关置开 → `requestRegionLockEnable()` → `isRegionLockEnableSheetVisible = true` | 非远程目标（远程态开关禁用） |
| 改锁确认 `RegionLockChangeConfirmView` | 系统页「锁定地区」下拉、期望国家行提交；代理页地区锁定区的改锁入口；节点提供者视图的改锁入口 | 选择新地区或提交国家 → `requestRegionLockChange(...)` → `regionLockChangeRequest` 非空 | 地区锁定已启用、非远程目标 |
| 链路图 `RegionLockLinkGraphView` | 系统页锁定状态区「链路图」按钮；代理页地区锁定区的链路图按钮 | 点击 → `presentRegionLockLinkGraph()` → `isRegionLockLinkGraphSheetVisible = true` | 地区锁定已启用、非远程目标 |
| 出口检测隐私说明 `ExitRegionPrivacyConsentView` | 网络页「出口与 AI 地区」区「一键检测」 | 首次检测 → 未确认隐私 → `isExitRegionPrivacySheetVisible = true`；确认后开始检测并记住确认 | 非远程目标、尚未确认过隐私 |
| 远程机器管理 `RemoteMachineManagerView` | 面板头部连接控件的弹出菜单「管理」项 | 点击 → `showRemoteMachineManager = true` | 无（机器切换进行中入口禁用） |

依据：`SystemTabView+RegionLock.swift:102、153、372、486`；`ProxyTabView+RegionLock.swift:105、153、164`；`ProxyProvidersAndGroupsView.swift:436`；`AppViewModel+RegionLockSettings.swift:160`；`AppViewModel+RegionLockLinkGraph.swift:479`；`AppViewModel+ExitRegion.swift:79–83`；`MenuBarHeaderView.swift:212–221`。五个弹层都不需要特权，本次改动不涉及权限。

## 1. 技术方案

### 1.1 目标形态

| 系统 | 弹层表面 | 圆角 | 描边 |
|---|---|---|---|
| macOS 26+ | Liquid Glass（`.regular`），透过弹层能看到其后方的面板与桌面 | `SheetSurfacePolicy.defaultCornerRadius`（＝`T.panelCornerRadius`，14，连续曲率） | 不另加描边，由玻璃自身的边缘高光界定（与主面板 `rootPanelSurface` 在 26+ 的做法一致） |
| macOS 13–25 | `.regularMaterial` 半透明材质 | 同上 | `nativeSeparator`，线宽 `SheetSurfacePolicy.strokeWidth`（＝`T.stroke`，0.65），与 `AppMaterialSurface` 一致 |

### 1.2 公共修饰符 `sheetSurface`

- 位置：`Core/UI/AppMaterialStyle.swift`，与 `rootPanelSurface`／`panelSurface` 并列；签名 `func sheetSurface(cornerRadius: CGFloat = SheetSurfacePolicy.defaultCornerRadius, stroke: Color) -> some View`。
- 默认圆角与描边线宽是命名常量，修饰符与测试共用：`SheetSurfacePolicy.defaultCornerRadius`（＝`MenuBarLayoutTokens.panelCornerRadius`，14）、`SheetSurfacePolicy.strokeWidth`（＝`MenuBarLayoutTokens.stroke`，0.65）。
- 行为（`@ViewBuilder`）：三个分支都先在内容背后挂一个零尺寸的窗口透明化配置器（§1.3），再按系统施加下面的完整链。记 `shape`＝`RoundedRectangle(cornerRadius:style:.continuous)`。

| 系统 | 修饰符链（自内向外） |
|---|---|
| macOS 26+ | 窗口透明化配置器 → `.presentationBackground(.clear)` → `.presentationCornerRadius(defaultCornerRadius)` → `.glassEffect(.regular, in: shape)` |
| macOS 13.3–25 | 窗口透明化配置器 → `.presentationBackground(.clear)` → `.presentationCornerRadius(defaultCornerRadius)` → `.background(shape.fill(.regularMaterial))` → `.overlay(shape.strokeBorder(stroke, lineWidth: strokeWidth))`（填充与描边参数与 `AppMaterialSurface` 一致） |
| macOS 13.0–13.2 | 窗口透明化配置器 → `.background(shape.fill(.regularMaterial))` → `.overlay(shape.strokeBorder(stroke, lineWidth: strokeWidth))`（无 13.3+ 的呈现 API） |

- 两个呈现修饰符在 26+ 分支同样施加（它们在 13.3+ 全系统可用）：`presentationBackground(.clear)` 清掉 SwiftUI 在窗口内自绘的呈现背景，`presentationCornerRadius` 请求系统把弹层窗口圆角设为与 `shape` 相同的值。它们在 26+ 上是否必要、是否会与玻璃叠加异常，分别由 T3／T4 真机确认（§1.5）。
- 修饰符只改变内容背后的绘制，不包额外 padding、不改变内容的理想尺寸（§5）。
- 玻璃／材质的选择由 `SheetSurfacePolicy.resolve(for: OperatingSystemVersion) -> SheetSurfaceStyle`（`.glass`／`.material`）单一函数决定，修饰符只消费其结果，便于退路（§2）与单测。

### 1.3 弹层窗口透明化

- 系统为 SwiftUI `.sheet` 创建的是独立的不透明 `NSWindow`（附加在主面板窗口上的 sheet），底色为窗口背景色——已由 BOSS 2027-01-02 真机截图确认（macOS 27.3，不透明白色实底）。玻璃与材质都需要窗口本身透明才能透出后方内容，因此必须把弹层窗口设为非不透明。
- 做法：`SheetWindowConfigurator: NSViewRepresentable`（新文件 `Core/UI/SheetWindowConfigurator.swift`），其 `makeNSView` 返回一个 `NSView` 子类，在 `viewDidMoveToWindow` 与 `updateNSView` 两处对 `self.window` 执行 `isOpaque = false`、`backgroundColor = .clear`，幂等。只作用于弹层自己的窗口（视图所在窗口），不触碰主面板窗口。配置器的 API 在 macOS 13.0 即可用；SwiftUI 在 13.0–13.2 是否尊重该设置属未确认行为（T10）。
- 配置器之外，§1.2 的两个呈现修饰符负责窗口内的呈现背景与窗口圆角；三者的分工与各分支的施加范围以 §1.2 的表为准。
- 窗口阴影保持系统默认（弹层的系统阴影）；不引入主面板那套 20pt 透明边距（那是无边框面板的玻璃自绘阴影所需，弹层有系统阴影）。

### 1.4 弹层作为主面板子窗口时的玻璃渲染

- 玻璃按窗口取样：弹层玻璃取样的是弹层窗口后方的内容（主面板玻璃与桌面），与主面板自身的玻璃层无关；主面板是无边框 `.statusBar` 级面板不影响弹层内玻璃的渲染路径。
- 外观继承：sheet 窗口跟随父窗口的 `effectiveAppearance`，深浅色切换时弹层与主面板同步（本机无法证实，由 §8.3 深浅色各一遍目检核对，并入 T7）。
- 弹层内的侧挂弹出菜单（`AttachedPopoverMenu`，启用确认弹层里的两个下拉行）以弹层窗口为宿主定位，它们本身已是独立的透明玻璃面板，不受本次改动影响。

### 1.5 待真机确认清单

| 编号 | 待确认的渲染行为 | 判定口径 | 若不成立的退路 |
|---|---|---|---|
| T1 | 透明弹层窗口内的 `glassEffect` 正常取样后方内容，而不是乳白／不透明 | 弹层后方的主面板与桌面透过弹层可见、呈玻璃质感即通过；乳白或不透明即失败 | §2 B1（容器变体）→ §2 A（材质） |
| T2 | 玻璃自绘阴影在窗口边缘不被裁成暗色方角；系统弹层阴影足够界定边界 | 四角无暗色块、弹层边界由系统阴影清晰界定即通过 | §2 B1（必要时透明边距变体）→ §2 A |
| T3 | 26+ 上 `presentationCornerRadius` 与 `glassEffect` 的形状叠加后圆角正常 | 四角为单一圆角、无系统裁切与玻璃形状错位形成的双层圆角或露边即通过；出现错位则去掉 `presentationCornerRadius` 由玻璃形状单独决定，出现透明缺口则核对两者半径一致 | 调整 26+ 分支的圆角来源，不阻塞 |
| T4 | 26+ 上 `presentationBackground(.clear)` 是否必要、是否与玻璃叠加异常 | 实施者开发期自检项，不进 BOSS 目检表：呈现背景未清（乳白）即该修饰符必要、保留；临时去掉后弹层仍透明且无异常即可删；出现叠加异常（双重底色、边缘色带）即保留 `.clear` 并记录 | 配置器已覆盖窗口层，呈现层由本项决定保留或删除 |
| T5 | `.borderedProminent` 突出按钮在玻璃弹层上的系统样式可接受 | 按钮清晰可辨、与玻璃底不冲突即通过 | 决策点 D1 |
| T6 | 远程机器编辑表单的 `.roundedBorder` 输入框在深色玻璃上不闪白 | 深色下打开编辑表单无白色闪帧即通过 | §3 表：改用 `appTextField()` |
| T7 | 浅色玻璃上正文与状态色对比度足够；外观随主面板切换；「增强对比度」「降低透明度」辅助功能下的表现；D2 采纳后远程机器管理行底色的悬停可辨性 | 深浅两色下正文、次级文字、状态色均可读；切换外观弹层同步；两项辅助功能各开一次无不可读；静止行与悬停行一眼可分即通过 | §2 A（材质）；悬停不可辨则加强静止与悬停两档填充的差距 |
| T8 | 弹层内侧挂弹出菜单在透明 sheet 上的定位与外观不变 | 启用确认弹层的两个下拉菜单贴锚点弹出、外观与主面板内一致即通过 | 不变更；若异常，宿主窗口取 `window.sheetParent ?? window` |
| T11 | B1 内层宿主视图内的侧挂弹出菜单锚点定位（启用／改锁确认的国家选择器下拉行） | 下拉菜单贴锚点弹出、位置与 B1 启用前一致即通过 | 目检；失败则核 `AttachedPopoverMenu` 的窗口查找在内层宿主下的落点 |
| T12 | 弹层窗口的系统背板确被清除且内容未被误隐藏（`disableSystemBackdrop` 的叶子／承载分类依赖运行时层级，静态无法验证） | 弹层呈玻璃质感且内容完整可见即通过；若内容消失或仍不透明，用 Xcode View Debugger 抓取弹层窗口视图层级截图交协调席 | 目检；失败按截图调整分类判定 |
| T9 | macOS 13–25 材质路径的实机观感 | 与主面板在 13–25 的材质面板同源同参数、观感一致即通过；白色实底或后方内容不可见判失败 → 按 §2「按系统分支」映射或退回不透明 | §2「按系统分支」 |
| T10 | macOS 13.0–13.2（无呈现 API）仅靠窗口透明化配置器能否让弹层透明 | 弹层后方内容可见即通过；白底即失败 → 该区间退回 D4 方案②（保持系统默认不透明底） | D4 方案② |

## 2. 退路

| 档 | 触发条件 | 做法 | 改动量 | 退回后观感 |
|---|---|---|---|---|
| **A（最终退路）材质** | 玻璃在弹层内发黑、不透明、边缘异常或文字对比度不足，且 B 档无效 | `SheetSurfacePolicy.forceMaterial = true`：全部系统走 `.regularMaterial` ＋ `nativeSeparator` 描边（即 13.3–25 的现有分支），窗口透明化配置器保留 | 一行开关＋一条单测断言更新 | 与主面板在 macOS 13–25 的材质面板同源同参数，浅色为半透明浅灰、深色为半透明深灰；在 26+ 上与玻璃主面板并排时材质比玻璃略「实」，但不再是白色实底，仍明显优于现状 |
| **B1（玻璃内保，容器变体）** | 玻璃可用但有 T1／T2 类瑕疵 | 26 分支改为用 `SheetGlassContainer: NSViewRepresentable` 承载内容：创建 `NSGlassEffectView`（`cornerRadius`＝`defaultCornerRadius`，`.regular`），把它的 `contentView` 设为 `NSHostingView(rootView: 内容)`——与主面板 `PanelGlassContainerController.swift:45–57` 同一容器结构（宿主视图作为 `glass.contentView`）。SwiftUI 内容经内层 `NSHostingView` 嵌入时，环境对象与 `dismiss` 不会自动跨宿主传递，须由 `sheetSurface` 的转发层显式再注入：五个弹层的实际依赖面只有 `appViewModel`，`RemoteMachineManagerView` 另需 `dismiss`——`dismiss` 经自定义环境键 `sheetDismissProxy` 转发；系统 `\.dismiss` 为只读键不可注入（2027-01-02 实施期实证，SDK 27.3：`EnvironmentValues.dismiss` 仅 getter、`DismissAction` 无公开构造器），B1 转发层注入 `SheetDismissProxy(dismiss: { dismiss() })` 捕获外层 sheet 的真实 DismissAction（键值为包装闭包的结构体，`@Entry` 对裸闭包类型会告警），内容三处使用点改走「proxy ?? 系统 dismiss」的有效 dismiss，`RemoteMachineRowView` 的 `dismiss` 参数由 `DismissAction` 改为 `() -> Void` 闭包；非 B1 路径 proxy 为 nil、行为与现状一致；尺寸经 `sizeThatFits` 取内层宿主视图的 `fittingSize` 回传，保持弹层尺寸不变。若阴影仍被裁，再按 `PanelGlassContainerController.shadowMargin`（20）给内容加透明边距并关闭窗口阴影 | 新文件约 55 行＋转发层约 25 行＋分支替换约 5 行，共约 85 行；五个挂点不动 | 与主面板完全同一路径（容器结构） |
| **B2（玻璃内保，背景变体）** | B1 不便启用且仍要保玻璃 | `.background { NSGlassEffectView() }`（不设 `contentView`，圆角同上）作为内容背后的玻璃层，SwiftUI 内容仍由系统 `.sheet` 直接承载，无需转发环境 | 约 10–15 行；五个挂点不动 | 预期与主面板观感一致，但这是仓内未运行过的新形态，启用前须先真机确认玻璃取样（T1）与阴影（T2） |
| **按系统分支** | 仅某个系统大版本异常 | 在 `SheetSurfacePolicy.resolve` 内把该版本映射为 `.material` | 一行＋单测 | 同 A |

- 开关是代码级常量，不做成用户可见设置：它是开发期的退路，不是产品能力；用户换语言、换配置都不应触发。
- 退路 A、B1、B2 都只改 `sheetSurface` 内部，五个挂点与 `appSheet` 包装不需要变化；B1／B2 不预先实现，触发时再启用。
- B1 启用前须真机确认其自身引入的变化：内层宿主视图内的 `.alert` 呈现（链路图两处）、`@FocusState`（编辑表单名称栏，`RemoteMachineManagerView.swift:334`）、`dismiss` 转发生效（父视图 `:125` 转发、子视图 `:154` 调用）、五个弹层尺寸经 `sizeThatFits` 保持不变。

## 3. 弹层内控件与文字适配

逐一结论（依据见 §0.2 与下行引用）：

| 元素 | 现状 | 结论 | 依据 |
|---|---|---|---|
| 正文与标题色 | `nativePrimaryLabel`（`labelColor`）、`nativeSecondaryLabel`、`nativeTertiaryLabel` | **不改**。全部是系统语义色，在玻璃与材质上由系统保证可读；主面板同一套颜色已运行于玻璃上 | `MenuBarCommonViews.swift:399–421` |
| 状态色 | `nativePositive`／`nativeWarning`／`nativeCritical`，不透明度 `T.Opacity.solid` | **不改**。语义色，随外观变化 | `MenuBarCommonViews.swift:358–370`；`RegionLockLinkGraphView.swift:471–502` |
| 分组分隔卡（链路图） | `groupedSection()`：`Color.primary` 4.5% 填充＋发丝描边 | **不改**。半透明中性填充，正是为玻璃面板设计 | `MenuBarButtonStyles.swift:13–38、315–332` |
| 输入框（启用确认／改锁确认的期望国家行） | `appTextField()` 自绘，`NeutralFill.track` 底 | **不改**。该控件的文档注释写明其存在原因就是 AppKit 圆角输入框在玻璃面板上会闪白 | `MenuBarButtonStyles.swift:385–412`；`SettingsRows.swift:128–150` |
| 输入框（远程机器编辑表单：名称／主机／端口／密钥） | 原生 `.textFieldStyle(.roundedBorder)`＋`.controlSize(.large)`，含 `SecureField` | **先不改，待真机确认 T6**。主面板 `FilterTextField` 同样是原生圆角输入框落在玻璃上，已有先例；若深色下闪白，三处改用 `appTextField()`（它作用于任意 View，`SecureField` 同样适用） | `RemoteMachineManagerView.swift:409–440`；`MenuBarCommonViews.swift:691` |
| 下拉行（`SettingsMenuRow` → `AttachedPopoverMenu`） | `PanelButtonStyle` 圆角矩形（7pt）中性填充＋发丝描边（胶囊形态是下行 `ChipMenu`，不在此行） | **不改** | `SettingsRows.swift:82–99`；`MenuBarButtonStyles.swift:268–303` |
| 普通按钮 | `appBorderedButtonStyle()` → `PanelButtonStyle`（中性填充＋发丝描边） | **不改**。注释写明原生 `.bordered` 在深色玻璃面板上会呈亮灰色块，故本仓主面板一律用中性样式；弹层沿用同一结论 | `AppMaterialStyle.swift:60–69`；`MenuBarButtonStyles.swift:268–303` |
| 突出按钮（远程机器管理：「添加」「保存」） | `.borderedProminent`，系统强调色，`.controlSize(.large)`；全仓仅此两处使用（实测：`prominent: true` 的调用点只有这两行，`.borderedProminent` 本身只出现在 `appBorderedButtonStyle` 的定义内） | **不改**。依据是 BOSS 2026-12-27 真机目检定下的约定（主面板不出现蓝色按钮块，系统蓝突出按钮只允许用于 sheet 管理窗；该约定此前未落字于仓库设计稿，出处由协调席转达），这正是它唯一的允许位置；在 26+ 上系统会给它配套样式（待真机确认 T5）。是否改用中性样式见 D1 | `RemoteMachineManagerView.swift:141、390`；`AppMaterialStyle.swift:63` |
| 胶囊菜单（链路图「改锁」`ChipMenu`） | 中性胶囊 | **不改** | `MenuBarButtonStyles.swift:336–383`；`RegionLockLinkGraphView.swift:378` |
| 隐私说明的域名框 | `nativeControlFill`（不透明 `windowBackgroundColor`）圆角框 | **不改**。主面板上已有同色的不透明提示卡（`SystemTabView.swift:205`）与编辑器底，是本仓「玻璃上的纸卡」既有形态 | `ExitRegionSectionView.swift:340–343` |
| 远程机器管理的全幅底色 | `.background(nativeControlFill)` 不透明 | **必须删除**，换成 `sheetSurface`。它覆盖整个弹层，不删则玻璃／材质永远不可见 | `RemoteMachineManagerView.swift:94` |
| 远程机器管理的行底色 | `nativeRowFill`：静止＝不透明 `windowBackgroundColor`，悬停＝半透明中性填充，激活＝强调色 10% | **需改**（D2）。底色透明后，静止行会变成不透明色块、悬停反而变透明，悬停反馈倒置。改为静止＝`NeutralFill.card`＋发丝描边（与分组卡一致），悬停／激活保持现状 | `MenuBarCommonViews.swift:473–481`；`RemoteMachineManagerView.swift:181、278` |
| 开关（HTTPS `Toggle`）、进度指示、`.plain`／`.borderless` 按钮、滚动区 | 系统控件 | **不改**。`ScrollView` 在 macOS 上不绘制背景 | `RemoteMachineManagerView.swift:377、312、185、304` |

先例核对：出口检测隐私说明弹层 `ExitRegionPrivacyConsentView` 使用的是「语义色文字＋`appBorderedButtonStyle()` 中性按钮＋`nativeControlFill` 域名框」，没有分隔线与输入框——与本表结论一致，改底色后该弹层无需调整任何控件。

远程机器管理弹层核查：该弹层没有独立的错误提示区或空态文案，列表为空时只显示 `localMachineRow`（`RemoteMachineManagerView.swift:103–146`），行的静止／悬停／激活底色全部由 D2 覆盖；表单校验失败只是禁用「保存」按钮（`:336–340、392`），没有提示色元素需要适配。

## 4. 统一接入方式

### 4.1 两个公共件

1. `sheetSurface(cornerRadius:stroke:)`：表面本身（§1.2），唯一的表面定义处。
2. `appSheet(isPresented:onDismiss:content:)` 与 `appSheet(item:onDismiss:content:)`：对 `.sheet` 的薄包装，内部为 `.sheet(...) { content().sheetSurface(stroke: nativeSeparator) }`。新弹层改用 `appSheet` 即自动沿用统一底色，不必记得加修饰符。

### 4.2 五个挂点的改法

| 挂点 | 现状 | 改法 |
|---|---|---|
| `MenuBarRootView.swift:191` | `.sheet(isPresented: self.$appViewModel.isRegionLockEnableSheetVisible) { RegionLockEnableConsentView() }` | `.sheet` → `.appSheet`，其余不变 |
| `MenuBarRootView.swift:194` | `.sheet(item: self.$appViewModel.regionLockChangeRequest) { ... }` | 同上（`item` 重载） |
| `SystemTabView+RegionLock.swift:53` | `.sheet(isPresented: self.$appViewModel.isRegionLockLinkGraphSheetVisible) { ... }` | 同上 |
| `ExitRegionSectionView.swift:31` | `.sheet(isPresented: self.$appViewModel.isExitRegionPrivacySheetVisible) { ... }` | 同上 |
| `MenuBarHeaderView.swift:107` | `.sheet(isPresented: self.$showRemoteMachineManager) { ... }` | 同上 |

`appSheet` 只替换呈现修饰符，`Binding`、`onDismiss`、环境对象传递、弹层随呈现视图存活的语义都由底层 `.sheet` 保持不变。内容视图文件里：`RemoteMachineManagerView.swift:94` 的 `.background(self.nativeControlFill)` 删除（D2 采纳时同步改行底色）；其余四个内容视图不加任何修饰（`sheetSurface` 由 `appSheet` 统一施加于内容外侧，位于内容自带的 `.padding`／`.frame` 之外，因此 340／420 的宽度仍是内容宽度，表面贴合窗口）。

### 4.3 防漏闸门

单测 `SheetSurfaceTests` 扫描 `Sources/ClashBar` 全目录下的所有 `.swift`（先剥离行注释与字符串字面量，再匹配 `.sheet(`），排除唯一定义包装的文件 `Sources/ClashBar/Core/UI/AppMaterialStyle.swift`，断言其余文件不再出现裸 `.sheet(`——新增弹层若绕过 `appSheet` 直接写 `.sheet(`，测试失败并提示改用 `appSheet`。这是「以后新增弹层自动沿用」的机制保障（能力—入口—操作路径对照见 §0.4，本条为新增入口的规定路径）。

边界声明：统一表面只覆盖 `.sheet` 这一条呈现路径。`.popover`、`NSPanel`、独立 `NSWindow` 等其它呈现方式不经 `appSheet`，须显式使用 `rootPanelSurface`／`panelSurface`／`sheetSurface`（仓内现有的 `NSPanel` 表面——主面板与侧挂弹出菜单——已经是这样做的，见 §0.2）。

## 5. 布局与尺寸

结论：改动不影响各弹层的尺寸逻辑，也不影响主面板的高度上报。

- `sheetSurface` 的三个绘制件（玻璃／材质填充在 `background`、描边在 `overlay`、窗口透明化配置器在 `background`）都不参与内容布局；`presentationBackground`／`presentationCornerRadius` 只改呈现容器的外观。
- 弹层窗口尺寸仍由内容理想尺寸决定：启用确认／改锁确认／隐私说明 340 宽，链路图 420 宽，远程机器管理 `T.panelWidth`×500。
- 主面板侧：`reportHeight` 只挂在头部、模式与页签区、页脚与 tab 内容上（`MenuBarRootView.swift:107、111、122、227`），`.sheet`／`appSheet` 挂在这些视图的修饰链末端，不改变它们的尺寸；`PopoverLayoutModel` 的请求高度、钳制与记忆逻辑没有被触碰。
- 退路 B1 若触发透明边距变体，弹层窗口会比内容各大 40pt（两侧各 20）——该变体启用时须在 §8.3 目检表中记录并复测五弹层尺寸；退路 B1 的容器变体本身经 `sizeThatFits` 回传内层尺寸，目标是五弹层尺寸不变，启用时同样复测。

需核对的点：

1. 五个弹层打开与关闭前后，主面板高度（`resolvedPanelHeight`）不变、无抖动。
2. 五个弹层的窗口尺寸与改前一致（宽度与内容高度逐个比对）。
3. 远程机器管理弹层的 500 高与列表／编辑表单切换动画不变。
4. 链路图节点区限高（`heightCap` 320）与内部滚动不变。

## 6. 深浅色模式

| 外观 | macOS 26+ 玻璃 | macOS 13–25 材质 |
|---|---|---|
| 浅色 | 明亮的半透明玻璃，透出后方面板与桌面的浅色调；正文黑色、次级文字深灰 | 半透明浅灰；正文黑色 |
| 深色 | 深色半透明玻璃；正文白色、次级文字浅灰 | 半透明深灰；正文白色 |

对比度保障方式：

- 全部文字与状态色使用系统语义色（`labelColor`／`secondaryLabelColor`／`tertiaryLabelColor`／`systemGreen`／`systemOrange`／`systemRed`），不写死颜色；外观切换由系统驱动，弹层随父窗口外观同步（§1.4）。
- 中性填充全部是 `Color.primary` 的固定不透明度（`NeutralFill`），在两种外观下自动取黑或白，并在「增强对比度」开启时使用更强的一档（`MenuBarButtonStyles.swift:13–38`）。
- 「降低透明度」开启时，材质与玻璃都由系统自动提高不透明度，不需要代码分支（待真机确认 T7 覆盖）。
- 玻璃在浅色下的正文对比度与 D2 采纳后的行悬停可辨性无法由代码保证，列入 T7；不达标则退路 A（材质）或拉开静止与悬停两档填充的差距。

## 7. 改动面与测试

### 7.1 改动面

| 文件 | 改动 | 约计行数 |
|---|---|---|
| `Core/UI/AppMaterialStyle.swift` | 新增 `sheetSurface`、`SheetSurfaceStyle`、`SheetSurfacePolicy`、`appSheet` 两个重载 | +70 |
| `Core/UI/SheetWindowConfigurator.swift`（新） | 弹层窗口透明化配置器 | +30 |
| `Views/MenuBar/Root/MenuBarRootView.swift` | 两处 `.sheet` → `.appSheet` | 2 |
| `Views/MenuBar/SystemTabView+RegionLock.swift` | 一处 `.sheet` → `.appSheet` | 1 |
| `Views/MenuBar/ExitRegionSectionView.swift` | 一处 `.sheet` → `.appSheet` | 1 |
| `Views/MenuBar/MenuBarHeaderView.swift` | 一处 `.sheet` → `.appSheet` | 1 |
| `Views/MenuBar/Root/RemoteMachineManagerView.swift` | 删除不透明全幅底色；D2 采纳时改两处行底色 | −1，+8 |
| `Tests/ClashBarTests/SheetSurfaceTests.swift`（新） | 见 7.2 | +90 |

无新增文案 key，不改本地化文件。

### 7.2 测试清单

纯逻辑与组件级（XCTest，不启动应用、不创建可见窗口）：

| 用例 | 断言 |
|---|---|
| `SheetSurfacePolicy.resolve` 版本映射 | 26.0 及以上任意版本 → `.glass`；25.x／15.x／13.3／13.0 → `.material`；`forceMaterial = true` 时 26.0 → `.material` |
| `SheetSurfacePolicy` 常量 | `defaultCornerRadius == MenuBarLayoutTokens.panelCornerRadius`；`strokeWidth == MenuBarLayoutTokens.stroke` |
| 窗口透明化配置器 | 新建 `NSWindow`（不显示），对其内容视图施加配置器的应用函数后：`isOpaque == false`、`backgroundColor == .clear`；重复施加结果不变；对已是透明设置的窗口无副作用 |
| 裸 `.sheet(` 防漏闸门 | 剥离行注释与字符串字面量后，`Sources/ClashBar` 全目录除 `Core/UI/AppMaterialStyle.swift` 外无 `.sheet(` 出现；用一段含 `.sheet(` 的注释与字符串字面量的样本验证剥离逻辑本身不会误报 |
| 回归 | 既有 `RegionLockSettingsUITests`、`PopoverLayoutMemoryTests`、`PanelAnchorPlacementTests` 全部保持通过（弹层开关状态机与主面板布局未改） |

只能真机目检的部分见 §8.3。

## 8. 验证计划

### 8.1 四步验证（Mac 侧，缺一不可）

1. `swiftformat --lint` 与 `swiftlint`（对照基线计数零恶化）。
2. `swift build`。
3. `swift test`（含 §7.2 新增用例）。
4. `make format` 后复查前两项。

### 8.2 入口覆盖

按 §0.4 的五个入口逐个触发，确认每个弹层都呈现统一底色（没有遗漏的第六个弹层：防漏闸门测试通过即证）。

### 8.3 BOSS 真机目检清单（深色、浅色外观各一遍）

| 序 | 弹层 | 触发 | 看什么 | 勾销的待确认项 |
|---|---|---|---|---|
| 1 | 锁定启用确认 | 系统页「AI 出口」区开启「启用地区锁定」 | 底色为玻璃、与主面板一致；两个下拉行的弹出菜单定位正常；取消与确认按钮样式 | T1、T2、T3、T8 |
| 2 | 改锁确认 | 系统页「锁定地区」改选另一地区 | 同上；期望国家输入框聚焦时描边与文字清晰 | T1、T3、T7 |
| 3 | 链路图 | 系统页锁定状态区「链路图」 | 底色；分组卡在玻璃上的层次；节点区滚动；「改锁」胶囊菜单与两个系统警告框 | T1、T2、T7 |
| 4 | 出口检测隐私说明 | 网络页「一键检测」（首次） | 底色；域名纸卡在玻璃上的观感；按钮样式 | T1、T3、T7 |
| 5 | 远程机器管理 | 头部连接控件 →「管理」 | 底色（原来的白色全幅底已消失）；行底色与悬停可辨性（D2）；「添加」「保存」突出按钮样式；编辑表单输入框在深色下不闪白；列表／编辑切换动画 | T1、T2、T5、T6、T7 |

每遍外观下同时核对：打开／关闭任一弹层后主面板高度不变；弹层尺寸与改前一致（§5 核对点 1–4）。辅助功能：「增强对比度」「降低透明度」各开一次复看弹层 1 与 5。

### 8.4 旧系统

macOS 13.3–25 的材质路径需在对应系统的机器上目检弹层 1 与 5 的深浅两色（T9，判定口径见 §1.5）；macOS 13.0–13.2 另需确认仅靠窗口透明化配置器的透明化有效性（T10）。无可用机器时在完工报告中如实标注「未验证」。

## 9. 风险

| 风险 | 可能性 | 影响 | 对策 |
|---|---|---|---|
| 玻璃在透明 sheet 内取样异常（乳白或不透明） | 中 | 五弹层仍是浅色实底，与现状相当 | T1 目检；退路 B1 → A |
| 玻璃自绘阴影被窗口边缘裁成暗角 | 中 | 弹层四角出现暗色块 | T2 目检；退路 B1（透明边距变体，尺寸 +40pt 需复测） |
| 26+ 上呈现修饰符与玻璃叠加异常（双层圆角、露边、双重底色） | 低 | 四角错位或底色不匀 | T3／T4 开发期自检；调整或去掉对应呈现修饰符 |
| 窗口圆角与 14pt 形状不一致（13.3–25） | 低 | 四角可见细小错位 | `presentationCornerRadius`；13.0–13.2 接受系统裁切 |
| macOS 13.0–13.2 仅靠配置器透明化无效 | 中 | 该区间弹层仍为白底材质叠加 | T10 他机确认；失败即该区间退回 D4 方案②（系统默认不透明底） |
| 浅色玻璃上文字对比度不足 | 低 | 可读性下降 | T7 目检；退路 A |
| 原生圆角输入框在深色玻璃上闪白 | 中 | 远程机器编辑表单首帧白闪 | T6 目检；改用 `appTextField()` |
| 弹层内侧挂弹出菜单宿主窗口变化 | 低 | 启用确认弹层的下拉定位偏移 | T8 目检；宿主回退到 `sheetParent` |
| 新增弹层绕过 `appSheet` | 低 | 再出现白色实底弹层 | 防漏闸门单测（§4.3） |
| 本机为 macOS 26+，旧系统路径无法本机验证 | 高 | 材质路径缺陷延迟暴露 | §8.4 他机目检；无机器则如实标注 |

## 10. 决策点

| 编号 | 决策点 | 选项 | 建议 |
|---|---|---|---|
| D1 | 弹层内突出按钮（系统强调色的 `.borderedProminent`，仅远程机器管理的「添加」「保存」）是否随底色统一改为主面板的中性按钮样式 | ① 保持系统突出按钮 ② 改为 `appBorderedButtonStyle()` 中性样式 | **①**。依据是 BOSS 2026-12-27 真机目检定下的约定：主面板不出现蓝色按钮块，系统蓝突出按钮只允许用于 sheet 管理窗——这正是它唯一的允许位置，全仓也仅此两处使用（实测见 §3）；管理窗的主动作需要一眼可辨，「会用」优先；且 26+ 上系统会为它配套玻璃样式。若真机上 T5 不可接受，再按 ② 调整 |
| D2 | 远程机器管理弹层的行底色（底色透明后静止行会变成不透明色块，悬停反而变透明） | ① 静止行改为半透明分组卡（`NeutralFill.card`＋发丝描边），悬停／激活不变 ② 保持现状（静止行不透明） | **①**。与链路图的分组卡同一形态，悬停反馈方向正确；②会在玻璃上留下三块白色实底并倒置悬停反馈 |
| D3 | 订阅合并编辑器（带标题栏的独立窗口，非 sheet）是否纳入本次底色统一 | ① 不纳入，保持标准文档窗口外观 ② 纳入：窗口透明化＋材质／玻璃底 | **①**。它是带标题栏的可缩放文档窗口，用户预期就是系统窗口外观；与「弹层与面板不对应」的问题不同源。若 BOSS 希望一并处理，另立件按本稿的 `SheetWindowConfigurator` 思路扩展 |
| D4 | macOS 13.0–13.2（无 `presentationBackground`／`presentationCornerRadius`）的处理 | ① 同样应用材质＋窗口透明化配置器，圆角接受系统默认裁切（描边角部可能被裁掉少许） ② 保持系统默认不透明底 | **①**。窗口透明化配置器的 API 在 13.0 可用，但该区间的透明化有效性未确认（SwiftUI 是否尊重 `window.backgroundColor` 属未确认行为，T10）；若 T10 通过，观感与 13.3+ 一致，差异仅在四角描边；若 T10 失败，该区间自动退回 ②，不需要二次决策。该版本区间很窄，先按 ① 实现并由 T10 的判定口径决定去留 |

> BOSS 2027-01-02 拍板：D1＝①保持系统突出按钮、D2＝①静止行半透明分组卡、D3＝①订阅合并编辑器不纳入、D4＝①13.0–13.2 同样处理（失败自动退回），均同建议；本稿定稿。

技术实现细节（自行定稿，不上抛）：修饰符命名 `sheetSurface`（与 `panelSurface` 同风格）、包装命名 `appSheet`、默认圆角与线宽为 `SheetSurfacePolicy` 的命名常量、退路开关为代码级常量而非用户设置、材质与描边参数复用 `AppMaterialSurface` 同款、不引入透明边距除非退路 B1 需要、退路 B1／B2 不预先实现。

## 11. 评审处置台账

| 编号 | 严重度 | 意见摘要 | 核实结论（代码证据） | 处置 | 状态 |
|---|---|---|---|---|---|
| I-1 | Important | §1.2 与 §1.3 对「26+ 分支是否加两个呈现修饰符」说法矛盾；裁定写死三分支完整链 | 成立：原 §1.2 的 26+ 分支不含呈现修饰符，原 §1.3 写「13.3+ 另加」，两处口径不一致；两 API 在 13.3+ 可用（§0.3 类型检查） | §1.2 改为三分支完整修饰符链表，26+ 同样施加两个呈现修饰符；§1.3 删除并集表述、只保留配置器；§1.5 T3／T4 补判定口径 | 已处置 |
| I-2 | Important | 退路 B 把未验证的背景变体写成已验证路径 | 成立：`PanelGlassContainer.swift:45–57` 验证的是容器变体（`glass.contentView = child.view`），`.background { NSGlassEffectView }` 在仓内无运行先例 | §2 拆为 B1 容器变体（补写 `NSHostingView` 嵌入 `contentView`、环境对象与 `dismiss` 转发、`sizeThatFits` 回传尺寸，改动量重估约 85 行）与 B2 背景变体（标注为未验证形态，启用前先真机确认）；「与主面板完全同一路径」只保留给 B1 | 已处置 |
| I-3 | Important | D4 把「API 可用」当成「透明化有效」 | 成立：13.0–13.2 无 `presentationBackground`，透明化只靠配置器；SwiftUI 在该区间是否尊重 `window.backgroundColor` 无法在不启动应用的前提下证实 | D4 理由改写；§1.5 新增 T10（判定口径：后方内容可见即通过，白底即退回 D4 方案②）；§9 补对策行；§8.4 补 T10 | 已处置 |
| I-4 | Important | 防漏闸门扫描范围与排除路径 | 成立：原文扫描 `Sources/ClashBar/Views`，而 `appSheet` 的定义文件在 `Core/UI/` 下、不在扫描范围内，排除项写法与路径均不对 | §4.3 改为扫描 `Sources/ClashBar` 全目录并排除 `Core/UI/AppMaterialStyle.swift`；补边界声明；§7.2 同步 | 已处置 |
| I-5 | Important | 「系统 sheet 窗口不透明」前提的表述 | 协调席补充事实：BOSS 的机器即本开发机（macOS 27.3），目检截图显示弹层为不透明白色实底 | §1.3 改为「已由 BOSS 2027-01-02 真机截图确认（macOS 27.3，不透明白色实底）」 | 已处置 |
| M-1 | Minor | §12 Windows 表述补 AboutWindow | 成立：`AboutWindow.axaml:8` 同用 `WindowBackgroundBrush` | §12 改为「四个对话框加 AboutWindow 均用同一 `WindowBackgroundBrush`」并补引用 | 已处置 |
| M-2 | Minor | §0.1「不纳入」补列系统绘制项 | 成立：`ProcessPanel.swift:68、75、85` 三处 `.confirmationDialog`、`AppViewModel+Alerts.swift:15–32` 的 `NSAlert.runModal`、`AppViewModel+LocalConfig.swift:122` 的 `NSOpenPanel`；同族检索另得 `ProcessPicker.swift:87`、`ProcessEditor.swift:184` 两处 `.fileImporter` | §0.1 补列全部五项 | 已处置 |
| M-3 | Minor | §3 下拉行形态应为圆角矩形 | 成立：`SettingsRows.swift:98` 对 `AttachedPopoverMenu` 施加 `appBorderedButtonStyle()`，落到 `PanelButtonStyle`（7pt 圆角矩形）；胶囊形态属 `ChipMenu` | §3 该行现状描述更正并补引用 | 已处置 |
| M-4 | Minor | T4 为实施者开发期自检项 | 采纳 | §1.5 T4 标注「不进 BOSS 目检表」；§8.3 本就未列 T4 | 已处置 |
| M-5 | Minor | T9 补判定口径 | 采纳 | §1.5 T9 补判定口径与失败去向 | 已处置 |
| M-6 | Minor | 默认圆角／线宽提为命名常量 | 成立：修饰符默认参数值无法在测试中直接断言 | §1.2 提为 `SheetSurfacePolicy.defaultCornerRadius`／`strokeWidth`；§7.2 两条断言改为断言常量 | 已处置 |
| M-7 | Minor | 防漏测试先剥离行注释与字符串字面量 | 采纳 | §4.3 与 §7.2 写明剥离步骤，并加一条验证剥离逻辑的样本断言 | 已处置 |
| M-8 | Minor | §3 补远程机器管理弹层核查结论 | 成立：无独立错误提示区，空态仅 `localMachineRow`（`RemoteMachineManagerView.swift:103–146`），表单校验失败只是禁用「保存」（`:336–340、392`） | §3 补一段核查结论 | 已处置 |
| M-9 | Minor | D2 采纳后的悬停可辨性并入 T7 | 采纳 | §1.5 T7、§8.3 第 5 行、§6 同步 | 已处置 |
| M-10 | Minor | D1 的规定出处 | 协调席补充：BOSS 2026-12-27 真机目检定下的约定；仓库各设计稿中无该约定的文字记录（全仓 `.md` 检索未见），按转达注明；「全仓仅两处使用」经实测成立（`prominent: true` 仅 `RemoteMachineManagerView.swift:141、390`） | §3 与 §10 D1 注明出处并保留实测 | 已处置 |
| B1-1 | Important | B1 的 dismiss 转发机制不可公开实现（实施期实证，2027-01-02） | 成立：SDK 27.3 中 `EnvironmentValues.dismiss` 仅 getter、`DismissAction` 无公开构造器，`swiftc -typecheck` 证实 `.environment(\.dismiss, ...)` 不可编译；内层 `NSHostingView` 是新的 SwiftUI 图根，系统 dismiss 默认空操作，不能押注未验证行为 | 协调席裁决（2027-01-02）按方案①：自定义环境键 `sheetDismissProxy`（Core/UI，默认 nil，键值为包装闭包的结构体）转发，B1 转发层注入 `SheetDismissProxy(dismiss: { dismiss() })`；`RemoteMachineManagerView` 三处使用点改走有效 dismiss（proxy ?? 系统），`RemoteMachineRowView` dismiss 参数改闭包；非 B1 路径行为不变；§2 B1 行同步回写 | 已处置 |

## 12. Windows 对等

不适用。Windows 端（Avalonia）的弹出面板外壳 `Border.fly-shell` 与各窗口——四个对话框（`RemoteMachineManagerWindow`、`MessageDialog`、`CoreSetupGuideWindow`、`SubscriptionMergeEditorWindow`）加 `AboutWindow`——均用同一个 `WindowBackgroundBrush`（浅 `#FFF3F3F3`／深 `#FF202020`），底色本就一致，不存在「弹层与主体不对应」的问题；Windows 端也没有地区锁定与出口检测类的弹层（仅有通用消息框与远程机器管理两个对话框）。Mica 质感在 Windows 设计稿中是可选增强项，不在本次范围。依据：`windows/src/ClashBarX/Themes/Theme.axaml:13、69`；`Themes/Controls.axaml:15–20、1483–1490`；`RemoteMachineManagerWindow.axaml:9`；`MessageDialog.axaml:7`；`AboutWindow.axaml:8`。
