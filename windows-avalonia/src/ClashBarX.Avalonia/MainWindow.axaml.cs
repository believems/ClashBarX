using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.Linq;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Media;
using Avalonia.Media.Immutable;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using ClashBarX.Avalonia.Services;
using ClashBarX.Avalonia.ViewModels;
using ClashBarX.Core.L10n;
using ClashBarX.Core.Updates;

namespace ClashBarX.Avalonia;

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

    /// <summary>请求导入订阅（参数为 URL 文本）。</summary>
    public event Action<string>? SubscriptionImportRequested;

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

    /// <summary>用户请求打开控制器 WebUI（源：openControllerWebUI）。</summary>
    public event Action? OpenWebUIRequested;

    /// <summary>状态栏右下角版本项打开发布页（参数为发版页 URL）。</summary>
    public event Action<string>? StatusStripReleaseOpenRequested;

    /// <summary>主 tab 选择变化（App 层在 UI 线程上缓存各页可见性）。</summary>
    public event EventHandler? TabSelectionChanged;

    /// <summary>请求打开「关于」内容（应用菜单；关于窗归子批 3c）。</summary>
    public event Action? AppAboutRequested;

    /// <summary>请求检查应用更新（应用菜单；App 层触发设置页检查命令并滚到维护卡）。</summary>
    public event Action? AppCheckUpdateRequested;

    public MainWindow()
    {
        InitializeComponent();

        // 只认 TabControl 自身的选择变化：ComboBox/ListBox 的 SelectionChanged 是路由事件，
        // 会沿视觉树冒泡到这里的订阅者——若一并视作切页，会与规则页刷新形成自续回环（WPF 真机
        // 实测每秒约 120 次、调度队列积压致 UI 假死；Avalonia 同为冒泡路由，过滤必须保留）。
        MainTabs.SelectionChanged += (_, e) =>
        {
            if (ReferenceEquals(e.Source, MainTabs))
            {
                TabSelectionChanged?.Invoke(this, EventArgs.Empty);
            }
        };
        ConfigFilesBox.SelectionChanged += (_, _) => RefreshSubscriptionActionState();
        SubscriptionUrlBox.TextChanged += (_, _) => RefreshImportActionState();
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

    /// <summary>托盘菜单「退出」：放行 Closing 后走 Shutdown。</summary>
    public void RequestExit()
    {
        _allowExit = true;
        RequestShutdown();
    }

    private void RequestShutdown()
    {
        if (Application.Current?.ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop)
        {
            desktop.Shutdown();
        }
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

    // ---- 自绘标题栏窗控（拖动移窗/最小化/关闭；窗口固定尺寸，不提供最大化） ----

    private void OnTitleBarPointerPressed(object? sender, PointerPressedEventArgs e)
    {
        if (e.GetCurrentPoint(this).Properties.IsLeftButtonPressed)
        {
            BeginMoveDrag(e);
        }
    }

    private void OnMinimizeClick(object? sender, RoutedEventArgs e) => WindowState = WindowState.Minimized;

    private void OnCloseClick(object? sender, RoutedEventArgs e) => Close();   // OnClosing 取消并隐藏（托盘常驻）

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
    }

    /// <summary>互斥内核按钮（未运行=启动单项；运行中=停止+重启）。</summary>
    public void SetCoreRunning(bool running)
    {
        StartCoreButton.IsVisible = !running;
        StopCoreButton.IsVisible = running;
        RestartCoreButton.IsVisible = running;
    }

    /// <summary>内核状态点颜色（绿=运行+API 正常 / 黄=API 未就绪 / 灰=未运行）。</summary>
    public void SetCoreStatusDot(string colorHex) =>
        CoreStatusDot.Fill = new ImmutableSolidColorBrush(Color.Parse(colorHex));

    private void OnCoreStartClick(object? sender, RoutedEventArgs e) => CoreStartRequested?.Invoke();

    private void OnCoreStopClick(object? sender, RoutedEventArgs e) => CoreStopRequested?.Invoke();

    private void OnCoreRestartClick(object? sender, RoutedEventArgs e) => CoreRestartRequested?.Invoke();

    // ---- 底部状态栏 ----

    /// <summary>底部状态栏速率段（traffic WS 流，3c 接线）。</summary>
    public void SetStatusRate(string text) => StatusStripRate.Text = text;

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
            ToolTip.SetTip(StatusStripVersionUpdate, CoreL10n.T("statusbar.version_update_help", update.DisplayVersion));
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

    // ---- tab 切换辅助 ----

    /// <summary>切换到网络页（订阅区在此页；「去导入」引导的落点）。</summary>
    public void SelectNetworkTab() => MainTabs.SelectedIndex = 4;

    /// <summary>切到设置页并滚动到维护卡（应用菜单「检查更新」的落点——「检查中…」即时可见）。</summary>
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
    public void SetConfigFiles(IReadOnlyList<string> fileNames, string? selected, IReadOnlySet<string>? mergePersonalized = null)
    {
        var items = new List<ListBoxItem>();
        ListBoxItem? activeItem = null;
        foreach (string name in fileNames)
        {
            bool personalized = mergePersonalized?.Contains(name) == true;
            var item = new ListBoxItem
            {
                Content = personalized
                    ? (name == selected ? $"{name}  ✓  ◈" : $"{name}  ◈")
                    : (name == selected ? $"{name}  ✓" : name),
                Tag = name,
            };
            if (personalized)
            {
                ToolTip.SetTip(item, CoreL10n.T("merge.badge"));
            }

            item.ContextMenu = BuildConfigItemMenu(name);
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

    /// <summary>订阅列表项右键菜单：「个性化…」打开合并覆写编辑窗（编辑窗归子批 3c）。</summary>
    private ContextMenu BuildConfigItemMenu(string fileName)
    {
        var personalize = new MenuItem();
        if (Application.Current?.TryGetResource("NetworkSubscriptionPersonalize", null, out object? label) is true
            && label is string labelText)
        {
            personalize.Header = labelText;
        }

        personalize.Click += (_, _) => ConfigPersonalizeRequested?.Invoke(fileName);
        var menu = new ContextMenu();
        menu.Items.Add(personalize);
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

        SubscriptionImportRequested?.Invoke(url);
    }

    /// <summary>导入本地文件（StorageProvider 文件选择器——WPF OpenFileDialog 的 Avalonia 对应）。</summary>
    private async void OnImportLocalClick(object? sender, RoutedEventArgs e)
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
        IReadOnlyList<IStorageFile> files = await StorageProvider.OpenFilePickerAsync(pickerOptions);
        if (files.Count > 0 && files[0].TryGetLocalPath() is { } path)
        {
            LocalImportRequested?.Invoke(path);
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

    // ---- 远程机器切换器 ----

    private void OnMachineTargetSelectionChanged(object? sender, SelectionChangedEventArgs e)
    {
        if (_suppressMachineTargetEvents)
        {
            return;
        }

        if (MachineTargetSelector.SelectedItem is ComboBoxItem item)
        {
            // Tag 为装箱 Guid（机器项）或 null（本机项）
            Guid? machineId = item.Tag is Guid id ? id : null;
            MachineTargetSwitchRequested?.Invoke(machineId);
        }
    }

    private void OnManageMachinesClick(object? sender, RoutedEventArgs e) => ManageMachinesRequested?.Invoke();

    /// <summary>
    /// 程序化重建目标下拉（本机 + 机器项）并选中当前目标（不回环触发切换事件）。
    /// machineItems 为（id, 名称）对；activeMachineId 为 null 时选本机。
    /// </summary>
    public void SetMachineTargets(
        string localLabel,
        IReadOnlyList<(Guid Id, string Name)> machineItems,
        Guid? activeMachineId)
    {
        _suppressMachineTargetEvents = true;
        try
        {
            var items = new List<ComboBoxItem>();
            var localItem = new ComboBoxItem { Content = localLabel, Tag = (Guid?)null };
            items.Add(localItem);
            ComboBoxItem? activeItem = localItem;
            foreach ((Guid id, string name) in machineItems)
            {
                var item = new ComboBoxItem { Content = name, Tag = (Guid?)id };
                items.Add(item);
                if (id == activeMachineId)
                {
                    activeItem = item;
                }
            }

            MachineTargetSelector.ItemsSource = items;
            MachineTargetSelector.SelectedItem = activeItem;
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

    /// <summary>目标切换中（禁用下拉与管理入口）。</summary>
    public void SetMachineSwitching(bool switching)
    {
        MachineTargetSelector.IsEnabled = !switching;
        ManageMachinesButton.IsEnabled = !switching;
    }

    /// <summary>远程目标的只读联动（订阅区显示「远程只读」提示；内核动作/守护/SSID 禁用）。</summary>
    public void SetRemoteReadonly(bool isRemote)
    {
        SubscriptionSectionRoot.IsEnabled = !isRemote;
        GuardSettingsRoot.IsEnabled = !isRemote;
        SsidStrategyRoot.IsEnabled = !isRemote;
        RemoteReadonlyHint.IsVisible = isRemote;
        StartCoreButton.IsEnabled = !isRemote;
        StopCoreButton.IsEnabled = !isRemote;
        RestartCoreButton.IsEnabled = !isRemote;
    }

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

        viewModel.MaintenanceFeedback += (message, isError) => Dispatcher.UIThread.Post(async () =>
        {
            await MessageDialog.ShowAsync(this, message, MessageDialogButtons.Ok);
        });
        viewModel.UpdateCheckCompleted += (message, hasUpdate) => Dispatcher.UIThread.Post(async () =>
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
                await MessageDialog.ShowAsync(this, message, MessageDialogButtons.Ok);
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
        viewModel.Host = CorpHostBox.Text;
        viewModel.Commit();
    }

    private void CommitCorpUser(CorpProxySectionViewModel viewModel)
    {
        viewModel.Username = CorpUserBox.Text;
        viewModel.Commit();
    }

    private void CommitCorpPass(CorpProxySectionViewModel viewModel)
    {
        viewModel.Password = CorpPassBox.Text;
        viewModel.Commit();
    }

    /// <summary>注入代理守护设置区模型。</summary>
    public void SetGuardSettings(ProxyGuardSettingsViewModel viewModel) =>
        GuardSettingsRoot.DataContext = viewModel;

    /// <summary>追加一行运行日志（日志页归 3c 前先落 FatalLog 通道，AppHost 侧持续可写）。</summary>
    public void AppendLog(string line) => FatalLog.Info($"[app] {line}");
}
