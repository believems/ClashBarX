# avalonia-poc — IL29G5 Avalonia + NativeAOT POC（spike 分支）

判据实测工程集（分支 `spike/avalonia-poc`，基线 `origin/integration@644269d`）。环境：SDK 8.0.428（global.json 锁定）、Avalonia 11.3.23 稳定线（模板默认 12.2.1/net11-RC，量产组合降档）、VS BuildTools 2022 VC 工具链（NativeAOT 链接前提，POC 期间安装）。

## 工程导览

| 目录 | 判据 | 内容 |
| --- | --- | --- |
| `AvaloniaPoc/` | ① | Avalonia hello world → +Core → +JSON source-gen 三档体积曲线 |
| `CoreAotShell/` | ② | console 壳：Core 全链路 AOT（YamlDotNet 5 阶段 + STJ 反射死点/source-gen 救活 11 阶段）；`PocJsonContext` 即 STJ source-gen 试编 |
| `Win32Shell/` | ③ | Avalonia+NativeAOT 壳内 Win32 集成链：裸 Shell_NotifyIcon P/Invoke（[UnmanagedCallersOnly] WndProc）、wininet InternetSetOption+注册表（隔离键）、HKCU Run 写读删、Global\ 互斥体 |
| `ThemeShell/` | ④⑤ | WPF Controls.xaml 主题翻译（TextBox/ComboBox/ComboBoxItem 全模板 + ThemeDictionaries 双主题）+ 冷启动/内存实验壳 |
| `PopupProbe/` | ④排查 | 隔离实验：默认 Fluent ComboBox 弹层 AOT 探针（排除框架级问题，锁定自定义模板缺 PlacementTarget） |
| `WpfShell/` | ⑤ | WPF 同内容对照壳（self-contained） |
| `WinUiShell/` | ⑥ | WinUI 3 对照臂（WindowsAppSDK 1.8 self-contained unpackaged） |
| `tools/measure-coldstart.ps1` | ⑤⑥ | 统一口径测量：冷启动（spawn→主窗可见，7 轮中位）+ 常驻 60s 工作集 |
| `evidence/` | — | 程序化取证日志（截图在锁定会话不可用，改用日志取证） |

## 复现

```sh
cd avalonia-poc
dotnet publish CoreAotShell -c Release -r win-x64 -p:PublishAot=true   # 判据②
./CoreAotShell/bin/Release/net8.0/win-x64/publish/CoreAotShell.exe     # 11 阶段结果
dotnet publish ThemeShell -c Release -r win-x64 -p:PublishAot=true     # 判据④⑤
powershell -File tools/measure-coldstart.ps1 -ExePath <exe> -Tag <名>
dotnet publish WinUiShell -c Release -r win-x64 -p:Platform=x64 --self-contained true -p:WindowsAppSDKSelfContained=true  # 判据⑥
```

## 已归档的坑

- **WPF→Avalonia 直译陷阱**：Popup 必须显式 `PlacementTarget`（指向模板内命名元素）——WPF 不需要；漏了在 NativeAOT 下开弹层即 0xC0000409 fail-fast（未处理异常无对话框，事件日志无栈），排查 25 分钟。见 `ThemeShell/Controls.axaml` 注释。
- TextBox 自定义模板必须含 `PART_TextPresenter`（AVLN2205 编译期校验会报）。
- 样式文件包含是 `StyleInclude`（单数）；`TextPresenter.Foreground` 非 bindable 属性。
- WinUI unpackaged self-contained：改 TFM/包引用后必须净重建（陈旧 PRI 中间态 → `ms-appx:///Microsoft.UI.Xaml/Themes/themeresources.xaml` 找不到资源启动即崩）。
- 测量口径：冷启动外测（spawn→MainWindowHandle 可见）为准；Avalonia 内部 entry→first-frame 标记在 type-init 之后，量不到进程启动段，仅作辅助。

## 未测项（如实）

- H.NotifyIcon.Avalonia 库路径（托盘用裸 P/Invoke 验证，库路径留待正式迁移评估）。
- WinUI 3 托盘（AirLane 经验可后续补；对照臂聚焦体积/启动/内存三指标）。
- WinUI 3 的 NativeAOT（WinUI3 XAML 不支持，未测）。
