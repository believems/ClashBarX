# windows-avalonia — ClashBarX Windows Avalonia 重写轨（IL29G5 批2+批3a WIP）

ClashBarX Windows 形态的第二轨：Avalonia 11.3.23 + NativeAOT（win-x64）。与 `windows/`
（WPF 保底轨）**双轨并存**：本目录只新增不替换，WPF 轨与 CI 照常。共享内核引用主线
`windows/src/ClashBarX.Core`（STJ source-gen 已在批1 落地，AOT 兼容实证完成）。

## 构建

```sh
cd windows-avalonia
dotnet build                              # 快速验证（JIT 调试形态）
dotnet run -p src/ClashBarX.Avalonia      # 本地跑壳
dotnet publish src/ClashBarX.Avalonia -c Release -r win-x64 -p:PublishAot=true   # NativeAOT 发布
powershell -File tools/measure-coldstart.ps1 -ExePath <publish 目录的 exe> -Tag avalonia-shell
```

- SDK：8.0.428（`global.json` 锁定，与 POC 量产组合一致）
- 溶液：`ClashBarX.Avalonia.sln`（App + 主线 ClashBarX.Core 两工程）

## 结构导览

```
src/ClashBarX.Avalonia/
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

- **撞名规则全面化**：根命名空间 `ClashBarX.Avalonia` 内任何 `Avalonia.X` 形态的限定
  引用都会解析到 `ClashBarX.Avalonia.X`（`Avalonia.Controls.ApplicationLifetimes`、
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

