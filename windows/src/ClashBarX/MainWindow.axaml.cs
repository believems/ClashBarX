using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.Linq;
using Avalonia;
using Avalonia.Animation;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Interactivity;
using Avalonia.Media;
using Avalonia.Media.Immutable;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using Avalonia.VisualTree;
using ClashBarX.Services;
using ClashBarX.ViewModels;
using ClashBarX.Core.L10n;
using ClashBarX.Core.Process;
using ClashBarX.Core.Updates;

namespace ClashBarX;

/// <summary>
/// 主窗（源：WPF MainWindow.xaml.cs 平移）：内核状态与互斥按钮、机器切换器、订阅管理
/// （导入/启用/删除/更新）、各页区块 VM 注入、状态栏（状态/速率/连接内存/版本项）。
/// 业务事件上抛 AppHost 处理；关窗=隐藏到托盘（常驻），退出走托盘菜单。
/// </summary>
public partial class MainWindow : Window
{
    private bool _allowExit;
    private bool _importBusy;
    private SettingsPageViewModel? _settingsPage;
    private string _statusStripVersionText = "—";
    private AppReleaseInfo? _statusStripUpdate;
    private bool _suppressMachineTargetEvents;

    // ---- 上抛 AppHost 的事件（与 WPF 版同名同义） ----

    /// <summary>请求导入订阅（参数为 URL 文本＋自动更新开关＋间隔小时；IL3QH9 D1 导入 UI 默认勾选）。</summary>
    public event Action<string, bool, int>? SubscriptionImportRequested;

    /// <summary>请求切换订阅自动更新开关（参数为文件名＋目标开关态；IL3QH9 D4 右键菜单入口）。</summary>
    public event Action<string, bool>? SubscriptionAutoUpdateToggled;

    /// <summary>请求导入本地配置文件（参数为源文件全路径；App 层拷贝进 configs 并启用）。</summary>
    public event Action<string>? LocalImportRequested;

    /// <summary>请求启用列表中选中的配置（参数为文件名）。</summary>
    public event Action<string>? ConfigActivateRequested;

    /// <summary>请求删除列表中选中的配置（参数为文件名）。</summary>
    public event Action<string>? ConfigRemoveRequested;

    /// <summary>请求更新选中订阅 / 全部订阅（参数为文件名；全部时为空串）。</summary>
    public event Action<string>? SubscriptionRefreshRequested;

    public event Action? SubscriptionRefreshAllRequested;

    /// <summary>请求打开配置的订阅个性化编辑窗（参数为文件名；Issue #3——编辑窗归子批 3c）。</summary>
    public event Action<string>? ConfigPersonalizeRequested;

    /// <summary>手动内核生命周期请求（源：菜单栏头部启动/停止/重启动作）。</summary>
    public event Action? CoreStartRequested;

    public event Action? CoreStopRequested;

    public event Action? CoreRestartRequested;

    /// <summary>请求复制终端代理命令（参数 cmd / powershell / bash；入口在代理页，归 3b）。</summary>
    public event Action<string>? CopyProxyCommandRequested;

    /// <summary>用户请求切换机器目标（null = 本机；远程需 App 层验证连通性后生效）。</summary>
    public event Action<Guid?>? MachineTargetSwitchRequested;

    /// <summary>用户请求打开远程机器管理窗（管理窗归子批 3c）。</summary>
    public event Action? ManageMachinesRequested;

    /// <summary>用户确认重置应用（App 层停内核/关系统代理/清数据目录/重置 settings）。</summary>
    public event Action? ResetAppRequested;

    /// <summary>用户请求打开控制器 WebUI（源：openControllerWebUI）。</summary>
    public event Action? OpenWebUIRequested;

    /// <summary>用户点击标题栏主题钮（App 层经设置 VM 落显式 Light/Dark 并持久化）。</summary>

    /// <summary>状态栏右下角版本项打开发布页（参数为发版页 URL）。</summary>
    public event Action<string>? StatusStripReleaseOpenRequested;

    /// <summary>主 tab 选择变化（App 层在 UI 线程上缓存各页可见性）。</summary>
    public event EventHandler? TabSelectionChanged;

    /// <summary>请求打开「关于」内容（应用菜单；关于窗归子批 3c）。</summary>
    public event Action? AppAboutRequested;

    /// <summary>请求检查应用更新（应用菜单；App 层触发设置页检查命令并滚到维护卡）。</summary>
    public event Action? AppCheckUpdateRequested;

    /// <summary>TL-52：流量概览开关（设置页联动）——关则隐藏状态栏速率段。</summary>
    public static readonly StyledProperty<bool> ShowTrafficOverviewProperty =
        AvaloniaProperty.Register<MainWindow, bool>(nameof(ShowTrafficOverview), true);

    public bool ShowTrafficOverview
    {
        get => GetValue(ShowTrafficOverviewProperty);
        set => SetValue(ShowTrafficOverviewProperty, value);
    }

    public MainWindow()
    {
        InitializeComponent();
        // TL-93：用户交互日志滚动期间暂停活刷新重建，空闲 2.5s 恢复（修拖拽反向/拉不到顶）
        LogTableScroll.PointerEntered += (_, _) => PauseLogsLive();
        LogTableScroll.PointerPressed += (_, _) => PauseLogsLive();
        LogTableScroll.PointerWheelChanged += (_, _) => PauseLogsLive();
        LogTableScroll.PointerExited += (_, _) => ScheduleLogsResume();

        // TL-83：容器挂 ContextMenu 后 ContextRequested 被标记 Handled，普通冒泡订阅收不到→
        // 窗级 handledEventsToo 订阅（行 VM 判定在 handler 内，非节点行自然落空）
        AddHandler(Control.ContextRequestedEvent, OnNodeListContextRequested, RoutingStrategies.Bubble, true);

        // 只认 TabControl 自身的选择变化：ComboBox/ListBox 的 SelectionChanged 是路由事件，
        // 会沿视觉树冒泡到这里的订阅者——若一并视作切页，会与规则页刷新形成自续回环（WPF 真机
        // 实测每秒约 120 次、调度队列积压致 UI 假死；Avalonia 同为冒泡路由，过滤必须保留）。
        MainTabs.SelectionChanged += (_, e) =>
        {
            if (ReferenceEquals(e.Source, MainTabs))
            {
                TabSelectionChanged?.Invoke(this, EventArgs.Empty);
                // TL-01/02/05：TabControl 模板为共享 ScrollViewer，切页偏移残留致「进来不在顶部」；
                // 切页后归顶（内容换装后再清一次，避免旧 extent 夹取）。
                ResetPageScroll();
                Dispatcher.UIThread.Post(ResetPageScroll, DispatcherPriority.Loaded);
            }
        };
        ConfigFilesBox.SelectionChanged += (_, _) => RefreshSubscriptionActionState();
        // B6：内层表 ScrollViewer 动态夹到页根宽-2（Avalonia 编译绑定不认 ElementName+ActualWidth，改代码侧随布局更新）
        LogTableScroll.MaxWidth = Math.Max(0, LogsPageRoot.Bounds.Width - 2);
        LogsPageRoot.PropertyChanged += (_, e) =>
        {
            if (e.Property == Visual.BoundsProperty)
            {
                LogTableScroll.MaxWidth = Math.Max(0, LogsPageRoot.Bounds.Width - 2);
            }
        };
        SubscriptionUrlBox.TextChanged += (_, _) => RefreshImportActionState();
        // 主题钮图标随实际变体刷新（含「跟随系统」模式下系统深浅切换的联动）。
        // 坑：GetObservable().Subscribe(lambda) 需 System.Reactive——改 AvaloniaObject.PropertyChanged
        // 事件（参数 AvaloniaPropertyChangedEventArgs，比对 e.Property 而非 PropertyName；批3a 归档）。
        if (Application.Current is { } app)
        {
            app.PropertyChanged += (_, e) =>
            {
                if (e.Property == Application.ActualThemeVariantProperty)
                {
                    // TL-34：标题栏主题控件已砍，主题变体变化无需补刷标题栏
                }
            };
        }

        FatalLog.Info($"smoke-fields MainTabs={MainTabs is not null} ConfigFilesBox={ConfigFilesBox is not null} SubscriptionUrlBox={SubscriptionUrlBox is not null} StatusStripText={StatusStripText is not null}");
        RefreshImportActionState();
    }

    // ---- 托盘/第二实例唤窗与退出（批2 语义延续） ----

    /// <summary>托盘左键/第二实例唤窗出口。</summary>
    public void ShowAndActivate()
    {
        Show();
        if (WindowState == WindowState.Minimized)
        {
            WindowState = WindowState.Normal;
        }

        Activate();
        FatalLog.Info("main-window: show-and-activate");
    }

    /// <summary>托盘菜单「退出」：放行 Closing 后走 TryShutdown（事件路径，Dispose 关代理）。</summary>
    public void RequestExit()
    {
        _allowExit = true;
        RequestShutdown();
    }

    private void RequestShutdown()
    {
        if (Application.Current?.ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop)
        {
            ShutdownViaEventPath(desktop);
        }
    }

    /// <summary>r4 S2（D9 同型 internal 可测接缝）：TryShutdown 走事件路径（force=false）触发
    /// ShutdownRequested→OnShutdownRequested→Dispose 关代理；Shutdown() force=true 跳过事件，
    /// 主动退出泄漏代理（v1.3.0 起既有缺陷）。托盘/主窗/--exit 三出口同链，不新造第二条退出路径。</summary>
    internal static void ShutdownViaEventPath(IClassicDesktopStyleApplicationLifetime desktop)
    {
        desktop.TryShutdown();
    }

    protected override void OnClosing(WindowClosingEventArgs e)
    {
        // 关窗 = 隐藏到托盘（对齐 WPF 版常驻语义），托盘菜单「退出」才真正退出
        if (!_allowExit)
        {
            e.Cancel = true;
            Hide();
            FatalLog.Info("main-window: hide-to-tray");
        }

        base.OnClosing(e);
    }

    // ---- 自绘标题栏窗控（拖动移窗/最小化/关闭=收托盘；G3 固定 880×600，无最大化） ----

    private void OnTitleBarPointerPressed(object? sender, PointerPressedEventArgs e)
    {
        // TL-23：落在交互控件（下拉/按钮/开关/输入框）上的按下不拖窗，否则 BeginMoveDrag 捕获指针致下拉点不开
        if (e.Source is Visual src
            && (src.FindAncestorOfType<ComboBox>(true) is not null
                || src.FindAncestorOfType<Button>(true) is not null
                || src.FindAncestorOfType<ToggleButton>(true) is not null
                || src.FindAncestorOfType<TextBox>(true) is not null))
        {
            return;
        }

        if (e.GetCurrentPoint(this).Properties.IsLeftButtonPressed)
        {
            BeginMoveDrag(e);
        }
    }

    private void OnMinimizeClick(object? sender, RoutedEventArgs e) => WindowState = WindowState.Minimized;

    private void OnCloseClick(object? sender, RoutedEventArgs e) => Close();   // OnClosing 取消并隐藏（托盘常驻）

    // ---- 标题栏主题钮 ----

    /// <summary>语言切换后由 AppHost 调用补刷窗控文案。TL-34：标题栏主题控件已砍，无主题文案需补刷。</summary>
    public void RefreshChromeTexts()
    {
    }

    /// <summary>从 Application 资源取字符串键（语言字典热换后即时取当前语言值）。</summary>
    private static string? TryGetString(string key) =>
        Application.Current?.TryGetResource(key, null, out object? value) == true && value is string text ? text : null;

    /// <summary>配置 pill 显示当前配置名（AppHost 在配置启用/切换时推送）。</summary>
    private IReadOnlyList<string> _configFiles = Array.Empty<string>();
    private string? _configSelected;

    /// <summary>TL-91：配置选项缓存 + 回显当前配置名（按钮文本）。</summary>
    public void SetConfigOptions(IReadOnlyList<string> files, string? selected)
    {
        _configFiles = files;
        SetConfigName(selected);
    }

    /// <summary>TL-91：本机菜单同款 ContextMenu——✓选中 + 文件图标，点击即切换。</summary>
    private void OnConfigBtnClick(object? sender, RoutedEventArgs e)
    {
        var menu = new ContextMenu();
        foreach (string file in _configFiles)
        {
            string captured = file;
            var item = new MenuItem
            {
                Header = file,
                Icon = MenuIcon.Create(Geo.Log),   // TL-100（BOSS）：配置文件用文件线稿图标，弃文件夹
                ToggleType = MenuItemToggleType.Radio,
                IsChecked = file == _configSelected,
            };
            item.Click += (_, _) => ConfigActivateRequested?.Invoke(captured);
            menu.Items.Add(item);
        }

        ConfigBtn.ContextMenu = menu;
        menu.Open(ConfigBtn);
    }

    public void SetConfigName(string? configName)
    {
        _configSelected = configName;
        ConfigName.Text = string.IsNullOrWhiteSpace(configName) ? "—" : configName;
    }

    // ---- 应用菜单（左上角 App 图标） ----

    private void OnAppMenuClick(object? sender, RoutedEventArgs e)
    {
        // 图标点击在按钮下方弹出应用菜单。与 WPF 同坑：Click 里同步开菜单会被同一次点击的
        // 抬起当作「菜单外点击」当即关闭（WPF 真机实证闪退；Avalonia 光弹层同机理），延后到
        // 当前输入消息处理完再开。
        if (AppMenuButton.ContextMenu is { } menu)
        {
            Dispatcher.UIThread.Post(() => menu.Open(AppMenuButton), DispatcherPriority.Input);
        }
    }

    private void OnAppAboutClick(object? sender, RoutedEventArgs e) => AppAboutRequested?.Invoke();

    private void OnAppCheckUpdateClick(object? sender, RoutedEventArgs e) => AppCheckUpdateRequested?.Invoke();

    private void OnAppHideWindowClick(object? sender, RoutedEventArgs e) => Hide();

    // ---- 头部：内核状态与互斥按钮 ----

    public void SetCoreStatus(string status)
    {
        StatusStripText.Text = status;
        ToolTip.SetTip(CoreStatusDot, status);
        ToolTip.SetTip(StatusStripDot, status);
    }

    /// <summary>互斥内核按钮（未运行=启动单项；运行中=停止+重启）。</summary>
    public void SetCoreRunning(bool running)
    {
        StartCoreButton.IsVisible = !running;
        StopCoreButton.IsVisible = running;
        RestartCoreButton.IsVisible = running;
    }

    /// <summary>内核状态点颜色（绿=运行+API 正常 / 黄=API 未就绪 / 灰=未运行；标题栏+状态栏双点同刷）。</summary>
    public void SetCoreStatusDot(string colorHex)
    {
        var brush = new ImmutableSolidColorBrush(Color.Parse(colorHex));
        CoreStatusDot.Fill = brush;
        StatusStripDot.Fill = brush;
    }

    private void OnCoreStartClick(object? sender, RoutedEventArgs e) => CoreStartRequested?.Invoke();

    private void OnCoreStopClick(object? sender, RoutedEventArgs e) => CoreStopRequested?.Invoke();

    private void OnCoreRestartClick(object? sender, RoutedEventArgs e) => CoreRestartRequested?.Invoke();

    // ---- 底部状态栏 ----

    /// <summary>底部状态栏速率两段（traffic WS 流，3c 接线；§13.3 ↓绿↑蓝分开）。</summary>
    public void SetStatusRate(string down, string up)
    {
        StatusStripDown.Text = down;
        StatusStripUp.Text = up;
    }

    /// <summary>底部状态栏连接+内存段（connections/memory WS 流，3c 接线）。</summary>
    public void SetStatusMisc(string text) => StatusStripMisc.Text = text;

    /// <summary>右下角版本基线（无更新形态——纯文本当前版本）。</summary>
    public void SetStatusStripVersion(string currentVersion)
    {
        _statusStripVersionText = currentVersion;
        RefreshStatusStripVersion();
    }

    /// <summary>
    /// 右下角版本项：有新版本=accent 色可点「⭳ v{新版本}」（悬停提示版本说明、点击打开发布页）；
    /// null=回退纯文本当前版本。语言切换后 App 层重推同参即可刷新悬停提示文案。
    /// </summary>
    public void SetStatusStripRelease(AppReleaseInfo? update)
    {
        _statusStripUpdate = update;
        RefreshStatusStripVersion();
    }

    private void RefreshStatusStripVersion()
    {
        if (_statusStripUpdate is { } update)
        {
            StatusStripVersionUpdateText.Text = CoreL10n.T("statusbar.version", update.DisplayVersion);
            string note = CoreL10n.T("statusbar.version_update_help", update.DisplayVersion);
            ToolTip.SetTip(StatusStripVersionUpdate, note);
            // UIA 名同步版本说明（WPF 版 AutomationProperties.Name 绑 ToolTip 同语义：取证/无障碍可读）
            AutomationProperties.SetName(StatusStripVersionUpdate, note);
            StatusStripVersion.IsVisible = false;
            StatusStripVersionUpdate.IsVisible = true;
        }
        else
        {
            StatusStripVersion.Text = CoreL10n.T("statusbar.version", _statusStripVersionText);
            StatusStripVersionUpdate.IsVisible = false;
            StatusStripVersion.IsVisible = true;
        }
    }

    private void OnStatusStripVersionUpdateClick(object? sender, RoutedEventArgs e)
    {
        if (_statusStripUpdate?.ReleaseUrl is { Length: > 0 } url)
        {
            StatusStripReleaseOpenRequested?.Invoke(url);
        }
    }

    // ---- 统一瞬态提醒（TL-108：右上常驻浮条退役；TL-109：右下 toast；四档 severity） ----

    /// <summary>
    /// 瞬态栈：应用内提醒（复制成功/模式切换/测速完成/守护自愈/订阅失败等）右下入栈，4s 寿命淡出；
    /// 栈深封顶 3（超出丢最旧），不可交互（原型 #toast pointer-events:none）。
    /// </summary>
    public void ShowInfoToast(string message, InfoBarSeverity severity = InfoBarSeverity.Informational)
    {
        (string iconClass, string geoData) = SeverityVisual(severity);
        var icon = new global::Avalonia.Controls.Shapes.Path
        {
            Classes = { "ico", iconClass },
            Data = Geometry.Parse(geoData),
            Margin = new Thickness(0, 0, 10, 0),
            VerticalAlignment = VerticalAlignment.Center,
        };
        var text = new TextBlock
        {
            Text = message,
            TextTrimming = TextTrimming.CharacterEllipsis,
            VerticalAlignment = VerticalAlignment.Center,
        };
        var toast = new Border
        {
            Classes = { "toast" },
            MaxWidth = 520,
            Opacity = 0,
            Child = new DockPanel { Children = { icon, text } },
            Transitions = new Transitions
            {
                new DoubleTransition { Duration = TimeSpan.FromMilliseconds(400), Property = Visual.OpacityProperty },
            },
        };
        ToastStack.Children.Add(toast);
        while (ToastStack.Children.Count > 3)
        {
            ToastStack.Children.RemoveAt(0);
        }

        Dispatcher.UIThread.Post(() => toast.Opacity = 1, DispatcherPriority.Render);
        // IL3HVE H6③：门内延长 toast 存活（条件保险，仅取证生效；默认 4s 逐字不变）
        var lifetime = new DispatcherTimer
        {
            Interval = Services.AsyncFaultInjector.Has("toast-long")
                ? TimeSpan.FromSeconds(30)
                : TimeSpan.FromSeconds(4),
        };
        lifetime.Tick += (_, _) =>
        {
            lifetime.Stop();
            toast.Opacity = 0;
            var removal = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(450) };
            removal.Tick += (_, _) =>
            {
                removal.Stop();
                ToastStack.Children.Remove(toast);
            };
            removal.Start();
        };
        lifetime.Start();
    }

    private static (string IconClass, string GeoData) SeverityVisual(InfoBarSeverity severity) => severity switch
    {
        InfoBarSeverity.Success => ("succ", Geo.Check),
        InfoBarSeverity.Warning => ("warn", Geo.Alert),
        InfoBarSeverity.Error => ("err", Geo.Ban),
        // §13.3 守护提示条图标 ⓘ→盾形 i-shield（主题蓝 acc）
        _ => ("acc", Geo.Shield),
    };

    // ---- 取证入口内部可见性（VisualDumpRunner 取面根；正常路径不使用） ----

    internal TabControl DumpTabs => MainTabs;
    internal Border DumpTitleBar => TitleBarRoot;
    internal Border DumpStatusBar => StatusBarRoot;
    internal Border DumpWindowFrame => WindowFrame;
    internal StackPanel DumpProxyPageRoot => ProxyPageRoot;
    internal StackPanel DumpRulesPageRoot => RulesPageRoot;
    internal StackPanel DumpConnectionsPageRoot => ConnectionsPageRoot;
    internal StackPanel DumpLogsPageRoot => LogsPageRoot;
    internal StackPanel DumpNetworkPageRoot => NetworkPageRoot;
    internal StackPanel DumpSettingsRoot => SettingsRoot;
    internal Button DumpCopyCommandButton => CopyCommandButton;
    internal Button DumpMachineBtn => MachineBtn;
    internal Button DumpAppMenuButton => AppMenuButton;
    internal ListBox DumpConfigFilesBox => ConfigFilesBox;

    // ---- tab 切换辅助 ----

    /// <summary>切换到网络页（订阅区在此页；「去导入」引导的落点）。</summary>
    private DispatcherTimer? _logsResumeTimer;

    /// <summary>TL-93：交互日志滚动→暂停活刷新重建。</summary>
    private void PauseLogsLive()
    {
        if (LogsPageRoot.DataContext is LogsPageViewModel vm)
        {
            vm.LivePaused = true;
        }

        ScheduleLogsResume();
    }

    /// <summary>TL-93：空闲 2.5s 恢复活刷新并补一次重建。</summary>
    private void ScheduleLogsResume()
    {
        _logsResumeTimer ??= new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(2500) };
        _logsResumeTimer.Stop();
        _logsResumeTimer.Tick -= OnLogsResumeTick;
        _logsResumeTimer.Tick += OnLogsResumeTick;
        _logsResumeTimer.Start();
    }

    private void OnLogsResumeTick(object? sender, EventArgs e)
    {
        _logsResumeTimer?.Stop();
        if (LogsPageRoot.DataContext is LogsPageViewModel vm)
        {
            vm.LivePaused = false;
            vm.ForceRebuildVisible();
        }
    }

    /// <summary>TL-01/02/05：切页把共享 ScrollViewer 归顶（六页统一单滚动容器）。</summary>
    private void ResetPageScroll()
    {
        foreach (ScrollViewer sv in MainTabs.GetVisualDescendants().OfType<ScrollViewer>())
        {
            sv.Offset = default;
        }
    }

    /// <summary>
    /// TL-14：代理刷新重建分组时，选中节点容器内部 BringIntoView 会冒泡到页 ScrollViewer，
    /// 把页面自动滚到当前节点所在组（BOSS 实测「永远自动跳到海外媒体」）。刷新前后保存/恢复页偏移抑制之。
    /// </summary>
    public void UpdateProxyPreservingScroll(Action update)
    {
        ScrollViewer? sv = MainTabs.GetVisualDescendants().OfType<ScrollViewer>().FirstOrDefault();
        Vector saved = sv?.Offset ?? default;
        update();
        // Background 优先级晚于布局/Loaded 的内部 BringIntoView，恢复用户原偏移
        Dispatcher.UIThread.Post(() =>
        {
            if (sv is not null)
            {
                sv.Offset = saved;
            }
        }, DispatcherPriority.Background);
    }

    public void SelectNetworkTab() => MainTabs.SelectedIndex = 4;

    /// <summary>切到设置页并滚动到维护卡（应用菜单「检查更新」的落点——「检查中…」即时可见）。</summary>
    /// <summary>切到设置 tab（托盘「设置…」入口——不滚维护卡）。</summary>
    public void SelectSettingsTab() => MainTabs.SelectedIndex = 5;

    public void SelectSettingsTabAtMaintenance()
    {
        MainTabs.SelectedIndex = 5;
        Dispatcher.UIThread.Post(() => MaintenanceCard.BringIntoView(), DispatcherPriority.Loaded);
    }

    /// <summary>当前是否停在「代理」tab（驱动代理页的刷新节奏，3b 起使用）。</summary>
    public bool IsProxyTabSelected => MainTabs.SelectedIndex == 0;

    /// <summary>当前是否停在「规则」tab（驱动规则页的低频轮询，3b 起使用）。</summary>
    public bool IsRulesTabSelected => MainTabs.SelectedIndex == 1;

    /// <summary>当前是否停在「连接」tab（驱动连接流的全量列表处理，3c 起使用）。</summary>
    public bool IsConnectionsTabSelected => MainTabs.SelectedIndex == 2;

    // ---- 订阅管理（code-behind 驱动，无 VM——WPF 同构） ----

    /// <summary>
    /// 刷新配置列表与选中标记；有个性化覆写的文件名加 ◈ 徽标。Avalonia 侧 ListBoxItem 直作
    /// ItemsSource 项（Avalonia 容器生成器对已是容器的项不再包一层）。调用方负责 UI 线程编组。
    /// </summary>
    public void SetConfigFiles(IReadOnlyList<string> fileNames, string? selected, IReadOnlySet<string>? mergePersonalized = null,
        IReadOnlyDictionary<string, string>? subLines = null, IReadOnlyDictionary<string, bool>? autoUpdateStates = null)
    {
        var items = new List<ListBoxItem>();
        ListBoxItem? activeItem = null;
        foreach (string name in fileNames)
        {
            bool personalized = mergePersonalized?.Contains(name) == true;
            string nameLine = personalized
                ? (name == selected ? $"{name}  ✓  ◈" : $"{name}  ◈")
                : (name == selected ? $"{name}  ✓" : name);
            // B10：订阅行副行「节点数 · 更新时间」（基线结构）；无元数据时回落单行
            object content = nameLine;
            if (subLines is not null && subLines.TryGetValue(name, out string? sub) && sub.Length > 0)
            {
                var sp = new StackPanel { Spacing = 2 };
                sp.Children.Add(new TextBlock
                {
                    Text = nameLine,
                    FontSize = 12.5,
                    FontWeight = FontWeight.SemiBold,
                    TextTrimming = TextTrimming.CharacterEllipsis,
                });
                var subBlock = new TextBlock { Text = sub, FontSize = 11.5, FontWeight = FontWeight.Normal };
                subBlock.Classes.Add("sub");
                sp.Children.Add(subBlock);
                content = sp;
            }

            var item = new ListBoxItem
            {
                Content = content,
                Tag = name,
            };
            if (personalized)
            {
                ToolTip.SetTip(item, CoreL10n.T("merge.badge"));
            }

            bool? autoUpdate = autoUpdateStates is not null && autoUpdateStates.TryGetValue(name, out bool enabled)
                ? enabled
                : null;
            item.ContextMenu = BuildConfigItemMenu(name, autoUpdate);
            items.Add(item);
            if (name == selected)
            {
                activeItem = item;
            }
        }

        ConfigFilesBox.ItemsSource = items;
        ConfigFilesBox.SelectedItem = activeItem;
        RefreshSubscriptionActionState();
    }

    /// <summary>
    /// 订阅列表项右键菜单（规格 §0.1-5 修订版：立即更新/个性化合并规则…/分隔/删除 danger；
    /// 「编辑订阅…」不采纳——原型为无功能绑定演示项，个性化合并规则…（openMerge）为
    /// FR-N21/FR-W05 真身入口）。IL3QH9 D4：有订阅记录的行加「自动更新」勾选项（开/关）。
    /// </summary>
    private ContextMenu BuildConfigItemMenu(string fileName, bool? autoUpdateEnabled)
    {
        var menu = new ContextMenu();

        var update = new MenuItem
        {
            Header = TryGetString("SubscriptionUpdateNow") ?? "立即更新",
            Icon = MenuIcon.Create(Geo.Refresh),
        };
        update.Click += (_, _) => SubscriptionRefreshRequested?.Invoke(fileName);

        MenuItem? autoUpdate = null;
        if (autoUpdateEnabled is bool enabled)
        {
            autoUpdate = new MenuItem
            {
                Header = TryGetString("NetworkSubscriptionAutoUpdate") ?? "自动更新",
                ToggleType = MenuItemToggleType.CheckBox,
                IsChecked = enabled,
            };
            autoUpdate.Click += (_, _) => SubscriptionAutoUpdateToggled?.Invoke(fileName, !enabled);
        }

        var personalize = new MenuItem
        {
            Header = TryGetString("NetworkSubscriptionPersonalize") ?? "个性化合并规则…",
            Icon = new global::Avalonia.Controls.Shapes.Path { Classes = { "ico" }, Data = Geometry.Parse(Geo.Diamond) },
        };
        personalize.Click += (_, _) => ConfigPersonalizeRequested?.Invoke(fileName);

        var remove = new MenuItem
        {
            Header = TryGetString("NetworkSubscriptionRemove") ?? "删除",
            Icon = MenuIcon.Create(Geo.Trash, danger: true),
        };
        remove.Classes.Add("danger");
        remove.Click += (_, _) => ConfigRemoveRequested?.Invoke(fileName);

        menu.Items.Add(update);
        if (autoUpdate is not null)
        {
            menu.Items.Add(autoUpdate);
        }

        menu.Items.Add(personalize);
        menu.Items.Add(new Separator());
        menu.Items.Add(remove);
        return menu;
    }

    /// <summary>订阅操作按钮作用域：更新/启用/删除作用于列表选中行（无选中置灰）；更新全部依赖存在订阅。</summary>
    private void RefreshSubscriptionActionState()
    {
        bool hasSelection = SelectedFileName is not null;
        UpdateSubscriptionButton.IsEnabled = hasSelection;
        EnableConfigButton.IsEnabled = hasSelection;
        RemoveConfigButton.IsEnabled = hasSelection;
        UpdateAllSubscriptionsButton.IsEnabled = ConfigFilesBox.ItemsSource is IEnumerable<object> items && items.Any();
    }

    /// <summary>导入按钮的可用态（下载期间禁用防重复提交；占位提示由 Watermark 模板层承担）。</summary>
    public void SetImportBusy(bool busy)
    {
        _importBusy = busy;
        RefreshImportActionState();
        if (Application.Current?.TryGetResource(busy ? "NetworkSubscriptionImporting" : "NetworkSubscriptionImport", null, out object? label) is true
            && label is string labelText)
        {
            ImportButton.Content = labelText;
        }
    }

    /// <summary>导入按钮仅在订阅链接非空且不在导入中时可用。</summary>
    private void RefreshImportActionState() =>
        ImportButton.IsEnabled = !_importBusy && SubscriptionUrlBox.Text?.Trim().Length > 0;

    /// <summary>切到网络页并把焦点交给订阅链接输入框（「去导入」引导的落点）。</summary>
    public void FocusSubscriptionUrlBox()
    {
        SelectNetworkTab();
        Dispatcher.UIThread.Post(() => SubscriptionUrlBox.Focus(), DispatcherPriority.Input);
    }

    private string? SelectedFileName => (ConfigFilesBox.SelectedItem as ListBoxItem)?.Tag as string;

    private void OnImportClick(object? sender, RoutedEventArgs e)
    {
        string url = SubscriptionUrlBox.Text?.Trim() ?? string.Empty;
        if (url.Length == 0)
        {
            return;
        }

        bool autoUpdate = SubscriptionAutoUpdateBox.IsChecked == true;
        decimal parsed = decimal.TryParse(SubscriptionIntervalBox.Text?.Trim(), out decimal v) ? v : 6m;
        int intervalHours = (int)Math.Clamp(parsed, 1m, 8760m);
        SubscriptionImportRequested?.Invoke(url, autoUpdate, intervalHours);
    }

    /// <summary>导入本地文件（StorageProvider 文件选择器——WPF OpenFileDialog 的 Avalonia 对应）。</summary>
    private async void OnImportLocalClick(object? sender, RoutedEventArgs e)
    {
        // IL3HVE A1：选择器抛此前无 catch（用户取消是正常路径，不算失败）
        try
        {
            var pickerOptions = new FilePickerOpenOptions
            {
                Title = CoreL10n.T("network.import_local.dialog_title"),
                AllowMultiple = false,
                FileTypeFilter = new[]
                {
                    new FilePickerFileType("YAML") { Patterns = new[] { "*.yaml", "*.yml" } },
                    FilePickerFileTypes.All,
                },
            };
            Services.AsyncFaultInjector.Throw("picker");   // H5②：A1 真机无制造手法，门内 await 前注入
            IReadOnlyList<IStorageFile> files = await StorageProvider.OpenFilePickerAsync(pickerOptions);
            if (files.Count > 0 && files[0].TryGetLocalPath() is { } path)
            {
                LocalImportRequested?.Invoke(path);
            }
        }
        catch (Exception error)
        {
            string message = Trf("ToastImportPickerFailed", error.Message);
            AppendLog(message);
            ShowInfoToast(message, InfoBarSeverity.Error);
        }
    }

    private void OnEnableClick(object? sender, RoutedEventArgs e)
    {
        if (SelectedFileName is { } fileName)
        {
            ConfigActivateRequested?.Invoke(fileName);
        }
    }

    private void OnRemoveClick(object? sender, RoutedEventArgs e)
    {
        if (SelectedFileName is { } fileName)
        {
            ConfigRemoveRequested?.Invoke(fileName);
        }
    }

    private void OnRefreshSubscriptionClick(object? sender, RoutedEventArgs e)
    {
        if (SelectedFileName is { } name)
        {
            SubscriptionRefreshRequested?.Invoke(name);
        }
    }

    private void OnRefreshAllSubscriptionsClick(object? sender, RoutedEventArgs e) =>
        SubscriptionRefreshAllRequested?.Invoke();

    private void OnOpenWebUIClick(object? sender, RoutedEventArgs e) => OpenWebUIRequested?.Invoke();

    /// <summary>打开内核目录（与无内核安装引导共用同一入口）。</summary>
    private void OnOpenCoreDirectoryClick(object? sender, RoutedEventArgs e) =>
        _ = ShellNavigator.TryOpenDirectory(Persistence.ClashBarXPaths.CoreDirectory(), out _);

    /// <summary>打开数据目录（原型维护组行——配置、订阅与运行时数据根）。</summary>
    private void OnOpenDataDirectoryClick(object? sender, RoutedEventArgs e) =>
        _ = ShellNavigator.TryOpenDirectory(Persistence.ClashBarXPaths.AppDataRoot(), out _);

    /// <summary>内网前置代理字段区展开/收起（原型收进配置弹窗；辅助窗归子批 G，暂为行内展开）。</summary>
    private void OnCorpProxyConfigToggle(object? sender, RoutedEventArgs e) =>
        CorpProxyFieldsHost.IsVisible = !CorpProxyFieldsHost.IsVisible;

    /// <summary>重置应用（原型维护组 danger 行）：确认后上抛 AppHost 执行清空链。</summary>
    private async void OnResetAppClick(object? sender, RoutedEventArgs e)
    {
        // IL3HVE A2：确认框抛此前无 catch（重置是危险操作，静默失败＝用户以为已重置）
        try
        {
            string confirm = TryGetString("SettingsResetConfirm") ?? "确定重置应用？";
            Services.AsyncFaultInjector.Throw("reset");   // H5②：A2 门内 await 前注入
            if (await MessageDialog.ShowAsync(this, confirm, MessageDialogButtons.YesNo) == MessageDialogResult.Yes)
            {
                ResetAppRequested?.Invoke();
            }
        }
        catch (Exception error)
        {
            string message = Trf("ToastResetFailed", error.Message);
            AppendLog(message);
            ShowInfoToast(message, InfoBarSeverity.Error);
        }
    }

    // ---- 远程机器切换器（原型 machine-btn：点击弹菜单，Radio 勾选目标 + 管理入口） ----

    private void OnMachineBtnClick(object? sender, RoutedEventArgs e)
    {
        // 与应用菜单同坑：Click 里同步开菜单会被同一次点击的抬起当作「菜单外点击」当即关闭
        // （WPF 真机实证闪退；Avalonia 光弹层同机理），延后到当前输入消息处理完再开。
        if (MachineBtn.ContextMenu is { } menu)
        {
            Dispatcher.UIThread.Post(() => menu.Open(MachineBtn), DispatcherPriority.Input);
        }
    }

    private void OnMachineTargetSelectionChanged(object? sender, RoutedEventArgs e)
    {
        if (_suppressMachineTargetEvents)
        {
            return;
        }

        if (sender is MenuItem { Tag: Guid or null } item && item.Tag is Guid machineId)
        {
            MachineTargetSwitchRequested?.Invoke(machineId);
        }
        else if (sender is MenuItem { Tag: null })
        {
            MachineTargetSwitchRequested?.Invoke(null);
        }
    }

    private void OnManageMachinesClick(object? sender, RoutedEventArgs e) => ManageMachinesRequested?.Invoke();

    /// <summary>
    /// 程序化重建机器目标菜单（本机 + 机器项 Radio 勾选 + 管理机器入口）并刷新按钮标签。
    /// machineItems 为（id, 名称）对；activeMachineId 为 null 时勾选本机。
    /// </summary>
    public void SetMachineTargets(
        string localLabel,
        IReadOnlyList<(Guid Id, string Name)> machineItems,
        Guid? activeMachineId)
    {
        _suppressMachineTargetEvents = true;
        try
        {
            string activeLabel = localLabel;
            var menu = new ContextMenu();
            var localItem = new MenuItem
            {
                Header = localLabel,
                ToggleType = MenuItemToggleType.Radio,
                IsChecked = activeMachineId is null,
                Tag = null,
                Icon = MenuIcon.Create(Geo.Devices),
            };
            localItem.Click += OnMachineTargetSelectionChanged;
            menu.Items.Add(localItem);
            foreach ((Guid id, string name) in machineItems)
            {
                var item = new MenuItem
                {
                    Header = name,
                    ToggleType = MenuItemToggleType.Radio,
                    IsChecked = id == activeMachineId,
                    Tag = id,
                    Icon = MenuIcon.Create(Geo.Server),
                };
                item.Click += OnMachineTargetSelectionChanged;
                menu.Items.Add(item);
                if (id == activeMachineId)
                {
                    activeLabel = name;
                }
            }

            menu.Items.Add(new Separator());
            var manageItem = new MenuItem
            {
                Header = TryGetString("MachineManage") ?? "管理机器…",
                Icon = MenuIcon.Create(Geo.Settings),
            };
            manageItem.Click += OnManageMachinesClick;
            menu.Items.Add(manageItem);
            // W4 A1：启动形态切换入口（纯远程模式停本机核＋捕获会话；返回本地恢复）
            var modeItem = new MenuItem
            {
                Header = IsDashboardMode
                    ? (TryGetString("RemoteModeExit") ?? "返回本地模式")
                    : (TryGetString("RemoteModeEnter") ?? "纯远程模式"),
                Icon = MenuIcon.Create(Geo.Server),
            };
            modeItem.Click += (_, _) => StartupModeToggleRequested?.Invoke();
            menu.Items.Add(modeItem);
            MachineBtn.ContextMenu = menu;
            MachineBtnLabel.Text = activeLabel;
        }
        finally
        {
            _suppressMachineTargetEvents = false;
        }
    }

    /// <summary>切换器状态点颜色与 tooltip（绿=已连接 / 红=失败 / 蓝=检测中 / 灰=未知或本机）。</summary>
    public void SetMachineStatusDot(string colorHex, string toolTip)
    {
        MachineStatusDot.Fill = new ImmutableSolidColorBrush(Color.Parse(colorHex));
        ToolTip.SetTip(MachineStatusDot, toolTip);
    }

    /// <summary>目标切换中（禁用机器钮及其菜单内的管理入口）。</summary>
    public void SetMachineSwitching(bool switching) => MachineBtn.IsEnabled = !switching;

    /// <summary>远程目标的只读联动（订阅区显示「远程只读」提示；内核动作/守护/SSID 禁用）。</summary>
    public void SetRemoteReadonly(bool isRemote)
    {
        SubscriptionSectionRoot.IsEnabled = !isRemote;
        GuardSettingsRoot.IsEnabled = !isRemote;
        MemoryGuardSettingsRoot.IsEnabled = !isRemote;
        SsidStrategyRoot.IsEnabled = !isRemote;
        RemoteReadonlyHint.IsVisible = isRemote;
        StartCoreButton.IsEnabled = !isRemote;
        StopCoreButton.IsEnabled = !isRemote;
        RestartCoreButton.IsEnabled = !isRemote;
        // W4 A12 换挡：远程目标禁用「本机启停」组、启用「远程 reload/restart」组
        RemoteReloadButton.IsVisible = isRemote;
        RemoteRestartButton.IsVisible = isRemote;
        RemoteReloadButton.IsEnabled = isRemote;
        RemoteRestartButton.IsEnabled = isRemote;
    }

    /// <summary>W4：远程 reload/restart 请求事件（AppHost 订阅走 RequestRemoteCoreActionAsync）。</summary>
    public event Action? RemoteReloadRequested;
    public event Action? RemoteRestartRequested;

    /// <summary>W4 A1：当前是否纯远程模式（驱动机器菜单形态项文案）。</summary>
    public bool IsDashboardMode { get; set; }

    /// <summary>W4 A1：启动形态切换请求（AppHost 走 SetAppModeAsync）。</summary>
    public event Action? StartupModeToggleRequested;

    private void OnRemoteReloadClick(object? sender, RoutedEventArgs e) => RemoteReloadRequested?.Invoke();
    private void OnRemoteRestartClick(object? sender, RoutedEventArgs e) => RemoteRestartRequested?.Invoke();

    // ---- 配置校验失败详情 overlay（IL3QHH，稿 §2.3：全文滚动＋复制详情＋关闭；geo 类附加提示） ----

    /// <summary>唤起详情 overlay（AppHost 校验失败短路时调用；message 已含文件名插值）。</summary>
    public void ShowConfigValidationFailure(string message, string details)
    {
        string normalized = ConfigValidationDetails.Normalize(details);
        ConfigValidationMessage.Text = message;
        ConfigValidationDetailsBox.Text = normalized.Length > 0
            ? normalized
            : TryGetString("ConfigValidationUnknown") ?? "未知错误";
        ConfigValidationGeoHint.IsVisible = ConfigValidationDetails.LooksGeoRelated(normalized);
        ConfigValidationOverlay.IsVisible = true;
    }

    private async void OnConfigValidationCopyClick(object? sender, RoutedEventArgs e)
    {
        try
        {
            if (Clipboard is { } clipboard)
            {
                await clipboard.SetTextAsync(ConfigValidationDetailsBox.Text ?? string.Empty);
                ShowInfoToast(TryGetString("ConfigValidationCopied") ?? "详情已复制到剪贴板", InfoBarSeverity.Success);
            }
            else
            {
                ShowInfoToast(TryGetString("ConfigValidationCopyUnavailable") ?? "剪贴板不可用", InfoBarSeverity.Error);
            }
        }
        catch (Exception error)
        {
            ShowInfoToast(
                string.Format(TryGetString("ConfigValidationCopyFailed") ?? "复制失败：{0}", error.Message),
                InfoBarSeverity.Error);
        }
    }

    private void OnConfigValidationCloseClick(object? sender, RoutedEventArgs e) =>
        ConfigValidationOverlay.IsVisible = false;

    // ---- 各页区块 VM 注入（调用方负责 UI 线程编组） ----

    /// <summary>注入网络页系统代理区块模型。</summary>
    public void SetSystemProxySection(SystemProxySectionViewModel viewModel) =>
        SystemProxySectionRoot.DataContext = viewModel;

    /// <summary>注入网络页代理端口卡模型（核心设置 VM 跨页共享）。</summary>
    public void SetProxyPortsSection(CoreSettingsViewModel viewModel) =>
        ProxyPortsRoot.DataContext = viewModel;

    /// <summary>注入设置页模型（维护/检查更新反馈走 MessageDialog——Avalonia 无 MessageBox）。</summary>
    public void SetSettingsPage(SettingsPageViewModel viewModel)
    {
        _settingsPage = viewModel;
        SettingsRoot.DataContext = viewModel;

        // TL-31（BOSS 定值）：维护/更新反馈改原型 toast（右下角 4s 自动隐藏），不再模态「确定」
        viewModel.MaintenanceFeedback += (message, isError) => Dispatcher.UIThread.Post(() =>
        {
            ShowInfoToast(message, isError ? InfoBarSeverity.Error : InfoBarSeverity.Success);
        });
        viewModel.UpdateCheckCompleted += (message, hasUpdate) => Dispatcher.UIThread.Post(async () =>
        {
            // IL3HVE A11：async lambda 塞进 Post(Action)＝async void 伪装，此前无 catch
            try
            {
                if (hasUpdate)
                {
                    MessageDialogResult choice = await MessageDialog.ShowAsync(
                        this,
                        $"{message}\n{CoreL10n.T("update.dialog_open_release")}",
                        MessageDialogButtons.YesNo);
                    if (choice == MessageDialogResult.Yes)
                    {
                        viewModel.OpenReleasePage();
                    }
                }
                else
                {
                    // TL-31：已是最新 → 右下 toast 4s 自动隐藏（BOSS 指定原型通知样式）
                    ShowInfoToast(message);
                }
            }
            catch (Exception error)
            {
                string failure = Trf("ToastUpdateCheckFailed", error.Message);
                AppendLog(failure);
                ShowInfoToast(failure, InfoBarSeverity.Error);
            }
        });
    }

    /// <summary>注入网络页 SSID 策略区模型。</summary>
    public void SetSsidStrategySection(SsidStrategySectionViewModel viewModel) =>
        SsidStrategyRoot.DataContext = viewModel;

    private void OnSsidBindCurrentClick(object? sender, RoutedEventArgs e)
    {
        if (SsidStrategyRoot.DataContext is SsidStrategySectionViewModel viewModel)
        {
            viewModel.RequestBindCurrent();
        }
    }

    private void OnSsidUnbindClick(object? sender, RoutedEventArgs e)
    {
        if (sender is Control { DataContext: SsidBindingRowViewModel row }
            && SsidStrategyRoot.DataContext is SsidStrategySectionViewModel viewModel)
        {
            viewModel.RequestRemove(row.Ssid);
        }
    }

    /// <summary>注入网络页服务连通性区块模型（名称/URL 输入框回车即确认）。</summary>
    public void SetServiceChecksSection(ServiceChecksSectionViewModel viewModel)
    {
        ServiceChecksSectionRoot.DataContext = viewModel;
    }

    private void OnServiceCheckBoxKeyDown(object? sender, KeyEventArgs e)
    {
        if (e.Key == Key.Enter
            && ServiceChecksSectionRoot.DataContext is ServiceChecksSectionViewModel viewModel)
        {
            viewModel.ConfirmDraft();
            e.Handled = true;
        }
    }

    /// <summary>注入网络页内网前置代理区块模型（提交语义：回车/失焦回写并 Commit）。
    /// WPF 版手工双向同步平移——Avalonia PasswordBox 无绑定事件等价物，密码框改
    /// TextBox+PasswordChar（自绘模板同源，显示遮蔽等价）。</summary>
    public void SetCorpProxySection(CorpProxySectionViewModel viewModel)
    {
        CorpProxySectionRoot.DataContext = viewModel;

        CorpHostBox.Text = viewModel.Host;
        CorpPortBox.Text = viewModel.PortText;
        CorpUserBox.Text = viewModel.Username;
        CorpPassBox.Text = viewModel.Password;

        viewModel.PropertyChanged += OnCorpViewModelPropertyChanged;

        CorpHostBox.LostFocus += (_, _) => CommitCorpHost(viewModel);
        CorpUserBox.LostFocus += (_, _) => CommitCorpUser(viewModel);
        CorpPassBox.LostFocus += (_, _) => CommitCorpPass(viewModel);
        CorpPortBox.LostFocus += (_, _) => viewModel.Commit();
        CorpHostBox.KeyDown += (_, e) => OnCorpEnter(e, () => CommitCorpHost(viewModel));
        CorpUserBox.KeyDown += (_, e) => OnCorpEnter(e, () => CommitCorpUser(viewModel));
        CorpPassBox.KeyDown += (_, e) => OnCorpEnter(e, () => CommitCorpPass(viewModel));
        CorpPortBox.KeyDown += (_, e) => OnCorpEnter(e, viewModel.Commit);
        CorpPortBox.TextChanged += (_, _) => viewModel.PortText = CorpPortBox.Text;
        CorpHostBox.TextChanged += (_, _) => viewModel.Host = CorpHostBox.Text;
        CorpUserBox.TextChanged += (_, _) => viewModel.Username = CorpUserBox.Text;
        CorpPassBox.TextChanged += (_, _) => viewModel.Password = CorpPassBox.Text;
    }

    private void OnCorpViewModelPropertyChanged(object? sender, PropertyChangedEventArgs e)
    {
        if (sender is not CorpProxySectionViewModel viewModel)
        {
            return;
        }

        switch (e.PropertyName)
        {
            case nameof(viewModel.Host):
                CorpHostBox.Text = viewModel.Host;
                break;
            case nameof(viewModel.Port):
                CorpPortBox.Text = viewModel.PortText;
                break;
            case nameof(viewModel.Username):
                CorpUserBox.Text = viewModel.Username;
                break;
            case nameof(viewModel.Password):
                CorpPassBox.Text = viewModel.Password;
                break;
        }
    }

    private static void OnCorpEnter(KeyEventArgs e, Action commit)
    {
        if (e.Key == Key.Enter)
        {
            commit();
        }
    }

    private void CommitCorpHost(CorpProxySectionViewModel viewModel)
    {
        viewModel.Host = CorpHostBox.Text ?? string.Empty;
        viewModel.Commit();
    }

    private void CommitCorpUser(CorpProxySectionViewModel viewModel)
    {
        viewModel.Username = CorpUserBox.Text ?? string.Empty;
        viewModel.Commit();
    }

    private void CommitCorpPass(CorpProxySectionViewModel viewModel)
    {
        viewModel.Password = CorpPassBox.Text ?? string.Empty;
        viewModel.Commit();
    }

    /// <summary>注入代理守护设置区模型。</summary>
    public void SetGuardSettings(ProxyGuardSettingsViewModel viewModel) =>
        GuardSettingsRoot.DataContext = viewModel;

    /// <summary>注入内核内存守护设置区模型（IL3QHI）。</summary>
    public void SetMemoryGuardSettings(MemoryGuardSettingsViewModel viewModel) =>
        MemoryGuardSettingsRoot.DataContext = viewModel;

    // ---- 代理页（批3 子批 B：FR-P01-26；三个子 VM 分区注入，工具栏 TUN 区与分组区共用页面 VM） ----

    private ProxyPageViewModel? _proxyPage;
    private ProxyProvidersSectionViewModel? _providersSection;

    /// <summary>注入代理页模型（分组区 + 工具栏模式段）。</summary>
    public void SetProxyPage(ProxyPageViewModel viewModel)
    {
        _proxyPage = viewModel;
        ProxyGroupsRoot.DataContext = viewModel;
        ProxyToolbarRoot.DataContext = viewModel;
    }

    /// <summary>注入订阅源区模型。</summary>
    public void SetProxyProvidersSection(ProxyProvidersSectionViewModel viewModel)
    {
        _providersSection = viewModel;
        ProxyProvidersRoot.DataContext = viewModel;
    }

    /// <summary>注入规则页模型（列表+过滤+统计）。</summary>
    public void SetRulesPage(RulesPageViewModel viewModel) => RulesPageRoot.DataContext = viewModel;

    /// <summary>注入规则覆写卡模型。</summary>
    public void SetRuleOverride(RuleOverrideViewModel viewModel) => RuleOverrideRoot.DataContext = viewModel;

    /// <summary>注入日志页模型。</summary>
    public void SetLogsPage(LogsPageViewModel viewModel)
    {
        LogsPageRoot.DataContext = viewModel;
        // TL-99：新日志前插后补偿滚动偏移（视口锚住原行）——用户不在顶部时 offset+=前插行高，
        // 抵消前插下顶致「反向/拉不到顶」；在顶部(offset=0)保持看最新
        viewModel.LivePrepended += count =>
        {
            if (count <= 0)
            {
                return;
            }

            Vector off = LogTableScroll.Offset;
            if (off.Y > 0)
            {
                LogTableScroll.Offset = new Vector(off.X, off.Y + count * 31);
            }
        };
    }

    /// <summary>复制全部日志（FR-L06：当前可见行拼接进剪贴板）。</summary>
    private async void OnCopyAllLogsClick(object? sender, RoutedEventArgs e)
    {
        // IL3HVE A3：此前无 catch，且复制失败/剪贴板不可用仍弹「已复制」
        try
        {
            if (LogsPageRoot.DataContext is not LogsPageViewModel vm || vm.VisibleLogs.Count == 0)
            {
                return;
            }

            string text = string.Join("\n", vm.VisibleLogs.Select(entry => FormatLogLine(entry)));
            if (await CopyTextToClipboardAsync(text))
            {
                ShowInfoToast(
                    (TryGetString("ToastCopiedLogs") ?? "已复制 {0} 条日志").Replace("{0}", vm.VisibleLogs.Count.ToString()),
                    InfoBarSeverity.Success);
            }
            else
            {
                ShowCopyFailure(null);
            }
        }
        catch (Exception error)
        {
            ShowCopyFailure(error.Message);
        }
    }

    // ---- 页面行右键菜单（E-2：原型 ctxItems 四类；菜单项 DataContext=行 VM） ----

    /// <summary>节点行右键「复制节点名」（原型 kbd Ctrl+C）。</summary>
    private async void OnCopyNodeNameClick(object? sender, RoutedEventArgs e)
    {
        // IL3HVE A4
        try
        {
            if ((sender as MenuItem)?.DataContext is ProxyNodeViewModel node)
            {
                if (await CopyTextToClipboardAsync(node.Name))
                {
                    ShowInfoToast(TryGetString("ToastCopiedNodeName") ?? "已复制节点名", InfoBarSeverity.Success);
                }
                else
                {
                    ShowCopyFailure(null);
                }
            }
        }
        catch (Exception error)
        {
            ShowCopyFailure(error.Message);
        }
    }

    /// <summary>连接行右键「复制 host」（FR-M28）。</summary>
    private async void OnCopyConnHostClick(object? sender, RoutedEventArgs e)
    {
        // IL3HVE A5
        try
        {
            if ((sender as MenuItem)?.DataContext is ConnectionRowViewModel row)
            {
                if (await CopyTextToClipboardAsync(row.Host))
                {
                    ShowInfoToast((TryGetString("ToastCopiedHost") ?? "已复制 host") + " · " + row.Host, InfoBarSeverity.Success);
                }
                else
                {
                    ShowCopyFailure(null);
                }
            }
        }
        catch (Exception error)
        {
            ShowCopyFailure(error.Message);
        }
    }

    /// <summary>连接行右键「复制连接 ID」（FR-M28）。</summary>
    private async void OnCopyConnIdClick(object? sender, RoutedEventArgs e)
    {
        // IL3HVE A6
        try
        {
            if ((sender as MenuItem)?.DataContext is ConnectionRowViewModel row)
            {
                if (await CopyTextToClipboardAsync(row.Id))
                {
                    ShowInfoToast(TryGetString("ToastCopiedConnId") ?? "已复制连接 ID", InfoBarSeverity.Success);
                }
                else
                {
                    ShowCopyFailure(null);
                }
            }
        }
        catch (Exception error)
        {
            ShowCopyFailure(error.Message);
        }
    }

    /// <summary>日志行右键「复制消息」（FR-M31）。</summary>
    private async void OnCopyLogMessageClick(object? sender, RoutedEventArgs e)
    {
        // IL3HVE A7
        try
        {
            if ((sender as MenuItem)?.DataContext is LogEntryViewModel entry)
            {
                if (await CopyTextToClipboardAsync(entry.Message))
                {
                    ShowInfoToast(TryGetString("ToastCopiedLogMessage") ?? "已复制日志消息", InfoBarSeverity.Success);
                }
                else
                {
                    ShowCopyFailure(null);
                }
            }
        }
        catch (Exception error)
        {
            ShowCopyFailure(error.Message);
        }
    }

    /// <summary>日志行右键「复制整行」（FR-M31：四列 join 空格，同「复制全部」行格式）。</summary>
    private async void OnCopyLogLineClick(object? sender, RoutedEventArgs e)
    {
        // IL3HVE A8
        try
        {
            if ((sender as MenuItem)?.DataContext is LogEntryViewModel entry)
            {
                if (await CopyTextToClipboardAsync(FormatLogLine(entry)))
                {
                    ShowInfoToast(TryGetString("ToastCopiedLogLine") ?? "已复制整行日志", InfoBarSeverity.Success);
                }
                else
                {
                    ShowCopyFailure(null);
                }
            }
        }
        catch (Exception error)
        {
            ShowCopyFailure(error.Message);
        }
    }

    private static string FormatLogLine(LogEntryViewModel entry) =>
        $"{entry.Timestamp} {entry.Source} {entry.Level} {entry.Message}";

    /// <summary>复制进剪贴板（IL3HVE：返回是否真复制成功——剪贴板不可用曾静默 no-op 后仍弹成功 toast）。</summary>
    private async Task<bool> CopyTextToClipboardAsync(string text)
    {
        if (TopLevel.GetTopLevel(this)?.Clipboard is { } clipboard)
        {
            Services.AsyncFaultInjector.Throw("clipboard");   // H5②：A3~A8 剪贴板占用同效注入
            await clipboard.SetTextAsync(text);
            return true;
        }

        return false;
    }

    /// <summary>IL3HVE：复制失败反馈（失败语义 + 日志页；detail 为 null＝剪贴板不可用）。</summary>
    private void ShowCopyFailure(string? detail)
    {
        string message = detail is null ? Trf("ToastCopyUnavailable") : Trf("ToastCopyFailed", detail);
        Services.SafeUi.Fail(message, AppendLog, ShowInfoToast);
    }

    /// <summary>文案解析 + 插值（缺失回退键名，不硬编码文案）。
    /// 失败反馈通道自身必须永不抛：模板非法时退回模板，不抛 FormatException。</summary>
    private static string Trf(string key, params object?[] args)
    {
        string template = TryGetString(key) ?? key;
        try
        {
            return string.Format(template, args);
        }
        catch (FormatException)
        {
            return template;
        }
    }

    /// <summary>注入连接页模型。</summary>
    public void SetConnectionsPage(ConnectionsPageViewModel viewModel) => ConnectionsPageRoot.DataContext = viewModel;

    // ---- 连接页悬停暂停重排（FR-C12：指针在列表上时已显示行保持位置） ----

    private void OnConnListPointerEntered(object? sender, global::Avalonia.Input.PointerEventArgs e) =>
        SetConnReorderingPaused(true);

    private void OnConnListPointerExited(object? sender, global::Avalonia.Input.PointerEventArgs e) =>
        SetConnReorderingPaused(false);

    private void SetConnReorderingPaused(bool paused)
    {
        if (ConnectionsPageRoot.DataContext is ConnectionsPageViewModel vm)
        {
            vm.IsReorderingPaused = paused;
        }
    }

    /// <summary>注入 TUN 快捷区模型（代理页工具栏；开关/stack 上抛事件由 App 层接线）。</summary>
    public void SetTunSection(TunSectionViewModel viewModel) => TunSectionRoot.DataContext = viewModel;

    /// <summary>W7：进程覆写 section 注入（DataContext 一行式，同 SetTunSection 定式）。</summary>
    public void SetProcessSection(ProcessOverridesViewModel viewModel) => ProcessSectionRoot.DataContext = viewModel;

    private ProcessOverridesViewModel? ProcessSection => ProcessSectionRoot.DataContext as ProcessOverridesViewModel;

    private async void OnProcessRefreshChoicesClick(object? sender, RoutedEventArgs e)
    {
        if (ProcessSection is not { } vm || vm.IsRefreshing)
        {
            return;
        }

        vm.IsRefreshing = true;
        ProcessRefreshBtn.Content = TryGetString("ProcessRefreshing") ?? "刷新中…";
        var watch = System.Diagnostics.Stopwatch.StartNew();
        try
        {
            if (vm.EnumerateProcesses is { } enumerate)
            {
                IReadOnlyList<ProcessChoiceViewModel> list = await Task.Run(() => enumerate());
                vm.SetChoices(list);
            }

            // 枚举极快时 busy 态不足一帧、用户无感（BOSS：以为没点上连点）——保底可见 400ms 再恢复
            int remain = 400 - (int)watch.ElapsedMilliseconds;
            if (remain > 0)
            {
                await Task.Delay(remain);
            }
        }
        finally
        {
            vm.IsRefreshing = false;
            ProcessRefreshBtn.Content = TryGetString("ProcessRefreshChoices") ?? "刷新进程";
        }
    }

    private void OnProcessToggleAddingClick(object? sender, RoutedEventArgs e)
    {
        if (ProcessSection is { } vm)
        {
            vm.IsAdding = true;
        }
    }

    private void OnProcessCancelAddingClick(object? sender, RoutedEventArgs e)
    {
        if (ProcessSection is { } vm)
        {
            vm.IsAdding = false;
        }
    }

    private async void OnProcessAddEntryClick(object? sender, RoutedEventArgs e)
    {
        if (ProcessSection is not { } vm)
        {
            return;
        }

        bool promptEnable = vm.ShouldPromptEnableOnAdd;
        if (vm.SelectedChoice is { } choice)
        {
            vm.AddEntry(ProcessKinds.Path, choice.Path, "DIRECT", choice.Path);
        }
        else
        {
            vm.AddEntry(ProcessKinds.Name, "", "DIRECT");
        }

        vm.IsAdding = false;
        await MaybePromptEnableAsync(vm, promptEnable);
    }

    /// <summary>点开可搜索下拉弹层并聚焦内嵌搜索框（搜索在列表内，对齐通用下拉搜索交互）。</summary>
    private void OnProcessPickerOpenClick(object? sender, RoutedEventArgs e)
    {
        ProcessPickerPopup.IsOpen = true;
        Dispatcher.UIThread.Post(() => ProcessSearchBox.Focus(), DispatcherPriority.Input);
    }

    /// <summary>首条规则且覆写关闭时提示开启（对齐 Mac ProcessPanel.firstAdd：同时开启进程覆写？仅规则模式生效）。</summary>
    private async Task MaybePromptEnableAsync(ProcessOverridesViewModel vm, bool prompt)
    {
        if (!prompt)
        {
            return;
        }

        MessageDialogResult result = await MessageDialog.ShowAsync(
            this, Trf("ProcessEnablePrompt"), MessageDialogButtons.YesNo,
            Trf("ProcessEnable"), Trf("ProcessKeepOff"));
        if (result == MessageDialogResult.Yes)
        {
            vm.Enabled = true;
        }
    }

    private void OnProcessRemoveEntryClick(object? sender, RoutedEventArgs e)
    {
        if (ProcessSection is { } vm && (sender as Button)?.Tag is Guid id)
        {
            vm.RemoveEntry(id);
        }
    }

    private void OnProcessSaveClick(object? sender, RoutedEventArgs e) => _ = ProcessSection?.SaveAsync();

    /// <summary>W7：从本地磁盘浏览程序路径添加覆写（对齐 Mac ProcessChoices.installed 本地能力，不只运行中进程）。</summary>
    private async void OnProcessBrowseLocalClick(object? sender, RoutedEventArgs e)
    {
        if (ProcessSection is not { } vm)
        {
            return;
        }

        try
        {
            var pickerOptions = new FilePickerOpenOptions
            {
                Title = Trf("ProcessBrowseLocalDialogTitle"),
                AllowMultiple = false,
                FileTypeFilter = new[]
                {
                    new FilePickerFileType("Programs") { Patterns = new[] { "*.exe" } },
                    FilePickerFileTypes.All,
                },
            };
            IReadOnlyList<IStorageFile> files = await StorageProvider.OpenFilePickerAsync(pickerOptions);
            if (files.Count > 0 && files[0].TryGetLocalPath() is { } path)
            {
                bool promptEnable = vm.ShouldPromptEnableOnAdd;
                vm.AddEntry(ProcessKinds.Path, path, "DIRECT", path);
                vm.IsAdding = false;
                await MaybePromptEnableAsync(vm, promptEnable);
            }
        }
        catch (Exception error)
        {
            string message = Trf("ToastProcessPickerFailed", error.Message);
            AppendLog(message);
            ShowInfoToast(message, InfoBarSeverity.Error);
        }
    }

    // 模式三选（FR-P01）：Radio 选中态绑定 VM 计算属性，点击经 ApplyMode 即时 PATCH
    private void OnModeRuleClick(object? sender, RoutedEventArgs e) => _proxyPage?.ApplyMode("rule");
    private void OnModeGlobalClick(object? sender, RoutedEventArgs e) => _proxyPage?.ApplyMode("global");
    private void OnModeDirectClick(object? sender, RoutedEventArgs e) => _proxyPage?.ApplyMode("direct");

    /// <summary>复制命令菜单（FR-P02-04+必补⑫）：三项经 CopyProxyCommandRequested 上抛 App 层。</summary>
    private void OnCopyCommandClick(object? sender, RoutedEventArgs e)
    {
        // 延迟开菜单：同次点击的抬起会被当「菜单外点击」当即关闭（应用菜单同坑）
        if (CopyCommandButton.ContextMenu is { } menu)
        {
            CopyCmdPrompt.Header = TryGetString("ProxyCopyCmdPrompt");
            CopyCmdPowershell.Header = TryGetString("ProxyCopyCmdPowershell");
            CopyCmdBash.Header = TryGetString("ProxyCopyCmdBash");
            Dispatcher.UIThread.Post(() => menu.Open(CopyCommandButton), DispatcherPriority.Input);
        }
    }

    private void OnCopyCommandVariantClick(object? sender, RoutedEventArgs e) =>
        CopyProxyCommandRequested?.Invoke(sender == CopyCmdPowershell ? "powershell" : sender == CopyCmdBash ? "bash" : "cmd");

    /// <summary>E5（§13.4）：取证复制命令菜单须执行与点击同款的三项 Header 赋值（点击时才赋值，
    /// 离屏直接 Open 会三项无文字）。供 VisualDumpRunner 在 Open 前调用。</summary>
    internal void PrepareCopyCommandMenuForDump()
    {
        CopyCmdPrompt.Header = TryGetString("ProxyCopyCmdPrompt");
        CopyCmdPowershell.Header = TryGetString("ProxyCopyCmdPowershell");
        CopyCmdBash.Header = TryGetString("ProxyCopyCmdBash");
    }

    private void OnProvZoneCaretClick(object? sender, RoutedEventArgs e)
    {
        if (_providersSection is { } providers)
        {
            providers.IsCollapsed = !providers.IsCollapsed;
        }
    }

    private void OnGroupZoneCaretClick(object? sender, RoutedEventArgs e)
    {
        if (_proxyPage is { } page)
        {
            page.IsGroupsCollapsed = !page.IsGroupsCollapsed;
        }
    }

    /// <summary>分组卡折叠箭头（FR-P21；行级状态不回服务端）。TL-70 手风琴：展开某组时收起其余组。</summary>
    private void OnGroupCaretClick(object? sender, RoutedEventArgs e)
    {
        if ((sender as Button)?.DataContext is ProxyGroupViewModel group)
        {
            ToggleGroupExpanded(group);
        }
    }

    /// <summary>TL-74：点分组头整行即展开/收起（不必点小 caret）；点在按钮（caret/测本组）上交给按钮自身避免双触发。</summary>
    private void OnGroupHeadPointerPressed(object? sender, PointerPressedEventArgs e)
    {
        if (sender is not Border head || head.DataContext is not ProxyGroupViewModel group)
        {
            return;
        }
        if (!e.GetCurrentPoint(head).Properties.IsLeftButtonPressed)
        {
            return;
        }
        for (Visual? v = e.Source as Visual; v != null && v != head; v = v.GetVisualParent())
        {
            if (v is Button)
            {
                return;
            }
        }
        ToggleGroupExpanded(group);
    }

    private void ToggleGroupExpanded(ProxyGroupViewModel group)
    {
        if (!group.IsExpanded && _proxyPage is { } page)
        {
            foreach (ProxyGroupViewModel other in page.Groups)
            {
                if (!ReferenceEquals(other, group))
                {
                    other.IsExpanded = false;
                }
            }
        }
        group.IsExpanded = !group.IsExpanded;
    }

    /// <summary>TL-76：双击节点行切换生效节点（单击/展开不切换防误触；高亮随 VM 当前节点）。</summary>
    private void OnNodeRowDoubleTapped(object? sender, TappedEventArgs e)
    {
        if ((sender as Border)?.DataContext is ProxyNodeViewModel node)
        {
            e.Handled = true;
            _proxyPage?.SwitchNodeCommand.Execute(node);
        }
    }

    /// <summary>TL-76：右键「切换到此节点」菜单切换生效节点（明确切换 affordance）。</summary>
    private void OnSwitchNodeFromMenuClick(object? sender, RoutedEventArgs e)
    {
        if ((sender as MenuItem)?.DataContext is ProxyNodeViewModel node)
        {
            _proxyPage?.SwitchNodeCommand.Execute(node);
        }
    }

    /// <summary>TL-83：右键记录菜单开启行（popup 捕获指针后行 :pointerover 失效，hover 面按 VM 态保持）。</summary>
    private void OnNodeListContextRequested(object? sender, ContextRequestedEventArgs e)
    {
        for (Visual? v = e.Source as Visual; v != null; v = v.GetVisualParent())
        {
            if (v is ListBoxItem { DataContext: ProxyNodeViewModel node })
            {
                if (_proxyPage is { } page)
                {
                    page.MenuOpenNodeName = node.Name;
                }
                return;
            }
            if (v is ListBox)
            {
                return;
            }
        }
    }

    /// <summary>TL-83：菜单收起（含点外/Escape/选命令）清开启态。</summary>
    private void OnNodeMenuClosing(object? sender, CancelEventArgs e)
    {
        if (_proxyPage is { } page)
        {
            page.MenuOpenNodeName = null;
        }
    }

    /// <summary>空态引导启动内核（FR-P25：内核未运行形态）。</summary>
    private void OnCoreGuideStartClick(object? sender, RoutedEventArgs e) => CoreStartRequested?.Invoke();

    /// <summary>追加一行运行日志（日志页归 3c 前先落 FatalLog 通道，AppHost 侧持续可写）。</summary>
    public void AppendLog(string line) => FatalLog.Info($"[app] {line}");
}

/// <summary>InfoBar 语义档（规格 §7：Informational/Success/Warning/Error，视觉骑 infobar 四档与 ico 配色类）。</summary>
public enum InfoBarSeverity
{
    Informational,
    Success,
    Warning,
    Error,
}
