# ClashBarX 设计稿：弹层（sheet）底色与主面板统一

> 状态：**初版，待 BOSS 确认决策点（§10）后进评审环**。
> 代码基准：`integration a379738e`（行号以此为准，路径相对 `Sources/ClashBar/`）。
> BOSS 2027-01-02 真机目检反馈：「锁定AI出口地区的背景色怎么是白色的呀？感觉跟主体颜色没对应啊」；同日拍板方案 A：五个弹层统一改成与主面板一致的底色——macOS 26 及以上用玻璃底色，更早系统用半透明材质，圆角与描边沿用主面板的做法；做成公共修饰符，以后新增弹层自动沿用。
> 本文只写最终形态、约束与具体事实。凡标注「待真机确认」的渲染行为，均无法在不启动应用的前提下于本机证实，须在真机目检（§8.3）中逐项勾销；每项都配有退路（§2）。

## 0. 范围与基准

### 0.1 范围

- **纳入**：仓库现有全部 5 个 `.sheet` 弹层（全仓检索 `\.sheet(` 仅此 5 处，`Sources/` 下无其他）。
- **不纳入**：`.alert` 系统警告框（链路图弹层内两处，`RegionLockLinkGraphView.swift:54–89`）由系统绘制，不改动；订阅合并编辑器是带标题栏的独立窗口（`SubscriptionMergeEditorView.swift:109–122`，经 `SubscriptionMergeEditorWindowController.shared.show` 打开，见 `AppViewModel+SubscriptionMerge.swift:67–69`），不是 sheet，是否对齐见决策点 D3。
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
| `NSGlassEffectView`（`cornerRadius`／`style`／`tintColor`／`contentView`）、`NSGlassEffectContainerView` | macOS 26+ | 退路 B 的 AppKit 路径可用 |
| `NSWindow.cornerRadius`／`NSWindow.cornerCurve`／`NSView.cornerCurve` | **不存在**（AppKit 头文件无 `cornerCurve`，仅 `CALayer.cornerCurve`） | 窗口圆角无公开 API 可直接设置，只能靠 `presentationCornerRadius`（13.3+）或接受系统默认裁切 |
| `NSWindow.isOpaque`／`backgroundColor`／`hasShadow`／`isSheet`／`sheetParent`、`NSView.viewDidMoveToWindow` | macOS 13 | 窗口透明化配置器在全部支持系统可用 |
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
| macOS 26+ | Liquid Glass（`.regular`），透过弹层能看到其后方的面板与桌面 | `T.panelCornerRadius`（14，连续曲率） | 不另加描边，由玻璃自身的边缘高光界定（与主面板 `rootPanelSurface` 在 26+ 的做法一致） |
| macOS 13–25 | `.regularMaterial` 半透明材质 | 同上 | `nativeSeparator`，线宽 `T.stroke`（0.65），与 `AppMaterialSurface` 一致 |

### 1.2 公共修饰符 `sheetSurface`

- 位置：`Core/UI/AppMaterialStyle.swift`，与 `rootPanelSurface`／`panelSurface` 并列；签名 `func sheetSurface(cornerRadius: CGFloat = MenuBarLayoutTokens.panelCornerRadius, stroke: Color) -> some View`。
- 行为（`@ViewBuilder`，按系统分支）：
  - 26+：`self.glassEffect(.regular, in: RoundedRectangle(cornerRadius:style:.continuous))`。
  - 13.3–25：`self.background(shape.fill(.regularMaterial)).overlay(shape.strokeBorder(stroke, lineWidth: T.stroke))`，并追加 `.presentationBackground(.clear)` 与 `.presentationCornerRadius(cornerRadius)`。
  - 13.0–13.2：同 13.3–25 的材质与描边，但不追加两个 13.3+ 的 API。
  - 三个分支都在内容背后挂一个零尺寸的窗口透明化配置器（§1.3）。
- 修饰符只改变内容背后的绘制，不包额外 padding、不改变内容的理想尺寸（§5）。
- 玻璃／材质的选择由 `SheetSurfacePolicy.resolve(for: OperatingSystemVersion) -> SheetSurfaceStyle`（`.glass`／`.material`）单一函数决定，修饰符只消费其结果，便于退路（§2）与单测。

### 1.3 弹层窗口透明化

- 系统为 SwiftUI `.sheet` 创建的是独立的不透明 `NSWindow`（附加在主面板窗口上的 sheet），底色为窗口背景色。玻璃与材质都需要窗口本身透明才能透出后方内容，因此必须把弹层窗口设为非不透明。
- 做法：`SheetWindowConfigurator: NSViewRepresentable`（新文件 `Core/UI/SheetWindowConfigurator.swift`），其 `makeNSView` 返回一个 `NSView` 子类，在 `viewDidMoveToWindow` 与 `updateNSView` 两处对 `self.window` 执行 `isOpaque = false`、`backgroundColor = .clear`，幂等。只作用于弹层自己的窗口（视图所在窗口），不触碰主面板窗口。
- 13.3+ 另加 `.presentationBackground(.clear)` 清掉 SwiftUI 在窗口内自绘的呈现背景；`.presentationCornerRadius(T.panelCornerRadius)` 请求系统把弹层窗口圆角设为 14，与 §1.2 的形状对齐。
- 窗口阴影保持系统默认（弹层的系统阴影）；不引入主面板那套 20pt 透明边距（那是无边框面板的玻璃自绘阴影所需，弹层有系统阴影）。
- 待真机确认 T4：若真机证实仅 `.presentationBackground(.clear)` 就已让窗口透明，配置器仍保留——它是 13.0–13.2 唯一可用的透明化手段，且成本极低。

### 1.4 弹层作为主面板子窗口时的玻璃渲染

- 玻璃按窗口取样：弹层玻璃取样的是弹层窗口后方的内容（主面板玻璃与桌面），与主面板自身的玻璃层无关；主面板是无边框 `.statusBar` 级面板不影响弹层内玻璃的渲染路径。
- 外观继承：sheet 窗口跟随父窗口的 `effectiveAppearance`，深浅色切换时弹层与主面板同步（本机无法证实，由 §8.3 深浅色各一遍目检核对，并入 T7）。
- 弹层内的侧挂弹出菜单（`AttachedPopoverMenu`，启用确认弹层里的两个下拉行）以弹层窗口为宿主定位，它们本身已是独立的透明玻璃面板，不受本次改动影响。

### 1.5 待真机确认清单

| 编号 | 待确认的渲染行为 | 若不成立的退路 |
|---|---|---|
| T1 | 透明弹层窗口内的 `glassEffect` 正常取样后方内容，而不是乳白／不透明 | §2 B（AppKit 玻璃背景）→ §2 A（材质） |
| T2 | 玻璃自绘阴影在窗口边缘不被裁成暗色方角；系统弹层阴影足够界定边界 | §2 B（`NSGlassEffectView` 作背景，必要时加透明边距）→ §2 A |
| T3 | 弹层窗口圆角与 14pt 形状一致（`presentationCornerRadius` 生效；13.0–13.2 接受系统默认裁切） | 形状圆角改为跟随系统裁切（去掉自定义描边角部），不阻塞 |
| T4 | 仅 `.presentationBackground(.clear)` 能否让窗口透明 | 配置器已覆盖，无需额外动作 |
| T5 | `.borderedProminent` 突出按钮在玻璃弹层上的系统样式可接受 | 决策点 D1 |
| T6 | 远程机器编辑表单的 `.roundedBorder` 输入框在深色玻璃上不闪白 | §3 表：改用 `appTextField()` |
| T7 | 浅色玻璃上正文与状态色对比度足够；「增强对比度」「降低透明度」辅助功能下的表现 | §2 A（材质） |
| T8 | 弹层内侧挂弹出菜单在透明 sheet 上的定位与外观不变 | 不变更；若异常，宿主窗口取 `window.sheetParent ?? window` |
| T9 | macOS 13–25 材质路径的实机观感 | 需一台 macOS 13–15 机器目检；无机器则记「未验证」 |

## 2. 退路

| 档 | 触发条件 | 做法 | 改动量 | 退回后观感 |
|---|---|---|---|---|
| **A（最终退路）材质** | 玻璃在弹层内发黑、不透明、边缘异常或文字对比度不足，且 B 档无效 | `SheetSurfacePolicy.forceMaterial = true`：全部系统走 `.regularMaterial` ＋ `nativeSeparator` 描边（即 13–25 的现有分支），窗口透明化配置器保留 | 一行开关＋一条单测断言更新 | 与主面板在 macOS 13–25 的材质面板同源同参数，浅色为半透明浅灰、深色为半透明深灰；在 26+ 上与玻璃主面板并排时材质比玻璃略「实」，但不再是白色实底，仍明显优于现状 |
| **B（玻璃内保）** | 玻璃可用但有 T1／T2 类瑕疵 | 把 `glassEffect` 换成 `.background { NSGlassEffectView }`（无 `contentView`，`cornerRadius`＝14），复用主面板已验证的 AppKit 路径；若阴影仍被裁，再按 `PanelGlassContainerController.shadowMargin`（20）给内容加透明边距并关闭窗口阴影 | 修饰符 26 分支内部替换，约 15–25 行；五个挂点不动 | 与主面板完全同一路径 |
| **按系统分支** | 仅某个系统大版本异常 | 在 `SheetSurfacePolicy.resolve` 内把该版本映射为 `.material` | 一行＋单测 | 同 A |

- 开关是代码级常量，不做成用户可见设置：它是开发期的退路，不是产品能力；用户换语言、换配置都不应触发。
- 退路 A 与 B 都只改 `sheetSurface` 内部，五个挂点与 `appSheet` 包装不需要变化。

## 3. 弹层内控件与文字适配

逐一结论（依据见 §0.2 与下行引用）：

| 元素 | 现状 | 结论 | 依据 |
|---|---|---|---|
| 正文与标题色 | `nativePrimaryLabel`（`labelColor`）、`nativeSecondaryLabel`、`nativeTertiaryLabel` | **不改**。全部是系统语义色，在玻璃与材质上由系统保证可读；主面板同一套颜色已运行于玻璃上 | `MenuBarCommonViews.swift:399–421` |
| 状态色 | `nativePositive`／`nativeWarning`／`nativeCritical`，不透明度 `T.Opacity.solid` | **不改**。语义色，随外观变化 | `MenuBarCommonViews.swift:358–370`；`RegionLockLinkGraphView.swift:471–502` |
| 分组分隔卡（链路图） | `groupedSection()`：`Color.primary` 4.5% 填充＋发丝描边 | **不改**。半透明中性填充，正是为玻璃面板设计 | `MenuBarButtonStyles.swift:13–38、315–332` |
| 输入框（启用确认／改锁确认的期望国家行） | `appTextField()` 自绘，`NeutralFill.track` 底 | **不改**。该控件的文档注释写明其存在原因就是 AppKit 圆角输入框在玻璃面板上会闪白 | `MenuBarButtonStyles.swift:385–412`；`SettingsRows.swift:128–150` |
| 输入框（远程机器编辑表单：名称／主机／端口／密钥） | 原生 `.textFieldStyle(.roundedBorder)`＋`.controlSize(.large)`，含 `SecureField` | **先不改，待真机确认 T6**。主面板 `FilterTextField` 同样是原生圆角输入框落在玻璃上，已有先例；若深色下闪白，三处改用 `appTextField()`（它作用于任意 View，`SecureField` 同样适用） | `RemoteMachineManagerView.swift:409–440`；`MenuBarCommonViews.swift:691` |
| 下拉行（`SettingsMenuRow` → `AttachedPopoverMenu`） | 胶囊中性填充＋发丝描边 | **不改** | `SettingsRows.swift:48–104` |
| 普通按钮 | `appBorderedButtonStyle()` → `PanelButtonStyle`（中性填充＋发丝描边） | **不改**。注释写明原生 `.bordered` 在深色玻璃面板上会呈亮灰色块，故本仓主面板一律用中性样式；弹层沿用同一结论 | `AppMaterialStyle.swift:60–69`；`MenuBarButtonStyles.swift:268–303` |
| 突出按钮（远程机器管理：「添加」「保存」） | `.borderedProminent`，系统强调色，`.controlSize(.large)` | **不改**。本仓规定系统色突出按钮只用于 sheet 管理窗，这是唯一允许的位置；在 26+ 上系统会给它配套样式（待真机确认 T5）。是否改用中性样式见 D1 | `RemoteMachineManagerView.swift:141、390` |
| 胶囊菜单（链路图「改锁」`ChipMenu`） | 中性胶囊 | **不改** | `MenuBarButtonStyles.swift:336–383`；`RegionLockLinkGraphView.swift:378` |
| 隐私说明的域名框 | `nativeControlFill`（不透明 `windowBackgroundColor`）圆角框 | **不改**。主面板上已有同色的不透明提示卡（`SystemTabView.swift:205`）与编辑器底，是本仓「玻璃上的纸卡」既有形态 | `ExitRegionSectionView.swift:340–343` |
| 远程机器管理的全幅底色 | `.background(nativeControlFill)` 不透明 | **必须删除**，换成 `sheetSurface`。它覆盖整个弹层，不删则玻璃／材质永远不可见 | `RemoteMachineManagerView.swift:94` |
| 远程机器管理的行底色 | `nativeRowFill`：静止＝不透明 `windowBackgroundColor`，悬停＝半透明中性填充，激活＝强调色 10% | **需改**（D2）。底色透明后，静止行会变成不透明色块、悬停反而变透明，悬停反馈倒置。改为静止＝`NeutralFill.card`＋发丝描边（与分组卡一致），悬停／激活保持现状 | `MenuBarCommonViews.swift:473–481`；`RemoteMachineManagerView.swift:181、278` |
| 开关（HTTPS `Toggle`）、进度指示、`.plain`／`.borderless` 按钮、滚动区 | 系统控件 | **不改**。`ScrollView` 在 macOS 上不绘制背景 | `RemoteMachineManagerView.swift:377、312、185、304` |

先例核对：出口检测隐私说明弹层 `ExitRegionPrivacyConsentView` 使用的是「语义色文字＋`appBorderedButtonStyle()` 中性按钮＋`nativeControlFill` 域名框」，没有分隔线与输入框——与本表结论一致，改底色后该弹层无需调整任何控件。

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

单测 `SheetSurfaceTests` 扫描 `Sources/ClashBar/Views` 下所有 `.swift`，断言除 `appSheet` 的定义文件外不再出现裸 `.sheet(`——新增弹层若绕过 `appSheet` 直接写 `.sheet(`，测试失败并提示改用 `appSheet`。这是「以后新增弹层自动沿用」的机制保障（能力—入口—操作路径对照见 §0.4，本条为新增入口的规定路径）。

## 5. 布局与尺寸

结论：改动不影响各弹层的尺寸逻辑，也不影响主面板的高度上报。

- `sheetSurface` 的三个绘制件（玻璃／材质填充在 `background`、描边在 `overlay`、窗口透明化配置器在 `background`）都不参与内容布局；`presentationBackground`／`presentationCornerRadius` 只改呈现容器的外观。
- 弹层窗口尺寸仍由内容理想尺寸决定：启用确认／改锁确认／隐私说明 340 宽，链路图 420 宽，远程机器管理 `T.panelWidth`×500。
- 主面板侧：`reportHeight` 只挂在头部、模式与页签区、页脚与 tab 内容上（`MenuBarRootView.swift:107、111、122、227`），`.sheet`／`appSheet` 挂在这些视图的修饰链末端，不改变它们的尺寸；`PopoverLayoutModel` 的请求高度、钳制与记忆逻辑没有被触碰。
- 退路 B 若触发透明边距变体，弹层窗口会比内容各大 40pt（两侧各 20）——该变体启用时须在 §8.3 目检表中记录并复测五弹层尺寸。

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
- 玻璃在浅色下的正文对比度是本稿唯一无法由代码保证的点，列入 T7；不达标则退路 A。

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
| `sheetSurface` 默认参数 | 默认圆角＝`MenuBarLayoutTokens.panelCornerRadius`；描边线宽＝`MenuBarLayoutTokens.stroke` |
| 窗口透明化配置器 | 新建 `NSWindow`（不显示），对其内容视图施加配置器的应用函数后：`isOpaque == false`、`backgroundColor == .clear`；重复施加结果不变；对已是透明设置的窗口无副作用 |
| 裸 `.sheet(` 防漏闸门 | `Sources/ClashBar/Views` 下除 `AppMaterialStyle.swift` 外无 `.sheet(` 出现 |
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
| 5 | 远程机器管理 | 头部连接控件 →「管理」 | 底色（原来的白色全幅底已消失）；行底色与悬停反馈方向正确；「添加」「保存」突出按钮样式；编辑表单输入框在深色下不闪白；列表／编辑切换动画 | T1、T2、T5、T6、T7 |

每遍外观下同时核对：打开／关闭任一弹层后主面板高度不变；弹层尺寸与改前一致（§5 核对点 1–4）。辅助功能：「增强对比度」「降低透明度」各开一次复看弹层 1 与 5。

### 8.4 旧系统

macOS 13–25 材质路径需在对应系统的机器上目检弹层 1 与 5 的深浅两色（T9）；无可用机器时在完工报告中如实标注「未验证」。

## 9. 风险

| 风险 | 可能性 | 影响 | 对策 |
|---|---|---|---|
| 玻璃在透明 sheet 内取样异常（乳白或不透明） | 中 | 五弹层仍是浅色实底，与现状相当 | T1 目检；退路 B → A |
| 玻璃自绘阴影被窗口边缘裁成暗角 | 中 | 弹层四角出现暗色块 | T2 目检；退路 B（透明边距变体，尺寸 +40pt 需复测） |
| 窗口圆角与 14pt 形状不一致 | 低 | 四角可见细小错位 | `presentationCornerRadius`（13.3+）；13.0–13.2 接受系统裁切 |
| 浅色玻璃上文字对比度不足 | 低 | 可读性下降 | T7 目检；退路 A |
| 原生圆角输入框在深色玻璃上闪白 | 中 | 远程机器编辑表单首帧白闪 | T6 目检；改用 `appTextField()` |
| 弹层内侧挂弹出菜单宿主窗口变化 | 低 | 启用确认弹层的下拉定位偏移 | T8 目检；宿主回退到 `sheetParent` |
| 新增弹层绕过 `appSheet` | 低 | 再出现白色实底弹层 | 防漏闸门单测（§4.3） |
| 本机为 macOS 26+，旧系统路径无法本机验证 | 高 | 材质路径缺陷延迟暴露 | §8.4 他机目检；无机器则如实标注 |

## 10. 决策点

| 编号 | 决策点 | 选项 | 建议 |
|---|---|---|---|
| D1 | 弹层内突出按钮（系统强调色的 `.borderedProminent`，仅远程机器管理的「添加」「保存」）是否随底色统一改为主面板的中性按钮样式 | ① 保持系统突出按钮 ② 改为 `appBorderedButtonStyle()` 中性样式 | **①**。本仓规定系统色突出按钮只用于 sheet 管理窗，这正是它唯一的允许位置；管理窗的主动作需要一眼可辨，「会用」优先；且 26+ 上系统会为它配套玻璃样式。若真机上 T5 不可接受，再按 ② 调整 |
| D2 | 远程机器管理弹层的行底色（底色透明后静止行会变成不透明色块，悬停反而变透明） | ① 静止行改为半透明分组卡（`NeutralFill.card`＋发丝描边），悬停／激活不变 ② 保持现状（静止行不透明） | **①**。与链路图的分组卡同一形态，悬停反馈方向正确；②会在玻璃上留下三块白色实底并倒置悬停反馈 |
| D3 | 订阅合并编辑器（带标题栏的独立窗口，非 sheet）是否纳入本次底色统一 | ① 不纳入，保持标准文档窗口外观 ② 纳入：窗口透明化＋材质／玻璃底 | **①**。它是带标题栏的可缩放文档窗口，用户预期就是系统窗口外观；与「弹层与面板不对应」的问题不同源。若 BOSS 希望一并处理，另立件按本稿的 `SheetWindowConfigurator` 思路扩展 |
| D4 | macOS 13.0–13.2（无 `presentationBackground`／`presentationCornerRadius`）的处理 | ① 同样应用材质＋窗口透明化，圆角接受系统默认裁切（描边角部可能被裁掉少许） ② 保持系统默认不透明底 | **①**。窗口透明化配置器在 13.0 可用，观感与 13.3+ 一致，差异仅在四角描边；该版本区间很窄，不值得为它保留一条白色实底的特例 |

技术实现细节（自行定稿，不上抛）：修饰符命名 `sheetSurface`（与 `panelSurface` 同风格）、包装命名 `appSheet`、退路开关为代码级常量而非用户设置、材质与描边参数复用 `AppMaterialSurface` 同款、不引入透明边距除非退路 B 需要。

## 11. 评审处置台账

| 编号 | 严重度 | 意见摘要 | 核实结论（代码证据） | 处置 | 状态 |
|---|---|---|---|---|---|
| | | | | | |

## 12. Windows 对等

不适用。Windows 端（Avalonia）的弹出面板外壳 `Border.fly-shell` 与各对话框窗口（`RemoteMachineManagerWindow`、`MessageDialog`、`CoreSetupGuideWindow`、`SubscriptionMergeEditorWindow`）都使用同一个 `WindowBackgroundBrush`（浅 `#FFF3F3F3`／深 `#FF202020`），底色本就一致，不存在「弹层与主体不对应」的问题；Windows 端也没有地区锁定与出口检测类的弹层（仅有通用消息框与远程机器管理两个对话框）。Mica 质感在 Windows 设计稿中是可选增强项，不在本次范围。依据：`windows/src/ClashBarX/Themes/Theme.axaml:13、69`；`Themes/Controls.axaml:15–20、1483–1490`；`RemoteMachineManagerWindow.axaml:9`；`MessageDialog.axaml:7`。
