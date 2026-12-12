# windows-avalonia — ClashBarX Windows Avalonia 重写轨（IL29G5 批2）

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
  App.axaml(.cs)         FluentTheme 基座 + Theme/Controls/TrayMenu 三样式源；托盘装配延后到首帧后
  MainWindow.axaml(.cs)  壳样本页：14 控件族主题样本 + 主题实时切换 + 关窗隐藏常驻语义 + 程序化取证
  TrayMenuController.cs  托盘右键菜单（隐藏宿主窗做 PlacementTarget 锚点）
  Themes/Theme.axaml     WPF Dark/Light.xaml 42 刷子 × 双 ThemeDictionaries（色值逐字节一致为验收口径）
  Themes/Controls.axaml  WPF Controls.xaml 14 控件族全量直译
  Themes/TrayMenu.axaml  WPF TrayMenu.xaml 直译（紧凑 MenuItem/ContextMenu/Separator）
  Interop/               Win32 四件套：TrayIconNative（裸 Shell_NotifyIcon）、SystemProxyNative、
                         AutostartService（HKCU Run）、SingleInstanceGuard（互斥体+注册消息唤窗）
```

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
