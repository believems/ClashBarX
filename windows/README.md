# windows — ClashBarX Windows 代码目录（v1.4.0 起唯一 Windows 轨）

ClashBarX Windows 的**唯一发货形态**：Avalonia 11.3.23 + NativeAOT（win-x64），v1.4.0 起 exe 为
**`ClashBarX.exe`**（原 `ClashBarX.Avalonia.exe` 去后缀）。本目录 2026-12-27 起为 Windows 唯一代码目录：
原 `windows-avalonia/` 已并入于此，WPF 保底轨（旧 `windows/src/ClashBarX.App`）按 BOSS「彻底下线」指令
删除（见 `WPF_RETIREMENT_SPEC.md` 顶部修订横幅）。共享内核 `windows/src/ClashBarX.Core`
（STJ source-gen，AOT 兼容实证完成）原位共享，`ClashBarX.sln`＝应用＋Core＋测试。
> 以下「工作现场」「新踩坑」等小节为**历史过程记录**（批2/批3a/批3/视觉轮），保留作考据，
> **不代表当前状态**。当前形态与验收口径以本文件顶部、`AVALONIA_UI_DESIGN_SPEC.md`
> 与 `VISUAL_ALIGN_PLAN.md` 的终判节为准。

## 构建

```sh
cd windows
dotnet build                              # 快速验证（JIT 调试形态）
dotnet run -p src/ClashBarX      # 本地跑壳
dotnet publish src/ClashBarX -c Release -r win-x64 -p:PublishAot=true   # NativeAOT 发布
powershell -File tools/measure-coldstart.ps1 -ExePath <publish 目录的 exe> -Tag avalonia-shell
```

- SDK：8.0.428（`global.json` 锁定，与 POC 量产组合一致）
- 溶液：`ClashBarX.sln`（App + 主线 ClashBarX.Core 两工程）

## 结构导览

```
src/ClashBarX/
  Program.cs             Main：FatalLog 先挂 → Global\ 互斥体防双开 → Avalonia 启动；第二实例广播唤窗退出码 2
  FatalLog.cs            全局异常日志（文件 %LOCALAPPDATA%\ClashBarX\logs\shell-fatal.log + 事件日志双通道）
  App.axaml(.cs)         FluentTheme 基座 + Theme/Controls/TrayMenu 三样式源 + Strings 语言字典；装配委托 AppHost
  AppHost.cs             装配根（源：WPF App.xaml.cs 平移）——服务链/VM 装配/托盘/退出清理
  AppearanceManager.cs   主题变体（RequestedThemeVariant）+ 语言字典标记键整本替换（热换）
  MainWindow.axaml(.cs)  自绘标题栏+头部+状态栏+六页 TabControl（批3a：设置/网络两页，余占位）
  MessageDialog.axaml    MessageBox 自绘对应（Avalonia 无内置）
  TrayMenuController.cs  托盘右键菜单（隐藏宿主窗做 PlacementTarget 锚点）+ 系统代理勾选项
  Themes/Theme.axaml     WPF Dark/Light.xaml 42 刷子 × 双 ThemeDictionaries（色值逐字节一致为验收口径）
  Themes/Controls.axaml  WPF Controls.xaml 控件族全量直译 + 标题栏/链形/说明图标/置灰容器样式
  Themes/TrayMenu.axaml  WPF TrayMenu.xaml 直译（紧凑 MenuItem/ContextMenu/Separator）
  Strings/               zh-Hans/en 双语资源字典（标记键 ClashBarX.Strings 支撑热换）
  ViewModels/            WPF App 层 VM 平移（设置/网络两页 7 个 + RelayCommand 去 CommandManager）
  Persistence/           AppSettings（+AOT source-gen 上下文）/ClashBarXPaths
  Services/              MihomoProcessManager/WindowsSystemProxyController/LaunchAtLogin 等 WPF 服务平移
  Interop/               Win32 四件套 + RegistryWatcher/WlanSsidMonitor/JobObjectGuard
```

批3 暂停状态与批3a 新踩坑见文末「批3a 工作现场」一节。

## 验收口径

- 壳四项：托盘常驻（关窗隐藏、左键唤窗）、主窗空壳、深浅主题实时切换、单实例二次启动唤窗
- 主题：色值与 WPF `windows/src/ClashBarX.App/Themes/` 逐字节一致；控件族视觉等价（Trigger→伪类）
- 体积/冷启动：AOT 发布目录 ~41MB 级（对照 POC 24.76MB exe + 16.65MB Skia）；冷启动外测 spawn→主窗可见

## 归档坑（POC 实证，详见 spike/avalonia-poc README）

- Popup 必须显式 `PlacementTarget`（指向模板内命名元素）——漏了在 NativeAOT 下开弹层即 0xC0000409 fail-fast
- TextBox 自定义模板必须含 `PART_TextPresenter`，且 `Text` 绑定要 `Mode=TwoWay`（编辑回写通路）
- 样式包含是 `StyleInclude`（单数）；`TextPresenter.Foreground` 非 bindable
- WPF IsCheckable/IsChecked → Avalonia `MenuItem.ToggleType` + `IsChecked`；子菜单箭头无 Role 概念，代码侧加 `.hassubmenu` 类
- 托盘消息窗必须建在 UI 线程（消息泵 = Avalonia UI 线程），WndProc 回调天然在 UI 线程

## 批3a 工作现场（2026-12-12 暂停待新设计）

批3 原路线（复刻 WPF 六页）暂停：BOSS 拍板重写版走「先设计后实现」（参考 AirLane
Windows 版），设计规格单待下发。暂停前的 3a 半成品（设置+网络两页 + 装配层 + VM/服务
平移）以 WIP 提交保全在本分支（`feature/win-avalonia-pages`，未合入未推送——完工即推
惯例只对完工批次生效）。**非 UI 层资产与任何新设计兼容**：VM 平移（ViewModels/）、
持久化（Persistence/ 含 AppSettings AOT 上下文）、服务（Services/）、Win32 扩展
（RegistryWatcher/WlanSsidMonitor/JobObjectGuard）、Strings 双语字典热换、
AppearanceManager（主题变体+语言标记字典替换）、AppHost 装配根、Core 的
SsidStrategyRule STJ 注册（782 测试全绿实证）。页面 XAML 按新设计重写即可。

### 批3a 新踩坑（真机实证，供新设计阶段复用）

- **撞名规则全面化**：根命名空间 `ClashBarX` 内任何 `Avalonia.X` 形态的限定
  引用都会解析到 `ClashBarX.X`（`Avalonia.Controls.ApplicationLifetimes`、
  `Avalonia.Threading.DispatcherTimer`、`Avalonia.VisualTree.IVisual` 全中招）——一律改
  using 导入 + 非限定名，或 `global::` 别名；using 指令本身不受影响
- **ICommand 在 `System.Windows.Input`**（Avalonia 镜像了 WPF 命名空间），不在
  `Avalonia.Input`——WPF VM 平移时 `using System.Windows.Input` 原样保留即可
- **手写 `InitializeComponent` 会让 x:Name 字段全空**：批2 没手写（生成器自带字段赋值
  版本）才正常；任何 axaml.cs 都不要写 `AvaloniaXamlLoader.Load(this)`
- `ResourceInclude` 构造参数是 baseUri，`Source` 必须单独设——漏设则任何资源解析
  即抛「Source must be set」；其 `Loaded` 才是 `IResourceDictionary`
- `x:DataType` 不支持泛型实例化语法（`vm:EnumOption(vm:X)` 编译报错）——下拉用
  VM 侧 Label 字符串列表 + 选中 Label 适配属性替代（也顺带解决无
  DisplayMemberPath/SelectedValuePath 的逐页通改）
- **UIA 三缺口**（取证工具设计约束）：TabItem 的 Name 是内容控件类型名（如
  `Avalonia.Controls.StackPanel`）而非页签文字、且只有 ScrollItem 模式（无
  SelectionItem/Invoke）——切页走「页签文字 Text 元素 ClickablePoint + Win32 坐标点击」；
  ComboBox 无 ExpandCollapse/SelectionItem（下拉选值同样走坐标点击）
- `Image` 不能直载 `.ico` 资源——提取 PNG 帧以 `AvaloniaResource` 嵌入（标题栏图标
  走此路；托盘仍走 LoadImageW 磁盘路径）
- `Environment.GetFolderPath(ApplicationData)` 不认 `APPDATA` 环境变量覆盖（走
  KnownFolders API）——冒烟隔离不能靠改环境变量，须备份/恢复真实 settings.json
- GetObservable 的 `.Subscribe(lambda)` 无 System.Reactive 时只绑实例
  `IObserver` 重载（CS1660）——用 `PropertyChanged` 事件 + 非泛型
  `AvaloniaPropertyChangedEventArgs` 判属性
- WPF DataTrigger 变色/换文案族 → 叠层多实例 + `IsVisible` 绑定（各自
  DynamicResource 常驻，主题切换即时跟随）——转换器只做种类命中判定


## 批3 A+B壳 工作现场（2026-12-13 复工·子批 A 主题 token 化 + B 主窗新形态）

按新设计三基线（规格/FR 262/原型 index.html）落地：Theme.axaml 语义 token 层
（~40 token × Light/Dark + 字体族三资源）、Controls.axaml 原型组件族重写
（btn 族/pill/dot/seg/switch 三尺寸/field 焦点环/tabs 下划线/row 选中条/
infobar 四档/行族 Border 类）、TrayMenu.axaml ctx 菜单视觉、Icons.cs 图标
双轨（Segoe Fluent 码点 + 原型线稿 Path）、MainWindow 880×600 可缩放新壳
（44h 标题栏全件/40h 六页签/32h 状态栏/机器钮菜单化/主题钮/最大化+双击）、
九个页 VM 平移入库。本节坑索引按踩中顺序归档：

- **DPI 虚拟化采样坑（像素取证必读）**：PowerShell 默认 DPI-unaware，
  `GetWindowRect`/`CopyFromScreen` 拿到的是逻辑坐标（本机 880×600，真实物理
  1760×1200 @200%），GDI 隐式拉伸把像素平均出鬼色（accent #0067C0 的 logo
  采出 404141 深灰、Fluent 灰 ECECEE 混染）——取证脚本必须先
  `SetProcessDPIAware()` 再按物理像素（logical×2）采样
- **跨类型逗号选择器属性面并集坑**：`TextBlock.ico.acc, Path.ico.acc` 要求
  setter 在两型全部可解析——TextBlock 无 Stroke、Path 无 Foreground，
  AVLN2000 编译错；配色类必须分型写两条样式
- **控件级 BoxShadow 坑**：BoxShadow 是 Border 专属属性；往 ToggleButton
  （seg-item 选中浮起）控件级写 BoxShadow 编译错，走
  `RadioButton.seg-item:checked /template/ Border#Bd` 模板件
- **样式序即覆盖序**：同文件内 Style 按出现序生效（无 CSS 特异性）——
  `RadioButton` 经典模板必须排在 `RadioButton.seg-item` 之前，否则分段项
  模板被后到的经典模板覆盖回圆环
- **DockPanel 是纯布局件**：无边框三件套（Background/BorderBrush/Padding）
  ——44h 标题栏这类需要描边+内衬的容器要 Border 包 DockPanel
- **Path 笔帽**：只有单一 `StrokeLineCap` + `StrokeJoin`，无 WPF 分立
  StrokeStartLineCap/StrokeEndLineCap（AVLN2000）
- **AvaloniaObject.PropertyChanged 参数**：`AvaloniaPropertyChangedEventArgs`
  用 `e.Property == XxxProperty` 比对（无 PropertyName 字符串）——
  ActualThemeVariant / WindowState 监听都走它；GetObservable().Subscribe
  依旧没有 lambda 重载（无 System.Reactive）
- **UIA 探针时序坑（托盘）**：主窗句柄可见 ≠ 托盘菜单控制器就绪——注入
  右键前必须等「托盘初始化 ok」日志，否则菜单未建、探针空手
- **verify-shell/verify-traymenu 判据换代**：批2 的 'opened:' 日志与顶栏
  「诊断自检」钮随新壳消失——窗口项判据改 'smoke-fields'、自检项改托盘菜单
  「诊断自检」（MenuItem 无 InvokePattern，走 ClickablePoint 坐标点击）、
  主题钮 UIA 名随变体换名（切深/切浅两态名 → OrCondition + theme-applied
  行数差判据）

**遗留观察项（子批 B 打磨清单）**：页签选中下划线已确证存在（实心
#0067C0）但精确几何（2.5px 高、22%~82% 跨度）与像素测量值偏差（实测约
6px 高/更窄）且页签区疑似多 8px 高——待子批 B 页面重做时连同 TabControl
布局一并目检校准；机器钮 AutomationProperties.Name 绑 MachineTooltipUnknown
（"未知"）语义待换更贴切的键。

- **Style 上 x:DataType 启用 setter 编译绑定**：ListBox 容器选中态双向绑定
  （`ListBoxItem IsSelected="{Binding IsSelected, Mode=TwoWay}"`）写在
  `<ListBox.Styles>` 内的 Style 里时，编译绑定找不到起点类型（AVLN2100/
  错认外层类型）——在 `<Style Selector="ListBoxItem" x:DataType="vm:Xxx">`
  上声明 x:DataType 即可，无需退 ReflectionBinding（AOT 死路）
- **链式 $parent 语法不支持**：`$parent[ListBox].$parent[ItemsControl]` 解析
  失败——一次 $parent + 强转型 `((vm:Xxx)DataContext)` 按层取，或换绑定根

- **TabItem 的 a11y 名必须挂在 TabItem 自身**：header StackPanel 上的
  AutomationProperties.Name 不被 TabItemPeer 透传（树里仍显示
  Avalonia.Controls.StackPanel 类型名）；六签现已按 TabXxx 键命名，
  UIA/取证/无障碍三通
- **后台窗首次坐标点击被激活吞噬 + TabControl 惰性呈现**：未选中页内容
  不在视觉/UIA 树（须先切页取证）；SetForegroundWindow 后的首个鼠标点击
  用于激活窗口不路由客户区（CUA AXPress 无此问题）——取证切页优先走
  UIA/AXPress 路径

- **批3 B-3 新坑（网络/设置页重排）**：
  1. ResourceDictionary 重复键在运行时才炸（AVLN 编译期不查——
     SettingsTrafficOverviewHint 双份导致 App.Initialize 抛 ArgumentException
     静默闪退，日志在 LocalAppData logs/shell-fatal.log）；追加 Strings 键
     前先 grep 既有键名。
  2. Height="Auto" 复发新形态：srow 行要 MinHeight=36/40 弹性行高时，
     Border（非 RowDefinition）上写 Height="Auto" 报 AVLN1000——只留
     MinHeight 即可（srow 样式自带 64 固定高，弹性行才需要 MinHeight 覆写）。
  3. 托盘菜单项坐标点击在离屏/CUA 会话不可达：UIA BoundingRectangle 被
     虚拟化错位（菜单 rect 落屏幕左上 x=10），SetProcessDPIAware 亦不救
     （坐标由 UIA 代理层虚拟化，非调用进程）；键盘 SendKeys 无焦点承接。
     verify-traymenu A 项在此环境 FAIL 属环境性（B 项弹层 PASS + 托盘链
     零 diff 佐证非回归）——E 子批托盘菜单重做时换程序化判据复核。
  4. 静默启动（默认开）下冒烟：二次运行实例经单实例消息唤出主窗
     （SingleInstanceGuard.ShowWindowMessageName）——冒烟脚本先 spawn 后
     二次运行，别等首实例自显。
  5. 组名标签对齐原型：SettingsCoreSection→内核 / SsidStrategyTitle→SSID
     策略 / SettingsMaintenance→系统维护（zh/en 双侧同步改，键名不动）。

- **批3 C+D 新坑（嵌套组/快速面板）**：
  1. ListBox 行内容不进 UIA 树（ListBoxItemPeer 只发容器、Name 兜底
     走 item.ToString()）——行 VM 覆写 ToString（子组行带「→ 当前
     节点」）= 无障碍可读+取证可达两全。
  2. 分组卡默认展开对齐原型（group-card 无 collapsed；同时让 UIA 可
     验——收起卡内容不在树）。GetValueOrDefault(name, true) 保 4s
     刷新不收用户折叠态。
  3. Avalonia 11.3 Screen 类型命名空间难直引（Controls/Avalonia 两个
     都不对）——var screen = Screens.ScreenFromPoint(...) 类型推导绕
     过；Screens 无 Count/索引（All 才是列表）。
  4. ScrollViewer（ContentControl）内两个 pane 兄弟 StackPanel=
     AVLN3000「Content 多赋值」——包一层 Panel 再平铺。
  5. 离屏会话 UIA 检索 flyout 窗：根级子窗按 ClassName=FlyoutWindow
     定位（窗 Title 要显式设，AutomationProperties.Name 不上 Window
     UIA 名）；BoundingRectangle 单位=物理像素（200% 下 360×520 逻辑
     显示 720×1040）。
  6. 托盘左键注入同右键（WM_APP+1 lParam 低字=WM_LBUTTONUP
     0x0202）；flyout 打点（show begin/shown）入 shell-fatal.log 供
     终验时序。

- **批3 E1 新坑（托盘菜单重做）**：MenuItem.InputGesture 是
  KeyGesture 类型（文本尾注如 mips 门槛「≥ v1.19.31」不能塞——
  Header 拼接近似）；托盘菜单结构断言走右键注入后 UIA 根级子窗
  Descendants MenuItem dump（13 项全名单可达）；head 行
  IsEnabled=False 的 UIA Name 报空（内容走终验真机目检）。

- **批3 E2 新坑（页面行右键菜单）**：
  1. **ListBoxItem 行右键菜单必须挂容器**：模板根（如 DockPanel）挂
     ContextMenu 实测收不到事件——ListBoxItem 捕获指针后
     ContextRequested 自容器层发起，模板根永远不在发起链上；改挂
     ListBoxItem Style setter（配 x:DataType 编译绑定，DataContext 按
     open 时从 placement target 流转，共享单实例菜单）即通。
     ItemsControl 行（Border 根）无此坑，模板根直挂可用。
  2. 行根补 `Background="Transparent"` 保整行可命中：无背景的
     TextBlock/Panel 不参与 hit-test，名称区右键会穿行漏开菜单。
  3. UIA 冒烟行判别：真节点行=ListItem 且支持 SelectionItemPattern
     （Provider 区行是 ContentPresenter 不支持——误抓则右键永不开
     菜单，冒烟假阴性）；ItemsControl 行内容不进 UIA 树（ListBoxItemPeer
     只发容器），按行内子文本模式定位（日志行时间戳
     ^\d{2}:\d{2}:\d{2}、连接行速率行含 ↑+·，状态栏 ↑ 无 · 须排除）。
  4. 未交互页 UIA BoundingRectangle 为垃圾负值（约 -37640）——须先
     点页签强制布局再取行 rect；另：前一轮菜单未关会吃掉下一轮右键
     （首击仅 dismiss），复核请单落点复跑判真伪。

- **批3 F+G 新坑（InfoBar 双载体+辅助窗，终验收口时归档）**：
  1. **UIA owned-window 归属坑**：menu.Open()/ShowDialog(owner) 的弹层与模态窗被 UIA 挂在
     MainWindow 子树（非根级子窗）；右键 ContextMenu 弹层却在根级子窗（E-2 口径）——两路径
     归属不同。pid 窗全集 = 根级 children + mainWin Descendants 里 ControlType=Window，
     探针必须搜全集，只搜根级会漏 owned 窗。
  2. **断言窗必须排除主窗**：机器钮标签含「本机」时 FindAll(名字) 会连主窗一起命中——
     「关闭」点到主窗标题栏钮（最大化）→ 模态残留阻塞后续全部步骤。取窗先按 pid+窗类型
     过滤排除 MainWindow 自身；菜单流程要 dismiss（页区点击）+开器重试 3 轮；机器菜单
     项实名=资源「管理」（非「管理机器…」）。
  3. **参数化窗 ctor 触发 AVLN 警告「no public constructor」**——辅助窗走无参 ctor +
     Attach/OpenFor(…) 装配方法（MessageDialog 惯例）；readonly 字段配合 Attach 要去
     readonly。另：Style Setter 不能设 Classes（AVLN3000）——动态类切换直接在控件上内联。
  4. **Avalonia 11.3 无 OpacityTransition**——InfoBar 淡入淡出用 DoubleTransition +
     Property=Visual.OpacityProperty 组合。
  5. **PowerShell 参数模式+拼接坑（三犯）**：`Zh @(...) + 'str'` 在赋值右侧整体解析成多参
     命令调用→赋值 $null→比较永假；ASCII 一律进 Zh 数组不外拼；转写码点表须逐字核对
     （曾把「化」写两遍成「个性化化」）。

## 批 A 视觉返工工作现场（2026-12-13，feature/win-avalonia-visual 续 @ 804fb9d）

BOSS 点名 0a（六页顶栏 TAB）/0b（连接页行高列对齐）+ G1/G2/G4/G5/G13 呈现链根因批。
验收探针 `tools/verify-visual.ps1`（13 面双主题 + 每面像素判据 >=3 + 六页 UIA >=5）。
AOT 实测：六页 12/12（conn 10/10 含行距/列网格/表头）、flyout 2/2、traymenu 2/2、
verify-shell ALL PASS、verify-traymenu 2/2、Core 539/App.Tests 243 全绿。
交付资产 `visual-gap-assets/batchA/`（含 0a/0b 前后对比图）。

### 批 A 新踩坑（真机实证）

1. **G1 单点根因**：Avalonia `ContentPresenter` 不像 WPF 自动继承 templated parent 的
   Content/ContentTemplate——`Themes/Controls.axaml` 9 处模板 presenter 补
   `Content/ContentTemplate` 双 TemplateBinding 即全愈（13 面漏绘同源，UIA 树正常）。
2. **G2**：派生 positional record 合成 `ToString` 覆盖基类 override——`EnumOption`/
   `PolicyOption` 须显式 `override ToString() => Label`，否则 ComboBox 显示类型名。
3. **G4**：跨线程读 `Window.IsVisible` 抛 InvalidOperationException 静默杀
   `ApiStatusPoller` 循环——volatile 字段 + `PropertyChanged(Visual.IsVisibleProperty)`
   订阅；`LoopAsync` 外层 catch 留 `ErrorLogged` 痕（防再静默）。
4. **行右键菜单挂容器不挂模板根（E2.1 复发）**：conn/log 行 ContextMenu 原挂 DataTemplate
   根 Border，注入右键始终不开（popup 窗不存在实证）；改挂 `ItemsControl.Styles` 的
   ContentPresenter setter（与节点 ListBoxItem 同证实路径）。**待真机人工复核开菜单**。
5. **UIA 弹层取证三坑**：Menu 元素 `NativeWindowHandle=0`；popup 真身=主窗/宿主的
   owned window（EnumWindows+GW_OWNER 反查且排除主窗自身——owner=0 反查会命中 TOPMOST
   主窗）；托盘 Menu 子树挂 60x71 锚点宿主根级子窗（尺寸过滤不得加在根级子窗上）。
6. **UIA 矩形谎报全集**：关闭态菜单项 rect≈-25000 仍报 IsOffscreen=false；未实现虚拟化行
   rect=∞（`[int]∞` 终止性异常）；采样前必须有限性+窗口包含过滤。外层 ScrollViewer peer
   无 ScrollPattern，但其 **ScrollBar 带 ValuePattern**——`SetValue("0")` 程序化归零
   （滚轮落 padding 透明区不命中、落内层 ListBox 被吞噬，两坑皆废）。
7. **mihomo 连接登记**：环回目的不登记；LAN-IP 目的被防火墙丢包进半开态（metadata 全空
   且冻 UIA 遍历）；小页面 10s 下完即闭——循环补弹维持 >=2 活行供行距/右键取证。
8. **PS 5.1 四犯**：双 BOM 亦炸（utf-8-sig 读写须 lstrip ﻿）；`New-Object` 实参模式
   内联算术解析成数组（op_Subtraction on Object[]）；函数内 `Write-Output` 污染返回值
   （Grab-Window 的 DBG 行致 `$shot` 变 Object[]）；函数内 `$results +=` 须 `$script:` 显式。
   探针输出经管道全缓冲——落文件再 `grep -a`。
9. **存疑（未决）**：ctx 四面注入取证 flicker——node 菜单曾以 SetFocus+VK_APPS 开菜单
   （hits 2/2 实证功能在），conn/log/sub 在本轮桌面环境下注入右键/APPS 均不稳定开菜单
   （疑似并行会话桌面争用）；本轮 AOT 交付含 9 面双主题+对比图，ctx 四面待真机人工复核。
