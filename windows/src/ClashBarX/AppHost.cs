using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Diagnostics;
using System.Diagnostics.CodeAnalysis;
using System.Security.Principal;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Threading;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Threading;
using ClashBarX.Interop;
using ClashBarX.Persistence;
using ClashBarX.Services;
using ClashBarX.ViewModels;
using ClashBarX.Core.Config;
using ClashBarX.Core.Connections;
using ClashBarX.Core.CorpProxy;
using ClashBarX.Core.Json;
using ClashBarX.Core.L10n;
using ClashBarX.Core.Logging;
using ClashBarX.Core.Maintenance;
using ClashBarX.Core.MemoryGuard;
using ClashBarX.Core.Models;
using ClashBarX.Core.Mihomo;
using ClashBarX.Core.Overrides;
using ClashBarX.Core.Proxies;
using ClashBarX.Core.Rules;
using ClashBarX.Core.ProxyGuard;
using ClashBarX.Core.Remote;
using ClashBarX.Core.Runtime;
using ClashBarX.Core.ServiceChecks;
using ClashBarX.Core.Ssid;
using ClashBarX.Core.Streams;
using ClashBarX.Core.Subscriptions;
using ClashBarX.Core.SystemProxy;
using ClashBarX.Core.Tun;
using ClashBarX.Core.Updates;
using ClashBarX.Core.WebUI;

namespace ClashBarX;

/// <summary>
/// 应用装配根（源：WPF App.xaml.cs 3636 行的批3a 作用域平移——设置/网络两页与全壳服务链）。
/// 启动序列对齐 WPF：进程/订阅/合并服务就绪 → 主窗与托盘 → 启动恢复求值 → 自动拉内核 →
/// API 轮询 → 系统代理/SSID/服务连通性/守护/设置各装配 → 配置目录监视。代理/规则/连接/日志
/// 四页与 WS 流归子批 3b/3c。Dispatcher.BeginInvoke 一律改 Dispatcher.UIThread.Post。
/// </summary>
internal sealed partial class AppHost : IDisposable
{
    /// <summary>MVP 默认控制器地址（与 WPF 版同一常量）。</summary>
    private const string DefaultController = "127.0.0.1:9090";

    /// <summary>订阅下载 UA 的缺省内核版本（源：defaultMihomoVersionForUserAgent）。</summary>
    private const string DefaultMihomoVersionForUserAgent = "v1.19.27";

    /// <summary>静默启动参数（开机自启命令携带，只进托盘不弹主窗）。</summary>
    private const string MinimizedArgument = "--minimized";

    private static readonly TimeSpan ForegroundPollInterval = TimeSpan.FromSeconds(4);
    private static readonly TimeSpan BackgroundPollInterval = TimeSpan.FromSeconds(12);

    private readonly AppSettingsStore _settingsStore = new();
    private SubscriptionService? _subscriptions;
    private SubscriptionMergeService? _mergeService;
    private MihomoProcessManager? _processManager;
    private MihomoApiClient? _apiClient;
    private ApiStatusPoller? _poller;
    private SystemProxyService? _systemProxy;
    private SystemProxySectionViewModel? _systemProxySection;
    private FlyoutWindow? _flyoutWindow;
    private FlyoutViewModel? _flyout;
    private readonly List<double> _flyoutSpark = new();
    private SystemProxyLaunchRestoreMachine _launchRestore = new();
    private RegistryWatcher? _proxyWatcher;
    private TrayIconNative? _tray;
    private DateTime _trayFlashUntilUtc = DateTime.MinValue;
    private TrayMenuController? _trayMenu;
    private readonly MainWindow _mainWindow;
    private RemoteMachineStore? _remoteStore;
    private bool _isSwitchingMachine;
    private WlanSsidMonitor? _ssidMonitor;
    private SsidStrategySectionViewModel? _ssidStrategy;
    private string? _ssidStrategyLastLogFingerprint;
    private ServiceCheckStore? _serviceCheckStore;
    private ServiceChecksSectionViewModel? _serviceChecks;
    private AppReleaseService? _releaseService;
    private AppReleaseService? _mihomoReleaseService;
    private AppReleaseInfo? _availableAppUpdate;
    private string _controllerUiUrl = ControllerWebUiUrl.Build(
        DefaultController, null, externalUiConfigured: false, externalUiName: null);
    private RuleOverrideService? _ruleOverride;
    private bool _lastLaunchMergePipelined;
    private CorpProxySectionViewModel? _corpProxy;
    private SettingsPageViewModel? _settingsPage;
    private bool _coreSettingsLoaded;
    private FileSystemWatcher? _configWatcher;
    private FileSystemWatcher? _configRootWatcher;
    private readonly object _configDebounceGate = new();
    private System.Threading.Timer? _configDebounceTimer;
    private readonly ConfigReloadGate _configReloadGate = new();
    private readonly ConfigWriteLedger _configWriteLedger = new();   // W2：自有写入登记（recordConfigWrite 语义）
    private LastGoodConfigStore? _lastGoodStore;                     // W2：last-good 回滚存储（构造时装配）
    private bool _configEmptySilenced;                               // W2：空文件静默期（15s）单次闸
    private ProxyGuardService? _proxyGuard;
    private EventWaitHandle? _guardTriggerEvent;
    private EventWaitHandle? _exitEvent;
    private ProxyGuardSettingsViewModel? _guardSettings;
    private SubscriptionMergeViewModel? _mergeEditor;
    private bool _coreSetupGuideOpen;
    private ProxyBoardService? _proxyBoard;
    private ProxyPageViewModel? _proxyPage;
    private ProxyProvidersSectionViewModel? _proxyProviders;
    private StreamCoordinator? _streams;
    private System.Threading.Timer? _proxyRefreshTimer;
    private System.Threading.Timer? _subscriptionAutoUpdateTimer;
    private int _subscriptionAutoUpdateTickInFlight;
    private readonly SubscriptionRefreshGate _subscriptionRefreshGate = new();
    private readonly MemoryGuardStateMachine _memoryGuard = new();
    private MemoryGuardSettingsViewModel? _memoryGuardSettings;
#if DEBUG
    private System.Threading.Timer? _fakeMemoryGuardTimer;
    private bool _fakeMemoryGuardActive;
    private string _fakeMemoryGuardMode = string.Empty;
    private int _fakeMemoryGuardSampleIndex;
#endif
    private string? _lastProxyRefreshError;
    private TunControlService? _tunControl;
    private TunSectionViewModel? _tunSection;
    private LogsPageViewModel? _logsPage;
    private global::Avalonia.Threading.DispatcherTimer? _mihomoLogFlushTimer;
    private ConnectionStatisticsService? _connectionStatistics;
    private ConnectionsPageViewModel? _connectionsPage;
    private volatile bool _connectionsUiVisible;
    private volatile bool _connectionsShowsStatistics;
    private TrafficStatisticsDimension _connectionsStatisticsDimension = TrafficStatisticsDimension.Node;
    private bool _connectionsProcessMatchingEnabled;
    private RulesBoardService? _rulesBoard;
    private RulesPageViewModel? _rulesPage;
    private RuleOverrideViewModel? _ruleOverridePage;
    private System.Threading.Timer? _rulesRefreshTimer;
    private int _rulesRefreshInFlight;
    private string? _lastRulesRefreshError;
    private volatile int _guardIntervalSeconds = 300;
    private string _trayCoreStatus = CoreL10n.T("tray.core_status.stopped");
    private string _trayTraffic = string.Empty;
    private string? _lastKnownCoreVersion;
    private bool _disposed;
    // 批 A G4：轮询间隔回调跑在线程池，跨线程读 Window.IsVisible 抛
    // InvalidOperationException 会 silently 杀死轮询循环（状态栏永驻「等待 API 响应」）——
    // 可见性改由 UI 线程维护的 volatile 旗标承载
    private volatile bool _mainWindowVisible;

    public AppHost(MainWindow mainWindow)
    {
        _mainWindow = mainWindow;
        _mainWindowVisible = mainWindow.IsVisible;
        mainWindow.PropertyChanged += (_, e) =>
        {
            if (e.Property == Visual.IsVisibleProperty)
            {
                _mainWindowVisible = mainWindow.IsVisible;
            }
        };
    }

    /// <summary>装配入口（App.OnFrameworkInitializationCompleted 调用；同步段内不弹窗）。</summary>
    public void Initialize()
    {
        bool startMinimized = Environment.GetCommandLineArgs()
            .Contains(MinimizedArgument, StringComparer.OrdinalIgnoreCase);

        // W2：文件身份解析器注入（Core 分层红线零 P/Invoke，签名三元组的 fileNumber 由 App 层供）
        Core.Config.ConfigFileSignature.FileNumberResolver = Interop.FileIdentity.ReadFileNumber;

        _processManager = new MihomoProcessManager();
        _processManager.OnTermination += exitCode =>
        {
            Dispatcher.UIThread.Post(() =>
            {
                if (_lastLaunchMergePipelined)
                {
                    AppendLog(L("log.merge.core_exit_hint", exitCode));
                }

                NoteLaunchRestoreCoreTermination();
                RefreshPresentationState();
            });
        };
        // IL3QKV-1：进程日志转发须先于内核启动装好（否则启动失败那几行丢）；
        // getter 晚绑定 _logsPage（SetupLogsPage 在后装配，post 消费时已就绪）
        ProcessLogWire.WireProcessLogForwarding(_processManager, () => _logsPage, action => Dispatcher.UIThread.Post(action));

        _subscriptions = new SubscriptionService(
            Path.Combine(ClashBarXPaths.AppDataRoot(), "configs"),
            Path.Combine(ClashBarXPaths.AppDataRoot(), "subscriptions.json"));
        _subscriptions.ProxyResolver = () =>
        {
            CorpProxySettings proxySettings = CurrentCorpProxySettings();
            return proxySettings.IsReady
                ? new System.Net.WebProxy(proxySettings.TrimmedHost, proxySettings.Port)
                {
                    Credentials = proxySettings.HasCredentials
                        ? new System.Net.NetworkCredential(proxySettings.Username, proxySettings.Password)
                        : null,
                }
                : null;
        };
        // W2：自有写入登记——订阅导入/更新落盘后记 ledger，目录监视按「自写→更新基线」处理
        _subscriptions.ConfigWritten += path => _configWriteLedger.Record(path);

        // W2：last-good 回滚存储（recovery 目录；允许回滚落点＝configs 目录与数据根的默认 config.yaml）
        _lastGoodStore = new LastGoodConfigStore(
            Path.Combine(ClashBarXPaths.AppDataRoot(), "recovery"),
            Path.Combine(ClashBarXPaths.AppDataRoot(), "configs"),
            ClashBarXPaths.AppDataRoot());

        // 订阅自动更新 60s tick（IL3QH9，对齐 Mac remoteConfigAutoUpdateScanInterval；
        // System.Threading.Timer 对齐 _proxyRefreshTimer 先例，回调编组进 UI 线程走既有刷新链）
        _subscriptionAutoUpdateTimer = new System.Threading.Timer(
            OnSubscriptionAutoUpdateTick,
            null,
            TimeSpan.FromSeconds(60),
            TimeSpan.FromSeconds(60));

        // 订阅合并管道服务：须在 StartCoreAtStartupAsync 之前就绪——组装链链首要用
        _mergeService = new SubscriptionMergeService(
            ClashBarXPaths.MergeOverridesDirectory(), ClashBarXPaths.MergedRuntimeDirectory());
        // 规则覆写服务（页 UI 归 3b，组装链先就位——共享 settings.json 的 RuleOverrideEnabled 恒语义正确）
        _ruleOverride = new RuleOverrideService(ClashBarXPaths.OverridesDirectory(), ClashBarXPaths.RuntimeConfigDirectory());

        WireMainWindowEvents();

        // 启动即显示主窗（可见反馈）；静默形态只进托盘（--minimized 显式静默或默认静默开关开）
        // IL4G7G：显式形态才把主窗挂进 lifetime——lifetime 启动的自动显示点走
        // MainWindow?.Show() 的非空判定，静默形态不赋值即落在 null 上不弹窗（零闪现）；
        // 显式形态赋值与自动显示同向（此刻仍在自动显示点之前，Show 为幂等兜底）
        if (StartupWindowPolicy.ShouldShowMainWindow(startMinimized, _settingsStore.Load().SilentStartupEnabled))
        {
            if (Application.Current?.ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop)
            {
                desktop.MainWindow = _mainWindow;
            }

            _mainWindow.Show();
        }

        RefreshConfigList();

        _remoteStore = new RemoteMachineStore();
        _remoteStore.MachinesChanged += () => Dispatcher.UIThread.Post(() =>
        {
            RefreshMachineSelector();
            ApplyRemoteReadonlyState();
        });
        _remoteStore.StatusChanged += machineId => Dispatcher.UIThread.Post(() => UpdateMachineStatusDot(machineId));
        RefreshMachineSelector();
        ApplyRemoteReadonlyState();
        // 合并编辑 VM 单例（订阅右键「个性化合并规则…」入口的模型，W05 窗体即时装配）
        SetupSubscriptionMergeEditor();

        ApplyStartupModeAtLaunch();   // W4 A1：dashboard 纯远程不启本地核（先于启动链）
        EvaluateLaunchRestoreAtStartup();
        SetupProcessOverrides();   // W7：账本＋事务存储须先于启动链——ResolveCoreLaunchConfig 同步段前插要用
        _ = StartCoreAtStartupAsync();
        StartApiPolling();
        SetupNetworkRecovery();   // W3：NetworkChange 订阅＋三段式恢复
        SetupSystemProxy();
        SetupCorpProxy();
        SetupSsidStrategy();
        SetupServiceChecks();
        SetupProxyGuard();
        SetupMemoryGuard();   // IL3QHI：先于 SetupProxyPage（memory 流启动即有守护喂入）
        SetupProxyPage();   // _apiClient 已由 StartApiPolling 同步创建，此处可直接装配
        SetupTunSection();
        SetupRulesPage();
        SetupConnectionsPage();
        SetupLogsPage();
        SetupSettingsPage();
        SetupConfigMonitoring();

        // 取证模式：主窗显示、内核就绪、首轮数据到齐后离屏取证（VISUAL_ALIGN_PLAN §4.1）
        if (ForensicMode.IsVisualDump)
        {
            new VisualDumpRunner(this, _mainWindow).Start();
        }
    }

    // ---- 取证入口内部可见性（VisualDumpRunner 读装配根状态；正常路径不使用） ----

    /// <summary>取证采集期冻结 UI 数据刷新（VisualDumpRunner 采集前置位）：连接/代理/规则/日志
    /// 的轮询与流式重建会回收行容器、顶关已打开的行菜单并破坏数据态稳定；正常路径恒 false。</summary>
    internal bool DumpFreezeUiRefresh { get; set; }

    /// <summary>IL3HVE H5②/H6：门内触发 A 组真实 handler 产出失败 toast（A12 托盘复制命令＋A9 订阅刷新）。
    /// 供 auto-a 与 toast 连拍共用，使连拍帧确定覆盖 toast 存活期。仅取证门内调用。</summary>
    internal async Task TriggerAsyncFaultsForForensicAsync()
    {
        // 等内核混合端口就绪再打 A12（过早触发会走 no_mixed_port 早退，验不到剪贴板失败面）
        for (int attempt = 0; attempt < 40; attempt++)
        {
            await Task.Delay(500);
            if (_processManager?.IsRunning == true)
            {
                break;
            }
        }

        await Task.Delay(3000);   // 让 GET /configs 拿到混合端口
        await CopyProxyCommandAsync("cmd");
        if (_subscriptions?.List().FirstOrDefault() is { } info)
        {
            OnSubscriptionRefreshRequested(info.FileName);
        }

        // H6/E6：提权 false 两类反馈形态（1223 轻反馈 / 非 1223 Error toast），门内轮转各打一次。
        // 必须同时有短路抛点才打——否则会走真提权（红线：不真提权、不开 TUN）
        if (Services.AsyncFaultInjector.Has("elevation-auto")
            && (Services.AsyncFaultInjector.Has("elevation-cancel") || Services.AsyncFaultInjector.Has("elevation-fail")))
        {
            await PromptElevationForTunAsync(enable: true, requestedStack: null);
            await PromptElevationForTunAsync(enable: true, requestedStack: null);
        }
    }

    internal bool DumpCoreReady => _processManager?.IsRunning == true && _poller?.Status == ApiHealth.Healthy;
    internal FlyoutWindow? DumpFlyoutWindow => _flyoutWindow;
    internal FlyoutViewModel? DumpFlyout => _flyout;
    internal TrayMenuController? DumpTrayMenu => _trayMenu;
    internal ProxyPageViewModel? DumpProxyPage => _proxyPage;
    internal RulesPageViewModel? DumpRulesPage => _rulesPage;
    internal ConnectionsPageViewModel? DumpConnectionsPage => _connectionsPage;
    internal LogsPageViewModel? DumpLogsPage => _logsPage;
    internal Task DumpSyncFlyoutQuickNodesAsync() => SyncFlyoutQuickNodesAsync();
    internal SubscriptionMergeViewModel? DumpMergeEditor => _mergeEditor;
    internal string? DumpCoreVersion => _poller?.Version;
    internal string? DumpSelectedConfigName => _subscriptions?.GetSelectedFileName();

    private void WireMainWindowEvents()
    {
        _mainWindow.SubscriptionImportRequested += OnSubscriptionImportRequested;
        _mainWindow.LocalImportRequested += OnLocalImportRequested;
        _mainWindow.ConfigActivateRequested += OnConfigActivateRequested;
        _mainWindow.ConfigRemoveRequested += OnConfigRemoveRequested;
        _mainWindow.CoreStartRequested += () => _ = StartCoreManualAsync();
        _mainWindow.CoreStopRequested += () => _ = StopCoreManualAsync();
        _mainWindow.CoreRestartRequested += () => _ = RestartCoreManualAsync();
        _mainWindow.RemoteReloadRequested += () => _ = RequestRemoteCoreActionAsync(RemoteCoreAction.Reload);   // W4 A12
        _mainWindow.RemoteRestartRequested += () => _ = RequestRemoteCoreActionAsync(RemoteCoreAction.Restart);
        _mainWindow.StartupModeToggleRequested += () => _ = OnStartupModeToggleRequestedAsync();   // W4 A1
        _mainWindow.SubscriptionRefreshRequested += OnSubscriptionRefreshRequested;
        _mainWindow.SubscriptionRefreshAllRequested += OnSubscriptionRefreshAllRequested;
        _mainWindow.SubscriptionAutoUpdateToggled += OnSubscriptionAutoUpdateToggled;
        _mainWindow.ConfigPersonalizeRequested += name => Dispatcher.UIThread.Post(() => OpenSubscriptionMergeEditor(name));
        _mainWindow.MachineTargetSwitchRequested += machineId => _ = SwitchMachineTargetAsync(machineId);
        _mainWindow.ManageMachinesRequested += () => Dispatcher.UIThread.Post(() => OpenRemoteMachineManager());
        _mainWindow.OpenWebUIRequested += OpenControllerWebUI;
        _mainWindow.AppAboutRequested += () => Dispatcher.UIThread.Post(() => _ = ShowAboutWindowAsync());
        _mainWindow.AppCheckUpdateRequested += () => Dispatcher.UIThread.Post(() =>
        {
            _mainWindow.SelectSettingsTabAtMaintenance();
            _settingsPage?.CheckUpdateCommand.Execute(null);
        });
        _mainWindow.CopyProxyCommandRequested += shell => _ = CopyProxyCommandAsync(shell);
        _mainWindow.StatusStripReleaseOpenRequested += OpenReleasePageUrl;
        _mainWindow.ResetAppRequested += () => _ = ResetAppAsync();
    }

    /// <summary>重置应用（原型维护组 danger 行）：停内核→关系统代理→清数据目录（保 core/）→提示重启。</summary>
    private async Task ResetAppAsync()
    {
        AppendLog("[reset] 重置应用：停内核并关闭系统代理…");
        await StopCoreManualAsync();
        try
        {
            _systemProxy?.Disable();
        }
        catch (Exception error)
        {
            AppendLog($"[reset] 关闭系统代理失败：{error.Message}");
        }

        // IL3HVE A13：逐条目 catch 吞后曾无条件报「已清空/已重置」——部分失败须失败语义
        int cleanupFailures = 0;
        try
        {
            string root = Persistence.ClashBarXPaths.AppDataRoot();
            foreach (string entry in Directory.EnumerateFileSystemEntries(root))
            {
                // core/ 保留（mihomo 二进制与 GEO 资源非用户数据；settings.json 随根清空恢复默认）
                if (string.Equals(Path.GetFileName(entry), "core", StringComparison.OrdinalIgnoreCase))
                {
                    continue;
                }

                try
                {
                    if (Directory.Exists(entry))
                    {
                        Directory.Delete(entry, recursive: true);
                    }
                    else
                    {
                        File.Delete(entry);
                    }
                }
                catch (Exception error)
                {
                    cleanupFailures++;
                    AppendLog($"[reset] 清理 {Path.GetFileName(entry)} 失败：{error.Message}");
                }
            }

            if (cleanupFailures > 0)
            {
                string partial = Trf("ToastResetPartialFailed", cleanupFailures);
                AppendLog(partial);
                _mainWindow.ShowInfoToast(partial, InfoBarSeverity.Error);
                return;
            }

            AppendLog("[reset] 数据目录已清空（保留内核），建议重启应用");
            await Dispatcher.UIThread.InvokeAsync(() => MessageDialog.ShowAsync(
                _mainWindow, Res("SettingsResetDone") ?? "已重置，建议重启 ClashBarX。", MessageDialogButtons.Ok));
        }
        catch (Exception error)
        {
            string message = Trf("ToastResetFailed", error.Message);
            AppendLog(message);
            _mainWindow.ShowInfoToast(message, InfoBarSeverity.Error);
        }
    }

    // ---- 托盘（批2 裸 Shell_NotifyIcon 链 + 系统代理菜单项；完整托盘对齐归 3c） ----

    public void SetupTray()
    {
        try
        {
            SetupFlyout();
            _tray = new TrayIconNative();
            string icoPath = Path.Combine(AppContext.BaseDirectory, "Assets", "tray.ico");
            bool ok = _tray.Initialize(icoPath, "ClashBarX");
            FatalLog.Info($"托盘初始化 {(ok ? "ok" : "FAIL")} path={icoPath}");
            if (!ok)
            {
                return;
            }

            var menu = new TrayMenuController(
                showMainWindow: _mainWindow.ShowAndActivate,
                exitApp: () => Dispatcher.UIThread.Post(_mainWindow.RequestExit, DispatcherPriority.Normal),
                settingsLabel: Res("TrayMenuSettings"),
                checkUpdateLabel: Res("TrayMenuCheckUpdate"));
            menu.SystemProxyToggled += enable => Dispatcher.UIThread.Post(() => _ = OnSystemProxyToggled(enable));
            menu.ModeRequested += mode => _ = PatchModeAsync(mode);
            menu.TunRequested += (off, stack) => Dispatcher.UIThread.Post(() =>
            {
                if (off)
                {
                    _ = OnTunToggleRequestedAsync(false);
                }
                else if (stack is { } tunStack)
                {
                    _ = OnTunStackSelectedAsync(tunStack);
                }
            });
            menu.CopyCommandRequested += variant => Dispatcher.UIThread.Post(() => _ = CopyProxyCommandAsync(variant));
            menu.CoreStartRequested += () => _ = StartCoreManualAsync();
            menu.CoreStopRequested += () => _ = StopCoreManualAsync();
            menu.CoreRestartRequested += () => _ = RestartCoreManualAsync();
            menu.OpenSettingsRequested += () =>
            {
                _mainWindow.ShowAndActivate();
                _mainWindow.SelectSettingsTab();
            };
            menu.CheckUpdateRequested += () =>
            {
                _mainWindow.ShowAndActivate();
                _mainWindow.SelectSettingsTabAtMaintenance();
                _settingsPage?.CheckUpdateCommand.Execute(null);
            };
            menu.SetSystemProxyChecked(_systemProxy?.RefreshState().Enabled ?? false);
            menu.SetCoreMenuState(_processManager?.IsRunning == true, _remoteStore?.IsRemoteTarget == true);
            _trayMenu = menu;

            _tray.LeftClick += () => Dispatcher.UIThread.Post(() => _flyoutWindow?.ToggleFromTray());
            // 双击托盘唤主窗（不受静默启动门控）：先收飞出面板再唤主窗；双击序列尾随的第二次单击
            // 落在 FlyoutWindow.ReopenDebounceMs 防抖窗内被自然忽略，不会把面板重新点开。
            _tray.DoubleClick += () => Dispatcher.UIThread.Post(() =>
            {
                _flyoutWindow?.HideFlyout();
                _mainWindow.ShowAndActivate();
            });
            // TL-64：静默启动开时，二次启动唤窗不弹主窗（BOSS：静默开着双击仍出主窗）；托盘双击不受影响
            _tray.ShowRequested += () =>
            {
                if (!_settingsStore.Load().SilentStartupEnabled)
                {
                    _mainWindow.ShowAndActivate();
                }
            };
            _tray.RightClick += (x, y) => menu.ShowAt(x, y);
        }
        catch (Exception ex)
        {
            FatalLog.Report("SetupTray", ex);
        }
    }

    /// <summary>托盘快速面板（D1：左键=面板；装配 VM/命令/窗体并预热 60 点 spark 窗）。</summary>
    private void SetupFlyout()
    {
        _flyout = new FlyoutViewModel(
            toggleSystemProxyCommand: new RelayCommand(async _ =>
            {
                bool current = _flyout?.IsSystemProxyOn ?? false;
                await OnSystemProxyToggled(!current).ConfigureAwait(true);
            }),
            testQuickNodesCommand: new RelayCommand(async _ =>
            {
                await TestFlyoutQuickNodesAsync().ConfigureAwait(true);
            }),
            openMainWindowCommand: new RelayCommand(_ =>
            {
                _mainWindow.ShowAndActivate();
                return Task.CompletedTask;
            }),
            switchNodeAsync: SwitchFlyoutNodeAsync,
            testGroupAsync: TestFlyoutQuickNodesAsync);
        _flyout.IsSystemProxyOn = _systemProxy?.RefreshState().Enabled ?? false;
        _flyout.StateText = Res("FlyoutStateStopped") ?? "已停止";
        _flyoutWindow = new FlyoutWindow { DataContext = _flyout };
    }

    private async Task SwitchFlyoutNodeAsync(string group, bool isSubGroup, string node, string subGroupCurrent)
    {
        try
        {
            await _proxyBoard!.SwitchNodeAsync(group, node).ConfigureAwait(true);
            string previous = _flyout?.NodeName ?? "—";
            _flyout?.PushHistory(new FlyHistoryItemViewModel(
                Geo.Swap, $"{node} ← {previous}",
                isSubGroup
                    ? Res("FlyoutHistorySubgroupPick") + " · " + subGroupCurrent
                    : Res("FlyoutHistoryManualSwitch") ?? "—",
                DateTime.Now.ToString("HH:mm")));
        }
        catch (Exception error)
        {
            AppendLog(L("log.proxy.switch_failed", group, node, error.Message));
        }
    }

    private async Task TestFlyoutQuickNodesAsync()
    {
        if (_flyout is not { } flyout || flyout.IsTesting || _processManager?.IsRunning != true)
        {
            return;
        }

        flyout.IsTesting = true;
        try
        {
            await TestGroupAndApplyAsync(flyout.QuickGroupName ?? "PROXY").ConfigureAwait(true);
            await SyncFlyoutQuickNodesAsync().ConfigureAwait(true);
        }
        finally
        {
            flyout.IsTesting = false;
        }
    }

    /// <summary>快切列表数据同步（首个可见 Selector 组；board 4s 周期与测速后调用）。</summary>
    private async Task SyncFlyoutQuickNodesAsync()
    {
        if (_flyout is null || _processManager?.IsRunning != true)
        {
            return;
        }

        try
        {
            ProxyBoard board = await _proxyBoard!.RefreshAsync().ConfigureAwait(true);
            ProxyGroup? group = board.Groups.FirstOrDefault(item =>
                string.Equals(item.Type, "Selector", StringComparison.OrdinalIgnoreCase)
                && (_proxyPage?.ShouldShowGroup(item) ?? true));
            group ??= board.Groups.FirstOrDefault(item =>
                string.Equals(item.Type, "Selector", StringComparison.OrdinalIgnoreCase));
            if (group is null)
            {
                return;
            }

            var groupNames = board.Groups.Select(item => item.Name).ToHashSet();
            var rows = new List<(string, string, bool, string, string, bool)>();
            foreach (string member in group.All.Where(name => name.Length > 0).Distinct())
            {
                // TL-102：机场信息假节点不入快切列表
                if (ProxyPageViewModel.IsInfoNode(member))
                {
                    continue;
                }

                string latency = ProxyPageViewModel.FormatDelay(
                    board.DelaySamples.GetValueOrDefault(member));
                int? ms = board.DelaySamples.GetValueOrDefault(member) is { Count: > 0 } samples
                    ? samples[^1]
                    : null;
                rows.Add((member, board.NodeTypes.GetValueOrDefault(member) ?? string.Empty,
                    groupNames.Contains(member),
                    groupNames.Contains(member)
                        ? $"→ {board.Groups.FirstOrDefault(g => g.Name == member)?.Now ?? "—"}"
                        : string.Empty,
                    latency, ms is > 0));
            }

            await Dispatcher.UIThread.InvokeAsync(() =>
            {
                _flyout?.ApplyQuickNodes(group.Name, rows, group.Now);
                if (_flyout is { } flyout)
                {
                    // TL-102：信息假节点（过期时间等）不当当前节点名显示
                    string rawNow = group.Now ?? "—";
                    flyout.NodeName = ProxyPageViewModel.IsInfoNode(rawNow) ? "—" : rawNow;
                    var currentRow = rows.FirstOrDefault(r => r.Item1 == group.Now);
                    flyout.NodeLatencyText = currentRow.Item5 ?? string.Empty;   // B3：无延迟留空
                    flyout.NodeIsOk = currentRow.Item6;
                }
            });
        }
        catch (Exception error)
        {
            AppendLog(L("log.proxy.board_refresh_failed", error.Message));
        }
    }

    /// <summary>复制代理命令（FR-T07/P02-04：cmd/powershell/bash 三变体；WPF 平移）。</summary>
    private async Task CopyProxyCommandAsync(string shell)
    {
        try
        {
            ConfigSnapshot config = await _apiClient!.RequestAsync<ConfigSnapshot>(MihomoEndpoint.GetConfigs());
            int mixedPort = config.MixedPort ?? 0;
            if (mixedPort <= 0)
            {
                AppendLog(L("log.proxy.no_mixed_port_for_command"));
                return;
            }

            string endpoint = $"http://127.0.0.1:{mixedPort}";
            string command = BuildProxyCommand(shell, endpoint);
            // IL3HVE A12：内层 catch 曾静默吞剪贴板异常，随后无条件弹「已复制」成功 toast
            // （外层 catch 永不触发）——失败须上抛给外层决定反馈，成功反馈只在真复制成功后出现。
            string? failure = null;
            await Dispatcher.UIThread.InvokeAsync(async () =>
            {
                try
                {
                    if (_mainWindow.Clipboard is { } clipboard)
                    {
                        Services.AsyncFaultInjector.Throw("clipboard");   // H5②：A12 剪贴板占用同效注入
                        await clipboard.SetTextAsync(command);
                        ShowTransientMessage(L("log.tray.command_copied"));
                    }
                    else
                    {
                        failure = Tr("ToastCopyUnavailable");   // 剪贴板不可用亦不得报成功
                    }
                }
                catch (Exception error)
                {
                    failure = L("log.proxy.copy_failed", error.Message);
                }
            });

            if (failure is not null)
            {
                AppendLog(failure);
                _mainWindow.ShowInfoToast(failure, InfoBarSeverity.Error);
                return;
            }

            AppendLog(L("log.proxy.command_copied"));
            _mainWindow.ShowInfoToast(L("log.proxy.command_copied"), InfoBarSeverity.Success);
        }
        catch (Exception error)
        {
            string message = L("log.proxy.copy_failed", error.Message);
            AppendLog(message);
            _mainWindow.ShowInfoToast(message, InfoBarSeverity.Error);
        }
    }

    private static string BuildProxyCommand(string shell, string endpoint) => shell switch
    {
        "cmd" => $"set http_proxy={endpoint} && set https_proxy={endpoint} && set all_proxy={endpoint}",
        "powershell" => $"$env:http_proxy=\"{endpoint}\"; $env:https_proxy=\"{endpoint}\"; $env:all_proxy=\"{endpoint}\"",
        _ => $"export http_proxy={endpoint} https_proxy={endpoint} all_proxy={endpoint}",
    };

    private void RunSelfTest()
    {
        var proxy = SystemProxyNative.RunSelfTest();
        var autostart = AutostartService.RunSelfTest();
        FatalLog.Info(proxy.detail);
        FatalLog.Info(autostart.detail);
        _tray?.ShowBalloon(
            "ClashBarX 诊断自检",
            $"系统代理 {(proxy.ok ? "通过" : "失败")}；自启 {(autostart.ok ? "通过" : "失败")}（详见 shell-fatal.log）");
    }

    /// <summary>托盘轻量通知（FR-T14：tooltip 闪现消息 3 秒后回状态 tooltip——规格 §5 口径形态；
    /// 气泡通知留诊断自检＋守护通知专用，IL3QHI D5 BOSS 已拍口径扩展）。闪现期间状态刷挂起，traffic 高频刷不冲掉。</summary>
    private void ShowTransientMessage(string message)
    {
        Dispatcher.UIThread.Post(() =>
        {
            if (_tray is null)
            {
                return;
            }

            _trayFlashUntilUtc = DateTime.UtcNow.AddSeconds(3);
            _tray.UpdateTooltip("ClashBarX · " + message);
            _ = FlashResetAsync();
        });
    }

    /// <summary>PATCH configs 的值转 JsonNode（基本类型显式分派——泛型 JsonValue.Create&lt;T&gt; 对
    /// object? 形参报 IL2026/IL3050，实际取值恒为 bool/int/long/string/double）。</summary>
    private static JsonValue? WrapPatchValue(object? value) => value switch
    {
        bool b => JsonValue.Create(b),
        int i => JsonValue.Create(i),
        long l => JsonValue.Create(l),
        double d => JsonValue.Create(d),
        string s => JsonValue.Create(s),
        _ => null,
    };

    /// <summary>闪现到点恢复状态 tooltip（连发以最后一条计时：未到期不恢复）。</summary>
    private async Task FlashResetAsync()
    {
        // IL3HVE B11：装饰性 tooltip 恢复，无用户成功预期——补 catch 只留痕，不弹 Error toast
        try
        {
            await Task.Delay(TimeSpan.FromSeconds(3));
            await Dispatcher.UIThread.InvokeAsync(() =>
            {
                if (DateTime.UtcNow >= _trayFlashUntilUtc)
                {
                    UpdateTrayToolTip();
                }
            });
        }
        catch (Exception error)
        {
            FatalLog.Note("[tray-flash-reset] " + error.Message);
        }
    }

    // ---- 辅助窗（F+G：FR-W01/W02/W03+W04/W05）与 InfoBar 接线 ----

    /// <summary>合并编辑 VM 单例装配（源：WPF SetupSubscriptionMerge——覆写落盘后刷新徽标）。</summary>
    private void SetupSubscriptionMergeEditor()
    {
        _mergeEditor = new SubscriptionMergeViewModel(
            _mergeService!,
            ConfigPathForName,
            () => _processManager?.IsRunning == true && _remoteStore?.IsRemoteTarget != true,
            ApplySelectedConfigAsync,
            message => Dispatcher.UIThread.Post(() => AppendLog(message)))
        {
            IsRemote = _remoteStore?.IsRemoteTarget == true,
        };
        _mergeEditor.OverrideFileChanged += () => Dispatcher.UIThread.Post(RefreshConfigList);
    }

    /// <summary>配置名 → 配置文件路径（configs 目录内查找，源：configPath(forConfigName:)）。</summary>
    private string? ConfigPathForName(string configName)
    {
        if (_subscriptions?.ListConfigFiles().Contains(configName) != true)
        {
            return null;
        }

        return Path.Combine(ClashBarXPaths.AppDataRoot(), "configs", configName);
    }

    /// <summary>打开订阅个性化编辑窗（FR-W05：非模态，每次实例化；关窗清草稿走 VM.Close）。</summary>
    private void OpenSubscriptionMergeEditor(string configName)
    {
        if (_mergeEditor is not { } editor || !editor.OpenFor(configName))
        {
            return;
        }

        var window = new SubscriptionMergeEditorWindow();
        window.Closed += (_, _) => editor.Close();
        window.OpenFor(editor, configName);
    }

    /// <summary>打开远程机器管理窗（FR-W03+W04：模态；增删改/切换经事件回本类）。</summary>
    private async void OpenRemoteMachineManager()
    {
        if (_remoteStore is not { } store)
        {
            return;
        }

        var window = new RemoteMachineManagerWindow();
        window.Attach(store);
        window.MachineSaved += machine =>
        {
            if (store.Machines.Any(item => item.Id == machine.Id))
            {
                store.UpdateMachine(machine);
                AppendLog(L("log.remote.machine_updated", machine.Name));
            }
            else
            {
                store.AddMachine(machine);
                AppendLog(L("log.remote.machine_added", machine.Name));
            }
        };
        window.MachineDeleted += id =>
        {
            store.RemoveMachine(id);
            AppendLog(L("log.remote.machine_deleted"));
        };
        window.SwitchTargetRequested += machineId => _ = SwitchMachineTargetAsync(machineId);
        // IL3HVE B12：原 `_ = window.ShowDialog(...)` 丢弃且全链无 catch——管理窗打不开＝点菜单无响应
        try
        {
            await window.ShowDialog(_mainWindow);
        }
        catch (Exception error)
        {
            SafeUi.Fail(Trf("ToastWindowOpenFailed", error.Message), AppendLog, _mainWindow.ShowInfoToast);
        }
    }

    /// <summary>关于窗（FR-W01：应用版本+内核版本(运行时)+生效配置+数据目录）。</summary>
    private async Task ShowAboutWindowAsync()
    {
        // IL3HVE B4：关于窗打不开＝点菜单无响应（有用户成功预期）
        try
        {
            string configName = _subscriptions?.GetSelectedFileName() ?? string.Empty;
            await AboutWindow.ShowAsync(
                _mainWindow,
                CurrentAppVersionText(),
                _poller?.Version,
                configName,
                ClashBarXPaths.AppDataRoot());
        }
        catch (Exception error)
        {
            SafeUi.Fail(Trf("ToastWindowOpenFailed", error.Message), AppendLog, _mainWindow.ShowInfoToast);
        }
    }

    /// <summary>
    /// 无内核安装引导窗（FR-W02：Manual 每次弹/Startup 仅首次；模态防重入；弹过即持久化）。
    /// </summary>
    private async Task ShowCoreSetupGuideAsync(CoreSetupGuideTrigger trigger)
    {
        if (_coreSetupGuideOpen)
        {
            return;
        }

        if (!Services.FirstRunGuidePolicy.ShouldShowCoreSetupGuide(trigger, _settingsStore.Load().CoreSetupGuideShown))
        {
            return;
        }

        _coreSetupGuideOpen = true;
        try
        {
            await CoreSetupGuideWindow.ShowAsync(_mainWindow, ClashBarXPaths.CoreDirectory());
            MarkCoreSetupGuideShownIfFirst();
        }
        catch (Exception error)
        {
            // IL3HVE B3：此前仅 try/finally（防重入复位），引导窗抛则静默
            SafeUi.Fail(Trf("ToastGuideFailed", error.Message), AppendLog, _mainWindow.ShowInfoToast);
        }
        finally
        {
            _coreSetupGuideOpen = false;
        }
    }

    /// <summary>无配置引导（FR-W06：手动启动/重启时弹「去导入」，Yes 切网络页聚焦订阅输入框）。</summary>
    private async Task ShowNoConfigPromptAsync()
    {
        // IL3HVE B17 同族：无配置提示框抛此前无 catch（启动/重启链共用）
        try
        {
            AppendLog(L("log.start.no_config"));
            if (await MessageDialog.ShowAsync(
                    _mainWindow, L("guide.no_config.message"), MessageDialogButtons.YesNo)
                == MessageDialogResult.Yes)
            {
                _mainWindow.FocusSubscriptionUrlBox();
            }
        }
        catch (Exception error)
        {
            SafeUi.Fail(Trf("ToastGuideFailed", error.Message), AppendLog, _mainWindow.ShowInfoToast);
        }
    }

    // ---- L10n 与版本 ----

    private static string L(string key, params object?[] args) => CoreL10n.T(key, args);

    /// <summary>Avalonia Strings 文案解析 + 插值（IL3HVE 失败反馈用；缺失回退键名）。
    /// 失败反馈通道自身必须永不抛：模板缺占位符/含非法花括号时退回模板，不抛 FormatException。</summary>
    private static string Trf(string key, params object?[] args)
    {
        string template = Tr(key);
        try
        {
            return string.Format(template, args);
        }
        catch (FormatException)
        {
            return template;
        }
    }

    /// <summary>Avalonia Strings 文案解析（缺失回退键名；TL-11 瞬态反馈用）。</summary>
    private static string Tr(string key) =>
        global::Avalonia.Application.Current is { } app
        && global::Avalonia.Controls.ResourceNodeExtensions.TryFindResource(app, key, null, out object? value)
        && value is string s ? s : key;

    /// <summary>托盘 tooltip 状态化（FR-T13：内核状态行+实时速率；traffic 回调高频直刷）。</summary>
    private void UpdateTrayToolTip()
    {
        bool coreRunning = _processManager?.IsRunning == true;
        string status = coreRunning
            ? Res("TrayMenuHeadRunning") ?? "运行中"
            : Res("TrayMenuHeadStopped") ?? "已停止";
        // TL-72：原 "\\n" 为字面反斜杠 n 致托盘提示显 \n；改真实换行（状态行+速率行）
        string text = _trayTraffic.Length > 0
            ? "ClashBarX · " + status + "\n" + _trayTraffic
            : "ClashBarX · " + status;
        if (DateTime.UtcNow < _trayFlashUntilUtc)
        {
            return;   // 轻量通知闪现期：状态刷挂起，3s 后由恢复链重刷（traffic 高频刷不冲掉）
        }

        _tray?.UpdateTooltip(text);
    }

    /// <summary>取 Avalonia 资源字典字符串（App 层装配文案兜底；缺键返回 null）。</summary>
    private static string? Res(string key) =>
        Application.Current?.TryGetResource(key, null, out object? value) is true && value is string text
            ? text
            : null;

    private static string CurrentAppVersionText() =>
        typeof(AppHost).Assembly.GetName().Version?.ToString(3) is { Length: > 0 } version ? version : "0.0.1";

    private void AppendLog(string line)
    {
        _mainWindow.AppendLog(line);
        _logsPage?.AppendClashBarLog(line);
    }

    // ---- API 轮询与启动链 ----

    /// <summary>当前控制器地址与密钥（远程目标用机器值；本机用默认 127.0.0.1:9090 + 生效配置的 secret）。
    /// 取证端口组整体 +10000 时经 CLASHBARX_CONTROLLER 覆盖（仅数据根重定向时生效，正常路径逐字不变）。</summary>
    private (string Controller, string? Secret) ResolveActiveController() =>
        _remoteStore?.ActiveMachine is { } machine
            ? (machine.ControllerAddress, machine.Secret)
            : (ForensicMode.ControllerOverride ?? DefaultController, LocalConfigSecret());

    /// <summary>本机控制器密钥：读生效配置顶层 secret（无 secret 返回 null）。</summary>
    private string? LocalConfigSecret()
    {
        try
        {
            string? path = _subscriptions?.GetSelectedConfigPath();
            return path is not null && File.Exists(path)
                ? ConfigSecretReader.TryRead(File.ReadAllText(path))
                : null;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    private async Task StartCoreAtStartupAsync()
    {
        // 远程目标不拉本机内核
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        if (!IsCoreBinaryPresent())
        {
            AppendLog(L("log.core.startup_hint", ClashBarXPaths.CoreDirectory(), ClashBarXPaths.DefaultConfigPath()));
            NoteLaunchRestoreCoreFailure();
            // 无内核引导（FR-W02）：启动触发仅首次弹；延后到启动链外开模态（WPF ApplicationIdle 同款防嵌套）
            Dispatcher.UIThread.Post(
                () => _ = ShowCoreSetupGuideAsync(CoreSetupGuideTrigger.Startup),
                DispatcherPriority.Loaded);
            return;
        }

        if (!HasRunnableConfig())
        {
            AppendLog(L("log.start.no_config_hint"));
            NoteLaunchRestoreCoreFailure();
            return;
        }

        string configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
        byte[]? attemptedBytes = ReadConfigBytesOrNull(configPath);   // W2：失败版本字节（回滚护栏输入）
        try
        {
            (string launchPath, string? workingDirectory) = ResolveCoreLaunchConfig(configPath);
            CoreLifecycleStatus status = await _processManager!.StartAsync(launchPath, workingDirectory, ForensicMode.ControllerOverride ?? DefaultController);
            _ = status;
            _configReloadGate.UpdateBaseline(configPath);
            NoteCoreStartedForProcessTransaction(launchPath);   // W7：启动成功写运行态（pending 指纹）
        }
        catch (MihomoBinaryResolutionException)
        {
            AppendLog(L("log.core.startup_hint", ClashBarXPaths.CoreDirectory(), ClashBarXPaths.DefaultConfigPath()));
            NoteLaunchRestoreCoreFailure();
        }
        catch (Exception error)
        {
            AppendLog($"[startup] {error.Message}");
            NoteLaunchRestoreCoreFailure();
            await TryRecoverLastGoodConfigAsync(configPath, attemptedBytes).ConfigureAwait(true);   // W2 B2：坏配置→回滚 last-good→重拉
            QueueStartupFailureRecovery();   // W3-4：启动失败→三段式重试意图（≥5 清意图）
        }
        finally
        {
            Dispatcher.UIThread.Post(RefreshPresentationState);
        }
    }

    /// <summary>读取选中配置字节（W2 回滚护栏输入；读不到返回 null，恢复链放弃）。</summary>
    private static byte[]? ReadConfigBytesOrNull(string path)
    {
        try
        {
            return File.Exists(path) ? File.ReadAllBytes(path) : null;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    /// <summary>
    /// W2 B2 启动失败回滚链（对齐 Mac recoverableConfig）：last-good 存在且与失败版本不同、
    /// 失败后用户未再编辑（护栏①）时——staged mihomo -t 校验候选（对齐 validateCandidate）→
    /// restoreConfig 回写（护栏③在 Core）＋被拒编辑归档（护栏②）→ 更新基线/登记 → 重拉内核。
    /// 全链自带兜底 catch：恢复失败只留痕，不掩盖原始启动错误。
    /// </summary>
    private async Task TryRecoverLastGoodConfigAsync(string configPath, byte[]? attemptedBytes)
    {
        try
        {
            if (_lastGoodStore is null || attemptedBytes is null || _remoteStore?.IsRemoteTarget == true)
            {
                return;
            }

            LocalConfigRevision? saved = _lastGoodStore.ReadLastGood();
            if (saved is null || saved.IsBlank || saved.Name != Path.GetFileName(configPath))
            {
                return;   // 无 last-good / 空白 / 记的不是当前选中配置——无从回滚
            }

            if (saved.Data.AsSpan().SequenceEqual(attemptedBytes))
            {
                return;   // 配置自上次成功以来未变：失败与配置无关，不回滚
            }

            byte[]? current = ReadConfigBytesOrNull(configPath);
            if (current is null || !current.AsSpan().SequenceEqual(attemptedBytes))
            {
                return;   // 失败后用户已编辑：保护未保存工作（护栏①，对齐 Mac current == failure 才继续）
            }

            string? directory = Path.GetDirectoryName(Path.GetFullPath(configPath));
            if (directory is null)
            {
                return;
            }

            // staged mihomo -t 校验回滚候选（对齐 Mac validateCandidate：同工作目录防相对路径漂移）
            string staged = Path.Combine(directory, $".check-{Guid.NewGuid():N}.yaml");
            try
            {
                File.WriteAllBytes(staged, saved.Data);
                ConfigValidationResult validation = await _processManager!
                    .ValidateConfigAsync(staged).ConfigureAwait(true);
                if (!validation.IsValid)
                {
                    AppendLog(L("log.config.recovery_failed", validation.Output));
                    return;
                }
            }
            finally
            {
                try
                {
                    File.Delete(staged);
                }
                catch (IOException)
                {
                    // 临时校验文件清理失败不影响恢复链
                }
            }

            string? archived = _lastGoodStore.RestoreConfig(saved.Data, configPath, current, archiveEdit: true);
            if (archived is not null)
            {
                AppendLog(L("log.config.rejected_copy", archived));
            }

            _configWriteLedger.Record(configPath);
            _configReloadGate.UpdateBaseline(configPath);
            AppendLog(L("log.config.recovered", Path.GetFileName(configPath)));

            // 回滚后重拉内核（对齐 Mac launchSelectedCore(trigger: .restart)）
            if (_processManager?.IsRunning != true)
            {
                await StartCoreAtStartupAsync().ConfigureAwait(true);
            }
        }
        catch (Exception error)
        {
            AppendLog(L("log.config.recovery_failed", error.Message));
        }
    }

    /// <summary>
    /// W2 rememberRunningConfig（对齐 Mac）：内核真跑起来且本地目标时，把选中配置记为 last-good；
    /// 内容与既有记录一致则跳过（免重复写盘）。失败只留痕，不阻断就绪链。（经 Task.Run 后台调用）
    /// </summary>
    private void RememberLastGoodIfRunning()
    {
        try
        {
            if (_processManager?.IsRunning != true || _remoteStore?.IsRemoteTarget == true || _lastGoodStore is null)
            {
                return;
            }

            string configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
            byte[]? bytes = ReadConfigBytesOrNull(configPath);
            if (bytes is null)
            {
                return;
            }

            var revision = new LocalConfigRevision(Path.GetFileName(configPath), bytes);
            LocalConfigRevision? existing = _lastGoodStore.ReadLastGood();
            if (existing?.Name == revision.Name && existing.Data.AsSpan().SequenceEqual(revision.Data))
            {
                return;
            }

            _lastGoodStore.SaveLastGood(revision);
        }
        catch (Exception error)
        {
            FatalLog.Note("[last-good] " + error.Message);
        }
    }

    private void MarkCoreSetupGuideShownIfFirst()
    {
        // IL3HVE B18：本方法被 ApplySelectedConfigAsync 的 catch 块内调用——catch 内抛会穿透
        // 外层 catch（Save 无兜，磁盘/权限可抛）。标记失败不得阻断主链，只留痕。
        try
        {
            AppSettings saved = _settingsStore.Load();
            if (!saved.CoreSetupGuideShown)
            {
                _settingsStore.Save(saved with { CoreSetupGuideShown = true });
            }
        }
        catch (Exception error)
        {
            FatalLog.Note("[core-setup-guide-mark] " + error.Message);
        }
    }

    private bool IsCoreBinaryPresent() => _processManager?.IsBinaryPresent == true;

    private bool HasRunnableConfig() =>
        Services.FirstRunGuidePolicy.HasRunnableConfig(
            _subscriptions?.GetSelectedConfigPath(), ClashBarXPaths.DefaultConfigPath());

    /// <summary>API 就绪轮询：前台 4s / 后台 12s；healthy/degraded 与错误指纹日志由 Core 的 ApiStatusPoller 承担。</summary>
    private void StartApiPolling()
    {
        (string controller, string? secret) = ResolveActiveController();
        _apiClient = new MihomoApiClient(controller, secret);
        _poller = new ApiStatusPoller(
            _apiClient,
            intervalProvider: () => _mainWindowVisible ? ForegroundPollInterval : BackgroundPollInterval);
        _poller.StatusChanged += status =>
        {
            Dispatcher.UIThread.Post(RefreshPresentationState);
            Dispatcher.UIThread.Post(() => UpdateMachineStatusDot(null));
            if (status == ApiHealth.Healthy && !_coreSettingsLoaded)
            {
                Dispatcher.UIThread.Post(() => _ = LoadCoreSettingsSnapshotAsync());
            }

            // 内核就绪信号消费：挂起意图未消费时走既有恢复链开系统代理
            if (status == ApiHealth.Healthy)
            {
                Dispatcher.UIThread.Post(() => _ = ConsumeLaunchRestoreOnCoreReadyAsync());
                _ = Task.Run(RememberLastGoodIfRunning);   // W2：内核真跑起来才记 last-good（rememberRunningConfig 语义）
            }
        };
        _poller.VersionChanged += _ => Dispatcher.UIThread.Post(() =>
        {
            RefreshPresentationState();
            RefreshTunMipsSupport();   // 内核版本就绪后刷新 mips 门槛（源：isMipsStackSupported）
        });
        _poller.ErrorLogged += message => Dispatcher.UIThread.Post(() => AppendLog($"[api] {message}"));
        _poller.StatusChanged += status => FatalLog.Info($"api-health {status}");
        _poller.Start();
    }

    /// <summary>API 就绪后拉一次内核运行配置（核心设置区初始化；不触发 PATCH）。</summary>
    private async Task LoadCoreSettingsSnapshotAsync()
    {
        if (_coreSettingsLoaded)
        {
            return;
        }

        try
        {
            long generation = _apiClient!.Generation;
            ConfigSnapshot snapshot = await _apiClient.RequestAsync<ConfigSnapshot>(MihomoEndpoint.GetConfigs());
            if (_apiClient.Generation != generation)
            {
                return;   // W1：切机前在途的旧目标快照不落设置页（下次 healthy 重拉新目标）
            }

            _coreSettingsLoaded = true;
            await Dispatcher.UIThread.InvokeAsync(() =>
            {
                _settingsPage?.CoreSettings.ApplySnapshot(
                    snapshot.AllowLan, snapshot.Ipv6, snapshot.TcpConcurrent, snapshot.LogLevel,
                    snapshot.MixedPort, snapshot.Port, snapshot.SocksPort, snapshot.RedirPort, snapshot.TproxyPort);
                if (_settingsPage is { } settingsPage)
                {
                    settingsPage.CoreSettings.ExternalControllerText = ResolveActiveController().Controller;   // A5 外部控制只读
                }

                _proxyPage?.ApplyMode(snapshot.Mode ?? "rule");
                _trayMenu?.SetModeChecked(snapshot.Mode ?? "rule");
                _logsPage?.SyncLogLevel(snapshot.LogLevel ?? "info");   // IL3QKV-2：启动快照级别→日志页显示（默认值对齐 WPF）
                _tunSection?.ApplySnapshot(snapshot.TunEnabled ?? false, snapshot.Tun?.Stack);   // 运行态显示同步（源：AppViewModel+Polling 的 tunStack 同步）
                _ = RestoreTunAtStartupAsync();   // API 就绪后的 TUN 恢复链路（源：validate/verify/align 三连）
                ApplyControllerUiUrl(snapshot);
            });
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            // API 未就绪/瞬断：静默等待下次 healthy 事件重试
            _ = error;
        }
    }

    /// <summary>WebUI 入口地址刷新（源：applyExternalUIConfiguration + makeControllerUIURL）。</summary>
    private void ApplyControllerUiUrl(ConfigSnapshot snapshot)
    {
        (string controller, string? secret) = ResolveActiveController();
        bool configured = !string.IsNullOrWhiteSpace(snapshot.ExternalUiUrl);
        _controllerUiUrl = ControllerWebUiUrl.Build(
            controller, secret, configured, snapshot.ExternalUiName);
    }

    private void OpenControllerWebUI()
    {
        try
        {
            System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(_controllerUiUrl) { UseShellExecute = true });
        }
        catch (Exception error)
        {
            AppendLog(L("log.webui.open_failed", error.Message));
        }
    }

    // ---- 代理页（M2-4：信息架构源 ProxyTabView 的分组卡；源 WPF App.xaml.cs SetupProxyPage） ----

    private void SetupProxyPage()
    {
        _proxyBoard = new ProxyBoardService(_apiClient!);
        _proxyPage = new ProxyPageViewModel(
            _proxyBoard,
            message => Dispatcher.UIThread.Post(() => AppendLog(message)),
            () => _processManager?.IsRunning == true);
        _proxyPage.ModeChanged += mode =>
        {
            _trayMenu?.SetModeChecked(mode);
            _ = PatchModeAsync(mode);
        };
        _mainWindow.SetProxyPage(_proxyPage);

        // Provider 区（M5-5：源 proxyProvidersSection——更新全部/单刷/healthcheck）
        _proxyProviders = new ProxyProvidersSectionViewModel();
        _proxyProviders.UpdateAllRequested += () => _ = UpdateAllProvidersAsync();
        _proxyProviders.UpdateProviderRequested += name => _ = UpdateProviderAsync(name);
        _proxyProviders.HealthcheckProviderRequested += name => _ = HealthcheckProviderAsync(name);
        _mainWindow.SetProxyProvidersSection(_proxyProviders);

        // 一键测全部分组（M5-6：源 refreshAllGroupLatencies——hidden 视开关、并发组测速）
        _proxyPage.TestAllGroupsRequested += () => _ = TestAllGroupsAsync();

        // traffic WS 流（M1 的 StreamCoordinator：重连去抖复用）
        _streams = new StreamCoordinator
        {
            ShouldReconnect = () => _processManager?.IsRunning == true,
            OnDisconnect = (key, message) =>
                Dispatcher.UIThread.Post(() => AppendLog(L("log.stream.disconnected", key, message))),
        };
        StartTrafficStream();
        StartMemoryStream();

        // 代理 tab 前台时的分组刷新（源：medium 频率 4s 随 tab 激活）
        _proxyRefreshTimer = new System.Threading.Timer(
            _ => Dispatcher.UIThread.Post(() => _ = RefreshProxyBoardAsync()),
            null,
            TimeSpan.FromSeconds(2),
            TimeSpan.FromSeconds(4));
    }

    private void StartTrafficStream()
    {
        _streams!.Start(
            "traffic",
            () => _apiClient!.CreateWebSocketConnection(MihomoEndpoint.Traffic()),
            StreamGenerationGuard.Wrap(() => _apiClient!.Generation, HandleTrafficPayload));
    }

    /// <summary>memory WS 流（IL3QGX：第四条流，与 traffic 同生命周期——内核运行期常开，
    /// TrafficSummary 是状态栏/页脚汇总，面板关闭也要有值，不照搬 Mac 仅代理 tab 口径，D3）。</summary>
    private void StartMemoryStream()
    {
        _streams!.Start(
            "memory",
            () => _apiClient!.CreateWebSocketConnection(MihomoEndpoint.Memory()),
            StreamGenerationGuard.Wrap(
                () => _apiClient!.Generation,
                payload => MemoryStreamWire.HandleMemoryPayload(
                    payload,
                    () => _proxyPage,
                    action => Dispatcher.UIThread.Post(action),
                    () => _mainWindow.SetStatusMisc(_proxyPage?.StatusMiscText ?? string.Empty),
                    OnMemorySampleForGuard)));
    }

    // ---- 内核内存守护（IL3QHI，MEMORY 稿 §2.2/§2.3：memory 流常开数据面零改动，样本喂状态机） ----

    private void SetupMemoryGuard()
    {
        _memoryGuard.SetLevel(MemoryGuardSettingsViewModel.ParseLevel(_settingsStore.Load().MemoryGuardLevel));
        _memoryGuardSettings = new MemoryGuardSettingsViewModel();
        _memoryGuardSettings.Restore(_memoryGuard.Level);
        _memoryGuardSettings.LevelChanged += OnMemoryGuardLevelChanged;
        _mainWindow.SetMemoryGuardSettings(_memoryGuardSettings);
#if DEBUG
        StartFakeMemoryGuardSourceIfRequested();
#endif
    }

    private void OnMemoryGuardLevelChanged(MemoryGuardLevel level)
    {
        _memoryGuard.SetLevel(level);   // 档位变更/重设＝重新启用（熔断恢复口径 D3）
        _settingsStore.Save(_settingsStore.Load() with { MemoryGuardLevel = level.ToString() });
        AppendLog(L("log.memory_guard.level_changed", CoreL10n.T(level.LabelKey())));
    }

    /// <summary>memory 流样本入口（UI 线程）：FAKE 源激活时接管守护喂入（真实样本仍刷 UI）。</summary>
    private void OnMemorySampleForGuard(long inuseBytes)
    {
#if DEBUG
        if (_fakeMemoryGuardActive)
        {
            return;
        }
#endif
        FeedMemoryGuardSample(inuseBytes);
    }

    private void FeedMemoryGuardSample(long inuseBytes)
    {
        // lovitus 守卫同型：远程目标/内核未运行不喂（重启链需要运行中内核）
        if (_remoteStore?.IsRemoteTarget == true || _processManager?.IsRunning != true)
        {
            return;
        }

        MemoryGuardSampleResult result = _memoryGuard.OnSample(inuseBytes, DateTimeOffset.UtcNow);
        if (result.ShouldRestart)
        {
            TriggerMemoryGuardRestart(result, inuseBytes);
        }
    }

    /// <summary>守护重启：走既有 RestartCoreManualAsync 链（口径参数区分，不新造第二条重启管线）；
    /// balloon 通知在链尾（重启了/熔断了各一次，D5 BOSS 已拍；熔断优先于重启文案）。</summary>
    private void TriggerMemoryGuardRestart(MemoryGuardSampleResult result, long inuseBytes)
    {
        string memoryText = ConnectionsPageViewModel.FormatBytes(inuseBytes);
        string thresholdText = ConnectionsPageViewModel.FormatBytes(_memoryGuard.Level.ThresholdBytes() ?? 0);
        AppendLog(L("log.memory_guard.triggered", memoryText, thresholdText));
        _ = Dispatcher.UIThread.InvokeAsync(async () =>
        {
            try
            {
                await RestartCoreManualAsync(isGuardTriggered: true);
            }
            finally
            {
                _memoryGuard.SetRestartInFlight(false);
                if (result.JustBroken)
                {
                    AppendLog(L("log.memory_guard.broken", MemoryGuardStateMachine.MaxConsecutiveRestarts));
                    _tray?.ShowBalloon(
                        L("memory_guard.notify.title"),
                        L("memory_guard.notify.broken", MemoryGuardStateMachine.MaxConsecutiveRestarts));
                }
                else if (_processManager?.IsRunning == true)
                {
                    _tray?.ShowBalloon(
                        L("memory_guard.notify.title"),
                        L("memory_guard.notify.restarted", memoryText, thresholdText));
                }
            }
        });
    }

#if DEBUG
    /// <summary>L3 注入入口（稿 I10 a 方案：CLASHBARX_MEMORY_GUARD_FAKE 仅 Debug 构建生效，
    /// Release 产物零面）。leak＝持续超阈→重启→冷却→熔断全链；recover＝超阈 10 样本后回落；
    /// spike＝单尖峰（去抖防误杀验证）。1s 一个假样本，真实流样本不再喂守护。</summary>
    private void StartFakeMemoryGuardSourceIfRequested()
    {
        string? mode = Environment.GetEnvironmentVariable("CLASHBARX_MEMORY_GUARD_FAKE");
        if (string.IsNullOrWhiteSpace(mode))
        {
            return;
        }

        _fakeMemoryGuardMode = mode.Trim().ToLowerInvariant();
        _fakeMemoryGuardActive = true;
        _fakeMemoryGuardTimer = new System.Threading.Timer(
            _ => Dispatcher.UIThread.Post(() => FeedMemoryGuardSample(NextFakeMemoryBytes())),
            null,
            TimeSpan.FromSeconds(1),
            TimeSpan.FromSeconds(1));
        AppendLog($"[memory-guard fake] source active: {_fakeMemoryGuardMode}");
    }

    private long NextFakeMemoryBytes()
    {
        long threshold = _memoryGuard.Level.ThresholdBytes() ?? 500L * 1024 * 1024;
        int index = _fakeMemoryGuardSampleIndex++;
        return _fakeMemoryGuardMode switch
        {
            "recover" => index < 10 ? threshold + 1024 * 1024 : threshold / 2,
            "spike" => index == 0 ? threshold + 1024 * 1024 : threshold / 2,
            _ => threshold + 1024 * 1024,
        };
    }
#endif

    /// <summary>traffic WS payload 解码+UI 编组（lambda 体提取成方法——泛型 STJ 调用的
    /// IL2026/IL3050 报在 lambda 体内而 UnconditionalSuppressMessage 无法挂 lambda）。</summary>
    [UnconditionalSuppressMessage("Trimming", "IL2026:RequiresUnreferencedCode",
        Justification = "JsonSerializerOptions 已配 ClashBarJsonContext source-gen resolver（批1 架构，JIT/AOT 同路径，未登记类型 JIT 即抛）；Encoder 等行为仅存在于 options，context 重载无法等价表达")]
    [UnconditionalSuppressMessage("Aot", "IL3050:RequiresDynamicCode",
        Justification = "同上：resolver 为 source-gen，无运行时代码生成")]
    private async Task HandleTrafficPayload(ReadOnlyMemory<byte> payload)
    {
        {
            try
            {
                    TrafficSnapshot? snapshot = JsonSerializer.Deserialize<TrafficSnapshot>(
                        payload.Span, JsonSharedOptions.Json);
                    if (snapshot != null)
                    {
                        await Dispatcher.UIThread.InvokeAsync(() =>
                        {
                            _proxyPage?.UpdateTraffic(
                                snapshot.Up, snapshot.Down, snapshot.UpTotal, snapshot.DownTotal);
                            _trayTraffic = _proxyPage?.TrafficSummary ?? string.Empty;
                            UpdateTrayToolTip();
                            UpdateFlyoutRates(snapshot.Down, snapshot.Up);
                            _mainWindow.SetStatusRate(_proxyPage?.StatusDownText ?? "↓ —", _proxyPage?.StatusUpText ?? "↑ —");
                        });
                    }
                }
                catch (JsonException)
                {
                    // 噪声/半包 payload 丢弃（normalize 已滤常见噪声）
                }
        catch (Exception error)
        {
            // 解码侧意外异常必须编组到 UI 线程记录，绝不能在线程池直调 UI 控件
            //（否则异常会循环触发断线重连，流量摘要永远归零）
            Dispatcher.UIThread.Post(() => AppendLog(L("log.traffic.handle_failed", error.Message)));
        }
        }
    }

    /// <summary>flyout 速率与 spark（60 点固定窗：满 60 丢最旧，不满 60 也按索引均分——不按数据长度拉伸）。</summary>
    private void UpdateFlyoutRates(long downBytes, long upBytes)
    {
        if (_flyout is null)
        {
            return;
        }

        const int windowSize = 60;
        lock (_flyoutSpark)
        {
            _flyoutSpark.Add(downBytes);
            while (_flyoutSpark.Count > windowSize)
            {
                _flyoutSpark.RemoveAt(0);
            }
        }

        (string downValue, string downUnit) = SplitRate(downBytes);
        (string upValue, string upUnit) = SplitRate(upBytes);
        lock (_flyoutSpark)
        {
            _flyout.ApplyRates(downValue, downUnit, upValue, upUnit, _flyoutSpark.ToArray());
        }
    }

    private static (string Value, string Unit) SplitRate(long bytesPerSecond) => bytesPerSecond switch
    {
        >= 1024L * 1024 * 1024 => ($"{bytesPerSecond / (1024.0 * 1024 * 1024):F1}", "GB/s"),
        >= 1024L * 1024 => ($"{bytesPerSecond / (1024.0 * 1024):F1}", "MB/s"),
        >= 1024 => ($"{bytesPerSecond / 1024.0:F1}", "KB/s"),
        _ => ($"{bytesPerSecond}", "B/s"),
    };

    private async Task RefreshProxyBoardAsync()
    {
        if (DumpFreezeUiRefresh)
        {
            return;
        }

        bool flyoutVisible = _flyoutWindow?.IsVisible == true;
        if ((!flyoutVisible && _mainWindow is not { IsVisible: true, IsProxyTabSelected: true })
            || _processManager?.IsRunning != true)
        {
            return;
        }

        if (flyoutVisible)
        {
            _ = SyncFlyoutQuickNodesAsync();
        }

        try
        {
            long generation = _apiClient?.Generation ?? 0;
            ProxyBoard board = await _proxyBoard!.RefreshAsync();
            if (_apiClient is null || _apiClient.Generation != generation)
            {
                return;   // W1：切机后旧机响应不落 UI
            }

            // TL-14：刷新重建分组会触发选中项 BringIntoView 冒泡致页自动滚到当前节点组；保偏移抑制
            _mainWindow.UpdateProxyPreservingScroll(() =>
            {
                _proxyPage?.ApplyBoard(board);
                _proxyProviders?.ApplyProviders(board.Providers);
            });
            _lastProxyRefreshError = null;   // 成功即清除指纹，下次失败可再记录
        }
        catch (Exception error)
        {
            // 连续失败按指纹去重记录（避免每 4 秒刷屏）
            string fingerprint = error.GetType().FullName + ":" + error.Message;
            if (_lastProxyRefreshError != fingerprint)
            {
                _lastProxyRefreshError = fingerprint;
                AppendLog(L("log.proxy.board_refresh_failed", error.Message));
            }
        }
    }

    /// <summary>切换分流模式（rule/global/direct；PATCH /configs 即时生效）。</summary>
    private async Task PatchModeAsync(string mode)
    {
        try
        {
            await _apiClient!.RequestNoResponseAsync(
                MihomoEndpoint.PatchConfigs(new JsonObject { ["mode"] = mode }));
            string label = ModeLabel(mode);
            AppendLog(L("log.mode.switched", label));
            ShowTransientMessage(L("log.tray.mode_changed", label));
            _mainWindow.ShowInfoToast(L("log.tray.mode_changed", label));
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            AppendLog(L("log.mode.switch_failed", error.Message));
        }
    }

    /// <summary>分流模式显示名（rule/global/direct→规则/全局/直连，随语言；toast/日志不再露英文键）。</summary>
    private static string ModeLabel(string mode) => mode switch
    {
        "rule" => CoreL10n.T("tray.menu.mode_rule"),
        "global" => CoreL10n.T("tray.menu.mode_global"),
        "direct" => CoreL10n.T("tray.menu.mode_direct"),
        _ => mode,
    };

    /// <summary>
    /// 测全部分组（源：refreshAllGroupLatencies——UI 已按 hidden/模式过滤后的分组集，
    /// 并发组测速；进行中态在 VM 上驱动按钮禁用）。
    /// </summary>
    private async Task TestAllGroupsAsync()
    {
        if (_proxyPage is null)
        {
            return;
        }

        _proxyPage.IsTestingAllGroupLatencies = true;
        try
        {
            bool allTimedOut = await TestAllGroupsCoreAsync().ConfigureAwait(true);
            // W6-4/W3-5：全组超时信号→三段式网络恢复（W-C 闭合）
            if (allTimedOut)
            {
                NoteAllGroupsTestTimedOut();
            }
        }
        catch (Exception error)
        {
            // IL3HVE B8：内层单组 catch 带 OCE 过滤器，WhenAll 聚合后的 OCE/超时穿透至此
            SafeUi.Fail(Trf("ToastLatencyTestFailed", error.Message), AppendLog, _mainWindow.ShowInfoToast);
        }
        finally
        {
            _proxyPage.IsTestingAllGroupLatencies = false;
        }
    }

    /// <summary>全组测速核心（返回是否全员超时）；恢复③阶段复用，不触发 W6-4 钩子（防重入）。</summary>
    private async Task<bool> TestAllGroupsCoreAsync()
    {
        if (_proxyPage is null)
        {
            return false;
        }

        List<ProxyGroupViewModel> groups = _proxyPage.Groups.ToList();
        bool[] outcomes = await Task.WhenAll(groups.Select(group => TestGroupAndApplyAsync(group.Name)))
            .ConfigureAwait(true);
        AppendLog(L("log.proxy.test_all_done", groups.Count));
        return outcomes.Length > 0 && outcomes.All(allTimedOut => allTimedOut);
    }

    /// <summary>单组测速并回填；返回是否「全员超时」（全 0，W6-4 全超时探测用）。错误/取消/陈旧世代返回 false。</summary>
    private async Task<bool> TestGroupAndApplyAsync(string groupName)
    {
        try
        {
            long generation = _apiClient?.Generation ?? 0;
            IReadOnlyDictionary<string, int> results = await _proxyBoard!
                .TestGroupAsync(groupName)
                .ConfigureAwait(true);
            if (_apiClient?.Generation != generation)
            {
                return false;   // W1：切机后旧机测速结果不落 UI
            }

            _proxyPage?.ApplyGroupTestResults(groupName, results);
            return results.Count > 0 && results.Values.All(delay => delay == 0);
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            AppendLog(L("log.proxy.group_test_failed", groupName, error.Message));
            return false;
        }
    }

    /// <summary>W6-4/W3-5 全组测速超时钩子（对齐 Mac scheduleAutoStartForNetworkRecoveryIfNeeded 触发面）：
    /// 留痕＋挂恢复意图并触发三段式（W-C 闭合；远程目标不触发）。</summary>
    private void NoteAllGroupsTestTimedOut()
    {
        AppendLog(L("log.proxy.all_groups_timeout"));
        TriggerNetworkRecoveryFromLatencyTimeout();
    }

    /// <summary>更新全部 provider（源：refreshAllProxyProviders——顶部按钮、进行中态、完成后回填）。</summary>
    private async Task UpdateAllProvidersAsync()
    {
        if (_proxyProviders is null || _proxyProviders.IsRefreshingAll)
        {
            return;
        }

        _proxyProviders.SetRefreshingAll(true);
        try
        {
            IReadOnlyList<string> updated = await _proxyBoard!.UpdateAllProvidersAsync().ConfigureAwait(true);
            ProxyBoard board = await _proxyBoard.RefreshAsync().ConfigureAwait(true);
            // IL3HVE A14：被调逐个静默跳过失败项，此前无条件报「已更新全部（N 个）」——
            // 全部失败时 N=0 与真无 provider 不可区分。board.Providers 与被调同用 OnlyRealProviders
            // 过滤（Core RefreshAsync → BuildBoard），故成功数与总数可比。
            int total = board.Providers.Count;
            if (total > 0 && updated.Count < total)
            {
                string message = Trf("ToastProviderUpdatePartialFailed", updated.Count, total);
                AppendLog(message);
                _mainWindow.ShowInfoToast(message, InfoBarSeverity.Error);
            }
            else
            {
                AppendLog(L("log.provider.update_all_done", updated.Count));
            }

            _proxyProviders.ApplyProviders(board.Providers);
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            string message = L("log.provider.update_all_failed", error.Message);
            AppendLog(message);
            _mainWindow.ShowInfoToast(message, InfoBarSeverity.Error);
        }
        finally
        {
            _proxyProviders.SetRefreshingAll(false);
        }
    }

    /// <summary>更新单个 provider（源：updateProxyProvider——行级刷新、更新中态）。</summary>
    private async Task UpdateProviderAsync(string providerName)
    {
        if (_proxyProviders is null)
        {
            return;
        }

        _proxyProviders.SetProviderUpdating(providerName, true);
        try
        {
            await _proxyBoard!.UpdateProviderAsync(providerName).ConfigureAwait(true);
            AppendLog(L("log.provider.updated", providerName));
            ProxyBoard board = await _proxyBoard.RefreshAsync().ConfigureAwait(true);
            _proxyProviders.ApplyProviderDetail(
                providerName, board.Providers.GetValueOrDefault(providerName));
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            AppendLog(L("log.provider.update_failed", providerName, error.Message));
        }
        finally
        {
            _proxyProviders?.SetProviderUpdating(providerName, false);
        }
    }

    /// <summary>provider healthcheck（源：providerActionButton(.healthcheck)）。</summary>
    private async Task HealthcheckProviderAsync(string providerName)
    {
        try
        {
            await _proxyBoard!.HealthcheckProviderAsync(providerName).ConfigureAwait(true);
            AppendLog(L("log.provider.healthcheck_submitted", providerName));
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            AppendLog(L("log.provider.healthcheck_failed", providerName, error.Message));
        }
    }

    // ---- 系统代理（意图/守护语义与启动恢复链） ----

    private void SetupSystemProxy()
    {
        var controller = new WindowsSystemProxyController();
        _systemProxy = new SystemProxyService(controller);
        _systemProxy.Logged += message => Dispatcher.UIThread.Post(() => AppendLog(message));
        _systemProxy.EnabledChanged += enabled => Dispatcher.UIThread.Post(() =>
        {
            _systemProxySection?.SetEnabled(enabled);
            if (_flyout is { } flyout)
            {
                flyout.IsSystemProxyOn = enabled;
            }
        });

        _proxyWatcher = new RegistryWatcher(
            WindowsSystemProxyController.InternetSettingsRegistryPath,
            () => Dispatcher.UIThread.Post(() => _systemProxy?.NotifyRegistryChanged()))
        {
            Logged = message => Dispatcher.UIThread.Post(() => AppendLog(message)),
        };
        _proxyWatcher.Start();

        // 网络页系统代理区块（开关 + 绕过列表）
        _systemProxySection = new SystemProxySectionViewModel(SaveSystemProxyBypassListAsync);
        _systemProxySection.LoadExceptions(_settingsStore.Load().SystemProxyBypassList);
        // IL3HVE B14：VM 保存失败经事件上抛到 App 层反馈（两层都不得静默）
        _systemProxySection.SaveFailed += message =>
            SafeUi.Fail(Trf("ToastBypassSaveFailed", message), AppendLog, _mainWindow.ShowInfoToast);
        // IL3HVE B16 同族：网络页开关与托盘入口共用 OnSystemProxyToggled（disable 分支此前裸奔）
        _systemProxySection.ToggleRequested += enable => _ = OnSystemProxyToggled(enable);
        _mainWindow.SetSystemProxySection(_systemProxySection);

        // 初始观测同步（外部工具可能已开/关代理）
        SystemProxySnapshot snapshot = _systemProxy.RefreshState();
        _systemProxySection.SetEnabled(snapshot.Enabled);

        // 既有退出记忆恢复链：开关开（且非启动开关来源）时收编为就绪后消费
        AppSettings saved = _settingsStore.Load();
        if (saved.SystemProxyEnabled && !saved.AutoEnableSystemProxyOnLaunch)
        {
            _ = EnableSystemProxyFromCoreConfigAsync(reason: "startup restore");
        }
    }

    private void EvaluateLaunchRestoreAtStartup()
    {
        AppSettings saved = _settingsStore.Load();
        // W9 D4：退出记忆改读清理结果 key（成功才挂恢复意图；失败/无前提不恢复，残留由 --cleanup-proxy 收）
        foreach (SystemProxyLaunchRestoreAction action in _launchRestore.EvaluateAtLaunch(
                     saved.AutoEnableSystemProxyOnLaunch, saved.SystemProxyQuitCleanupSucceeded))
        {
            if (action == SystemProxyLaunchRestoreAction.LogArmed)
            {
                Dispatcher.UIThread.Post(() => AppendLog(L("log.system_proxy.auto_enable_armed")));
            }
        }
    }

    private async Task ConsumeLaunchRestoreOnCoreReadyAsync()
    {
        // IL3HVE B5：启动自动恢复链，无用户成功预期——补 catch 只进日志页，不弹 Error toast
        try
        {
            if (_remoteStore?.IsRemoteTarget == true)
            {
                return;
            }

            _ = VerifyProcessRulesOnReadyAsync();   // W7：readiness /rules 读回 fail-closed 核验→confirm

            if (!_launchRestore.NoteCoreBootstrapCompleted().Contains(SystemProxyLaunchRestoreAction.ApplyRestore))
            {
                return;
            }

            if (await EnableSystemProxyFromCoreConfigAsync(reason: "startup restore"))
            {
                _launchRestore.RestoreConsumed();
            }
        }
        catch (Exception error)
        {
            AppendLog(Trf("ToastStartupRestoreFailed", error.Message));
        }
    }

    private void NoteLaunchRestoreCoreFailure()
    {
        if (_launchRestore.NoteCoreStartFailed().Contains(SystemProxyLaunchRestoreAction.LogSkipped))
        {
            Dispatcher.UIThread.Post(() => AppendLog(L("log.system_proxy.auto_enable_skipped")));
        }
    }

    private void NoteLaunchRestoreCoreTermination()
    {
        if (_launchRestore.NoteCoreTerminatedUnexpectedly().Contains(SystemProxyLaunchRestoreAction.LogSkipped))
        {
            Dispatcher.UIThread.Post(() => AppendLog(L("log.system_proxy.auto_enable_skipped")));
        }
    }

    private async Task SaveSystemProxyBypassListAsync()
    {
        // IL3HVE B14：Load/Save 此前在 try 段外（Save 无兜，磁盘/权限可抛）——用户点「保存」
        // 失败却无任何反馈，且 VM 侧待保存标记不复位
        try
        {
            IReadOnlyList<string> bypass =
                _systemProxySection?.NormalizedExceptions() ?? SystemProxySectionViewModel.DefaultBypassList.ToList();

            AppSettings saved = _settingsStore.Load();
            _settingsStore.Save(saved with { SystemProxyBypassList = bypass });

            if (_systemProxy?.ExpectedTarget is { } expected)
            {
                try
                {
                    var target = new SystemProxyTarget(expected.Host, expected.Port, bypass);
                    _systemProxy.Enable(target);
                    // IL3QKX：持久化「我最后写入的代理值」（稿 D11，--cleanup-proxy 逐字匹配来源）
                    _settingsStore.Save(_settingsStore.Load() with { SystemProxyLastServer = target.ServerDisplay });
                    AppendLog(L("log.system_proxy.bypass_saved_rewrite", bypass.Count));
                }
                catch (Exception error)
                {
                    AppendLog(L("log.system_proxy.bypass_rewrite_failed", error.Message));
                }
            }
            else
            {
                AppendLog(L("log.system_proxy.bypass_saved", bypass.Count));
            }
        }
        catch (Exception error)
        {
            SafeUi.Fail(Trf("ToastBypassSaveFailed", error.Message), AppendLog, _mainWindow.ShowInfoToast);
        }

        await Task.CompletedTask;
    }

    private async Task OnSystemProxyToggled(bool enable)
    {
        // IL3HVE B16：disable 分支的注册表写 + Save 此前全裸（enable 分支委托已自兜）；
        // 托盘与网络页两个入口共享本兜（同族）
        try
        {
            if (enable)
            {
                await EnableSystemProxyFromCoreConfigAsync(reason: "user toggle");
                return;
            }

            _systemProxy?.Disable();
            _settingsStore.Save(_settingsStore.Load() with { SystemProxyEnabled = false });
        }
        catch (Exception error)
        {
            SafeUi.Fail(Trf("ToastSystemProxyFailed", error.Message), AppendLog, _mainWindow.ShowInfoToast);
        }
    }

    /// <summary>开启系统代理：从 GET /configs 取混合端口后写入期望目标；返回是否设置成功。</summary>
    private async Task<bool> EnableSystemProxyFromCoreConfigAsync(string reason)
    {
        try
        {
            ConfigSnapshot config = await _apiClient!.RequestAsync<ConfigSnapshot>(MihomoEndpoint.GetConfigs());
            int mixedPort = config.MixedPort ?? 0;
            if (mixedPort <= 0)
            {
                AppendLog(L("log.system_proxy.no_mixed_port", reason));
                Dispatcher.UIThread.Post(() => _systemProxySection?.SetEnabled(false));
                _settingsStore.Save(_settingsStore.Load() with { SystemProxyEnabled = false });
                return false;
            }

            IReadOnlyList<string> bypass =
                _settingsStore.Load().SystemProxyBypassList ?? SystemProxyDefaults.DefaultBypassList;
            string proxyHost = _remoteStore?.ActiveMachine is { } machine ? machine.Host : "127.0.0.1";
            var target = new SystemProxyTarget(proxyHost, mixedPort, bypass);
            _systemProxy?.Enable(target);
            // IL3QKX：持久化最后写入值（稿 D11）；守护自愈用 _expected 同值回写，无需额外记录
            _settingsStore.Save(_settingsStore.Load() with { SystemProxyEnabled = true, SystemProxyLastServer = target.ServerDisplay });
            ShowTransientMessage(L("log.system_proxy.enabled", proxyHost, mixedPort));
            return true;
        }
        catch (Exception error)
        {
            AppendLog($"[system proxy] {reason}: {error.Message}");
            return false;
        }
    }

    // ---- SSID 策略 ----

    private void SetupSsidStrategy()
    {
        AppSettings saved = _settingsStore.Load();
        _ssidMonitor = new WlanSsidMonitor();
        _ssidMonitor.SsidChanged += ssid => Dispatcher.UIThread.Post(() => OnSsidChanged(ssid));

        _ssidStrategy = new SsidStrategySectionViewModel();
        _ssidStrategy.RestoreEnabled(saved.SsidStrategyEnabled);
        _ssidStrategy.ApplyBindings(LoadSsidStrategyRules());
        _ssidStrategy.EnabledToggled += enabled =>
        {
            SaveCurrentSettings();
            if (enabled)
            {
                _ssidMonitor?.Start();
                _ = ApplySsidStrategyForCurrentSsidAsync();
            }
            else
            {
                _ssidStrategyLastLogFingerprint = null;
                _ssidMonitor?.Stop();
            }
        };
        _ssidStrategy.BindCurrentRequested += OnBindCurrentSsidRequested;
        _ssidStrategy.RemoveBindingRequested += ssid =>
        {
            IReadOnlyList<SsidStrategyRule> next = SsidStrategyRule.Remove(ssid, LoadSsidStrategyRules());
            SaveSsidStrategyRules(next);
            AppendLog(L("log.ssid.unbound", ssid));
            _ = ApplySsidStrategyForCurrentSsidAsync();
        };
        _mainWindow.SetSsidStrategySection(_ssidStrategy);

        if (saved.SsidStrategyEnabled)
        {
            _ssidMonitor.Start();
        }
    }

    private void OnSsidChanged(string? ssid)
    {
        _ssidStrategy?.ApplyCurrentSsid(ssid);
        if (_ssidStrategy?.IsEnabled == true && _remoteStore?.IsRemoteTarget != true)
        {
            _ = ApplySsidStrategyForCurrentSsidAsync();
        }
    }

    private void OnBindCurrentSsidRequested()
    {
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        if (_ssidStrategy?.IsEnabled != true)
        {
            LogSsidStrategyOnce("warning", "enable-first", L("log.ssid.enable_first"));
            return;
        }

        string? currentSsid = _ssidMonitor?.PublishCurrentSsid();
        if (string.IsNullOrWhiteSpace(currentSsid))
        {
            AppendLog(L("log.ssid.ssid_unavailable"));
            return;
        }

        string? selectedConfig = _subscriptions?.GetSelectedFileName();
        if (string.IsNullOrWhiteSpace(selectedConfig))
        {
            AppendLog(L("log.ssid.no_selected_config"));
            return;
        }

        IReadOnlyList<SsidStrategyRule> rules = LoadSsidStrategyRules();
        if (rules.Any(rule => rule.Ssid == currentSsid && rule.ConfigFileName == selectedConfig))
        {
            // 重复绑定 → 解除（toggle 语义）
            IReadOnlyList<SsidStrategyRule> next = SsidStrategyRule.Remove(currentSsid, rules);
            SaveSsidStrategyRules(next);
            AppendLog(L("log.ssid.unbound", currentSsid));
            return;
        }

        IReadOnlyList<SsidStrategyRule> upserted = SsidStrategyRule.Upsert(currentSsid, selectedConfig, rules);
        SaveSsidStrategyRules(upserted);
        AppendLog(L("log.ssid.bound", currentSsid, selectedConfig));
        _ = ApplySsidStrategyForCurrentSsidAsync();
    }

    private async Task ApplySsidStrategyForCurrentSsidAsync()
    {
        // IL3HVE B2：本体此前无 catch。实证抛点＝_subscriptions.Select（文件不存在竞态显式 throw）
        // 与 ListConfigFiles 的目录枚举 IO；四个丢弃点（绑定/解绑/SSID 变化/启动）同族共享本兜。
        try
        {
            if (_ssidStrategy?.IsEnabled != true || _remoteStore?.IsRemoteTarget == true)
            {
                return;
            }

            string? currentSsid = _ssidMonitor?.QueryCurrentSsid();
            string? currentConfigName = _subscriptions?.GetSelectedFileName();
            IReadOnlyList<string> available = _subscriptions?.ListConfigFiles() ?? new List<string>();
            SsidStrategyResolution resolution = SsidStrategyResolver.Resolve(
                currentSsid, currentConfigName, LoadSsidStrategyRules(), available);

            switch (resolution.Kind)
            {
                case SsidStrategyResolutionKind.NoAction:
                    _ssidStrategyLastLogFingerprint = null;
                    break;

                case SsidStrategyResolutionKind.MissingConfig:
                    LogSsidStrategyOnce(
                        "warning",
                        $"missing-config:{resolution.ConfigFileName}",
                        L("log.ssid.config_missing", resolution.ConfigFileName));
                    break;

                case SsidStrategyResolutionKind.SwitchToConfig:
                    _ssidStrategyLastLogFingerprint = null;
                    string ssidDisplay = string.IsNullOrWhiteSpace(currentSsid) ? L("log.ssid.unknown_wifi") : currentSsid!;
                    AppendLog(L("log.ssid.switching", ssidDisplay, resolution.ConfigFileName));
                    _subscriptions!.Select(resolution.ConfigFileName!);
                    RefreshConfigList();
                    await ApplySelectedConfigAsync();
                    ShowTransientMessage(L("log.ssid.banner", ssidDisplay, resolution.ConfigFileName));
                    break;
            }
        }
        catch (Exception error)
        {
            SafeUi.Fail(Trf("ToastSsidStrategyFailed", error.Message), AppendLog, _mainWindow.ShowInfoToast);
        }
    }

    [UnconditionalSuppressMessage("Trimming", "IL2026:RequiresUnreferencedCode",
        Justification = "JsonSerializerOptions 已配 ClashBarJsonContext source-gen resolver（批1 架构，JIT/AOT 同路径，未登记类型 JIT 即抛）；Encoder 等行为仅存在于 options，context 重载无法等价表达")]
    [UnconditionalSuppressMessage("Aot", "IL3050:RequiresDynamicCode",
        Justification = "同上：resolver 为 source-gen，无运行时代码生成")]
    private IReadOnlyList<SsidStrategyRule> LoadSsidStrategyRules()
    {
        try
        {
            string json = _settingsStore.Load().SsidStrategyRulesJson;
            if (string.IsNullOrWhiteSpace(json))
            {
                return Array.Empty<SsidStrategyRule>();
            }

            // 批1 遗留死点批3 落点：SSID 规则 JSON 走 Core 上下文（AOT 无反射兜底；类型已登记）
            return SsidStrategyRule.Normalize(
                JsonSerializer.Deserialize<List<SsidStrategyRule>>(
                    json, ClashBarX.Core.Json.JsonSharedOptions.Json) ?? new());
        }
        catch (JsonException)
        {
            return Array.Empty<SsidStrategyRule>();
        }
    }

    [UnconditionalSuppressMessage("Trimming", "IL2026:RequiresUnreferencedCode",
        Justification = "JsonSerializerOptions 已配 ClashBarJsonContext source-gen resolver（批1 架构，JIT/AOT 同路径，未登记类型 JIT 即抛）；Encoder 等行为仅存在于 options，context 重载无法等价表达")]
    [UnconditionalSuppressMessage("Aot", "IL3050:RequiresDynamicCode",
        Justification = "同上：resolver 为 source-gen，无运行时代码生成")]
    private void SaveSsidStrategyRules(IReadOnlyList<SsidStrategyRule> rules)
    {
        string json = JsonSerializer.Serialize(
            rules.ToList(), ClashBarX.Core.Json.JsonSharedOptions.Json);
        _settingsStore.Save(_settingsStore.Load() with { SsidStrategyRulesJson = json });
        _ssidStrategy?.ApplyBindings(rules);
    }

    private void LogSsidStrategyOnce(string level, string fingerprint, string message)
    {
        if (_ssidStrategyLastLogFingerprint == fingerprint)
        {
            return;
        }

        _ssidStrategyLastLogFingerprint = fingerprint;
        AppendLog(message);
        _ = level;
    }

    // ---- 服务连通性（纯观察探测） ----

    private void SetupServiceChecks()
    {
        _serviceCheckStore = new ServiceCheckStore(
            new ServiceCheckEngine(),
            loadJson: () => _settingsStore.Load().ServiceChecksEntriesJson,
            persistJson: json => _settingsStore.Save(_settingsStore.Load() with { ServiceChecksEntriesJson = json }));

        _serviceChecks = new ServiceChecksSectionViewModel(id => _serviceCheckStore.FindEntry(id));
        _serviceChecks.ApplyEntries(_serviceCheckStore.Entries);
        _serviceChecks.EntryCommitRequested += draft =>
        {
            if (_serviceCheckStore.FindEntry(draft.Id) is not null)
            {
                _serviceCheckStore.UpdateEntry(draft);
            }
            else
            {
                _serviceCheckStore.AddEntry(draft);
            }
        };
        _serviceChecks.EntryToggleRequested += id => _serviceCheckStore.ToggleEnabled(id);
        _serviceChecks.EntryRemoveRequested += id => _serviceCheckStore.RemoveEntry(id);
        _mainWindow.SetServiceChecksSection(_serviceChecks);

        // 状态回填编组到 UI 线程（StatusChanged 可能从探测线程发出）
        _serviceCheckStore.EntriesChanged += () =>
            Dispatcher.UIThread.Post(() => _serviceChecks?.ApplyEntries(_serviceCheckStore!.Entries));
        _serviceCheckStore.StatusChanged += id =>
            Dispatcher.UIThread.Post(() => _serviceChecks?.ApplyStatus(id, _serviceCheckStore!.StatusOf(id)));

        // 面板可见性（最小化时 IsVisible 不变，联动 WindowState；Show 早于订阅时主动对齐一次）
        _mainWindow.PropertyChanged += OnMainWindowPropertyChanged;
        UpdateServiceChecksPanelPresented();
    }

    private void OnMainWindowPropertyChanged(object? sender, AvaloniaPropertyChangedEventArgs e)
    {
        if (e.Property == Window.IsVisibleProperty || e.Property == Window.WindowStateProperty)
        {
            UpdateServiceChecksPanelPresented();
        }
    }

    private void UpdateServiceChecksPanelPresented() =>
        _serviceCheckStore?.SetPanelPresented(
            _mainWindow is { IsVisible: true, WindowState: not WindowState.Minimized });

    // ---- 代理守护 ----

    private void SetupProxyGuard()
    {
        AppSettings settings = _settingsStore.Load();
        _guardIntervalSeconds = Math.Max(ProxyGuardService.MinimumIntervalSeconds, settings.ProxyGuardIntervalSeconds);

        _proxyGuard = new ProxyGuardService(
            _apiClient!,
            ProbeViaCoreProxyAsync,
            () => _guardIntervalSeconds,
            canProbe: () => _processManager?.IsRunning == true
                && _remoteStore?.IsRemoteTarget != true
                && _poller?.Status == ApiHealth.Healthy);
        _proxyGuard.Logged += (level, message) =>
            Dispatcher.UIThread.Post(() => AppendLog($"[guard] {message}"));
        _proxyGuard.ProbeCompleted += state =>
            Dispatcher.UIThread.Post(() => _guardSettings?.ApplyProbeState(state));
        _proxyGuard.RecoveryCompleted += notice => Dispatcher.UIThread.Post(() =>
        {
            string message = notice.Succeeded
                ? notice.SwitchTarget is { } target
                    ? CoreL10n.T("guard.notify.recovered_switched", notice.OutageMinutes, target)
                    : CoreL10n.T("guard.notify.recovered_plain", notice.OutageMinutes)
                : CoreL10n.T("guard.notify.exhausted", notice.RetryRounds);
            ShowTransientMessage(message);
            // TL-108：统一瞬态 toast（左下 4s 自动隐藏；右上常驻浮条已退役）
            _mainWindow.ShowInfoToast(
                message,
                notice.Succeeded ? InfoBarSeverity.Success : InfoBarSeverity.Error);
            // flyout 历史：守护自愈行（目标节点 ← 守护候选；分钟+恢复语义）
            if (_flyout is { } flyout && notice.Succeeded)
            {
                string recoveredTarget = notice.SwitchTarget ?? "—";
                flyout.PushHistory(new FlyHistoryItemViewModel(
                    Geo.Shield,
                    $"{recoveredTarget} ← {flyout.NodeName}",
                    string.Format(Res("FlyoutHistoryGuardRecovered") ?? "守护自愈 · {0} 分钟恢复", notice.OutageMinutes),
                    DateTime.Now.ToString("HH:mm")));
            }
        });

        _guardSettings = new ProxyGuardSettingsViewModel(CheckGuardNowAsync, () => _processManager?.IsRunning == true);
        _guardSettings.Restore(settings.ProxyGuardEnabled, _guardIntervalSeconds);
        _guardSettings.GuardToggled += OnGuardToggled;
        _guardSettings.IntervalChanged += seconds =>
        {
            _guardIntervalSeconds = seconds;
            SaveCurrentSettings();
        };
        _mainWindow.SetGuardSettings(_guardSettings);

        if (settings.ProxyGuardEnabled)
        {
            // IL3QKY：CLI 触发的首启先立即探一次再进周期循环（Core probeImmediately 已就位，零改动）；
            // CLI 触发不越过用户开关（WPF startProxyGuardIfNeeded 的 guard proxyGuardEnabled 语义）
            bool cliTrigger = Environment.GetCommandLineArgs()
                .Contains(ProxyGuardService.CliTriggerArgument, StringComparer.OrdinalIgnoreCase);
            _proxyGuard.Start(probeImmediately: cliTrigger);
        }

        StartGuardTriggerListener();
        StartExitListener();
    }

    /// <summary>监听 --proxy-guard CLI 触发：守护运行中才立即探测（WPF StartGuardTriggerListener 同语义）。
    /// 专用后台线程阻塞 WaitOne（不占线程池、无 Task 丢弃）；Dispose 关事件 → ObjectDisposedException 退循环。</summary>
    private void StartGuardTriggerListener()
    {
        EventWaitHandle triggerEvent = CliChannels.CreateGuardTriggerListener();
        _guardTriggerEvent = triggerEvent;
        var thread = new Thread(() =>
        {
            while (true)
            {
                bool signaled;
                try
                {
                    signaled = triggerEvent.WaitOne();
                }
                catch (ObjectDisposedException)
                {
                    return;
                }

                if (!signaled)
                {
                    return;
                }

                if (_proxyGuard is { IsRunning: true } guard)
                {
                    try
                    {
                        guard.ProbeNowAsync().GetAwaiter().GetResult();
                    }
                    catch (Exception error)
                    {
                        FatalLog.Note("[guard-trigger] probe failed: " + error.Message);
                    }
                }
            }
        })
        { IsBackground = true, Name = "clashbarx-guard-trigger-listener" };
        thread.Start();
    }

    /// <summary>监听卸载器 --exit 通知：走既有正常退出链 RequestExit → Shutdown → Dispose（关代理），
    /// 不新造第二条退出路径（稿 §2.4）。专用后台线程，Dispose 关事件退循环。</summary>
    private void StartExitListener()
    {
        EventWaitHandle exitEvent = CliChannels.CreateExitListener();
        _exitEvent = exitEvent;
        var thread = new Thread(() =>
        {
            while (true)
            {
                bool signaled;
                try
                {
                    signaled = exitEvent.WaitOne();
                }
                catch (ObjectDisposedException)
                {
                    return;
                }

                if (!signaled)
                {
                    return;
                }

                Dispatcher.UIThread.Post(_mainWindow.RequestExit);
            }
        })
        { IsBackground = true, Name = "clashbarx-exit-listener" };
        thread.Start();
    }

    private async Task<bool> ProbeViaCoreProxyAsync(CancellationToken cancellationToken)
    {
        try
        {
            ConfigSnapshot config = await _apiClient!.RequestAsync<ConfigSnapshot>(
                MihomoEndpoint.GetConfigs(), cancellationToken);
            int mixedPort = config.MixedPort ?? 0;
            return mixedPort > 0
                && await ProxyGuardProbe.ProbeAsync(ProxyGuardService.DefaultProbeUrl, mixedPort, null, cancellationToken);
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            return false;
        }
    }

    private async Task CheckGuardNowAsync()
    {
        if (_proxyGuard is null)
        {
            return;
        }

        if (!_proxyGuard.IsRunning)
        {
            _proxyGuard.Start();
        }

        await _proxyGuard.ProbeNowAsync();
    }

    private void OnGuardToggled(bool enabled)
    {
        if (enabled)
        {
            _proxyGuard?.Start();
        }
        else
        {
            _proxyGuard?.Stop();
        }

        SaveCurrentSettings();
    }

    // ---- 设置页 ----

    private void SetupSettingsPage()
    {
        AppSettings saved = _settingsStore.Load();
        var appearance = saved.AppearanceMode switch
        {
            "light" => AppAppearanceMode.Light,
            "dark" => AppAppearanceMode.Dark,
            _ => AppAppearanceMode.System,
        };
        var language = saved.Language == "en" ? AppLanguage.English : AppLanguage.ChineseSimplified;

        _settingsPage = new SettingsPageViewModel
        {
            LaunchAtLoginRequested = enabled =>
            {
                // 值名 ClashBarX（与 WPF 轨互不抢自启项）；写后复核失败抛错
                // 由 VM 回滚开关并置行内错误提示（源：WPF LaunchAtLoginService.Apply 语义）
                AutostartService.Apply(enabled, Environment.ProcessPath!);
                SaveCurrentSettings();
                return Task.CompletedTask;
            },
        };
        _settingsPage.CoreSettings.PatchConfigAsync = async (key, value) =>
        {
            // W4 §9-2：远程目标纯只读——仅端口草稿白名单可 PATCH 远程，其余本机设置键屏蔽
            // （现状无远程过滤已实测：PATCH 可达远程机；加 guard 后非端口键被阻断，L3 佐证）。
            if (_remoteStore?.IsRemoteTarget == true && !IsRemoteEditablePortKey(key))
            {
                AppendLog(L("log.settings.patch_blocked_remote", key));
                return;
            }

            try
            {
                await _apiClient!.RequestNoResponseAsync(
                    MihomoEndpoint.PatchConfigs(new JsonObject { [key] = WrapPatchValue(value) }));
            }
            catch (Exception error) when (error is not OperationCanceledException)
            {
                AppendLog(L("log.settings.patch_failed", key, error.Message));
            }
        };
        // IL3HVE B13：VM 层无日志/toast 通道，失败经事件上抛到 App 层（两层都不得静默）
        _settingsPage.CoreSettings.PatchFailed += (key, message) =>
            SafeUi.Fail(Trf("ToastSettingsSaveFailed", $"{key}: {message}"), AppendLog, _mainWindow.ShowInfoToast);
        _settingsPage.CoreSettings.RestoreCloseConnections(saved.CloseConnectionsOnSwitch);
        _settingsPage.CoreSettings.CloseConnectionsChanged += _ => SaveCurrentSettings();
        // IL3QKV-2：设置页→日志页级别显示同步（与 SetupLogsPage 的反向订阅成对；WPF App.xaml.cs 同位）。
        // 两个 SyncLogLevel 都只发 PropertyChanged 不发 LogLevelChanged，双向订阅不回环（稿 §2.3 已确证）
        _settingsPage.CoreSettings.LogLevelChanged += level => Dispatcher.UIThread.Post(() => _logsPage?.SyncLogLevel(level));

        var maintenance = new MaintenanceService(_apiClient!);
        _settingsPage.UpgradeGeoRequested = async () =>
        {
            await maintenance.UpgradeGeoAsync();
            string message = L("log.maintenance.geo_updated");
            AppendLog($"[maintenance] {message}");
            return message;
        };
        _settingsPage.UpgradeCoreRequested = async () =>
        {
            CoreUpgradeResult result = await maintenance.UpgradeCoreWithResultAsync();
            string message = result.Outcome switch
            {
                CoreUpgradeOutcome.AlreadyLatest => result.Version is { Length: > 0 } latestVersion
                    ? L("log.maintenance.core_latest_version", latestVersion)
                    : L("log.maintenance.core_latest"),
                CoreUpgradeOutcome.Failed => L("maintenance.failed", result.Message ?? L("log.tun.unknown_error")),
                _ => result.Message is { Length: > 0 } detail
                    ? L("log.maintenance.core", result.Status ?? L("log.maintenance.submitted"), detail)
                    : L("log.maintenance.core_no_message", result.Status ?? L("log.maintenance.submitted")),
            };
            AppendLog($"[maintenance] {message}");
            return message;
        };
        _settingsPage.FlushFakeIPRequested = async () =>
        {
            await maintenance.FlushFakeIPCacheAsync();
            string message = L("log.maintenance.flush_fakeip");
            AppendLog($"[maintenance] {message}");
            return message;
        };
        _settingsPage.FlushDNSRequested = async () =>
        {
            await maintenance.FlushDNSCacheAsync();
            string message = L("log.maintenance.flush_dns");
            AppendLog($"[maintenance] {message}");
            return message;
        };
        _settingsPage.AppearanceChanged += mode =>
        {
            AppearanceManager.ApplyTheme(mode);
            SaveCurrentSettings();
        };
        // TL-34（BOSS 定值）：标题栏主题下拉砍掉；主题仅经设置页外观三选切换（AppearanceChanged 链应用+持久化）
        _settingsPage.SilentStartupChanged += _ => SaveCurrentSettings();
        _settingsPage.AutoEnableSystemProxyChanged += _ => SaveCurrentSettings();
        _settingsPage.LanguageChanged += languageChanged =>
        {
            AppearanceManager.ApplyLanguage(languageChanged);
            _settingsPage?.ReloadLocalizedTexts();
            SaveCurrentSettings();
            RefreshPresentationState();
            _serviceChecks?.RefreshLanguage();
            _mainWindow.SetStatusStripRelease(_availableAppUpdate);
            _mainWindow.RefreshChromeTexts();
        };

        // 关于与更新检查（应用自身走发版列表按 Windows 资产过滤）
        _releaseService = new AppReleaseService();
        string currentVersion = CurrentAppVersionText();
        _settingsPage.CurrentVersionText = currentVersion;
        _mainWindow.SetStatusStripVersion(currentVersion);
        _settingsPage.CheckUpdateRequested = async () =>
        {
            AppReleaseInfo? update = AppReleaseService.ResolveAvailableUpdate(
                await _releaseService!.FetchLatestWindowsReleaseAsync(currentVersion), currentVersion);
            Dispatcher.UIThread.Post(() => ApplyStatusStripRelease(update));
            return update;
        };
        _mihomoReleaseService = new AppReleaseService(
            latestReleaseUrl: "https://api.github.com/repos/MetaCubeX/mihomo/releases/latest");
        _settingsPage.CheckKernelUpdateRequested = async () =>
        {
            string kernelVersion = _lastKnownCoreVersion is { Length: > 0 } known ? known : "0.0.0";
            return AppReleaseService.ResolveAvailableUpdate(
                await _mihomoReleaseService.FetchLatestReleaseAsync(kernelVersion), kernelVersion);
        };
        _settingsPage.OpenReleasePageRequested += OpenReleasePageUrl;
        // 取证模式跳过启动更新检查（依赖网络、结果不定、改状态栏呈现；VISUAL_ALIGN_PLAN §4.1-3）
        if (!ForensicMode.IsVisualDump)
        {
            _ = CheckUpdateAtStartupAsync();
        }
        // TL-52：流量概览开关联动主窗状态栏速率段 + 飞窗速率/曲线（原只持久化无 UI 效果）
        _settingsPage.TrafficOverviewChanged += _ =>
        {
            SaveCurrentSettings();
            ApplyTrafficOverviewVisibility();
        };
        _settingsPage.Restore(appearance, language, saved.LaunchAtLogin, saved.ShowTrafficOverview, saved.SilentStartupEnabled, saved.AutoEnableSystemProxyOnLaunch);
        ApplyTrafficOverviewVisibility();
        _settingsPage.IsRemoteTarget = _remoteStore?.IsRemoteTarget == true;
        AppearanceManager.ApplyTheme(appearance);
        AppearanceManager.ApplyLanguage(language);
        _mainWindow.SetSettingsPage(_settingsPage);
        _mainWindow.SetProxyPortsSection(_settingsPage.CoreSettings);
    }

    private async Task CheckUpdateAtStartupAsync()
    {
        try
        {
            AppReleaseInfo? latest = await _releaseService!
                .FetchLatestWindowsReleaseAsync(CurrentAppVersionText())
                .ConfigureAwait(true);
            AppReleaseInfo? update = AppReleaseService.ResolveAvailableUpdate(latest, CurrentAppVersionText());
            Dispatcher.UIThread.Post(() =>
            {
                _settingsPage?.ApplyLatestRelease(latest);
                ApplyStatusStripRelease(update);
            });
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            Dispatcher.UIThread.Post(() => AppendLog(L("log.update_check.fetch_failed", error.Message)));
        }
    }

    private void ApplyStatusStripRelease(AppReleaseInfo? update)
    {
        _availableAppUpdate = update;
        _mainWindow.SetStatusStripRelease(update);
    }

    private void OpenReleasePageUrl(string url)
    {
        try
        {
            System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(url) { UseShellExecute = true });
        }
        catch (Exception error)
        {
            AppendLog(L("log.about.open_failed", error.Message));
        }
    }

    // ---- 内网前置代理 ----

    private void SetupCorpProxy()
    {
        // 须在给 _corpProxy 赋值前读：CurrentCorpProxySettings 对非空 VM 优先返回
        CorpProxySettings restored = CurrentCorpProxySettings();
        _corpProxy = new CorpProxySectionViewModel();
        _corpProxy.Restore(restored);
        _corpProxy.Changed += SaveCurrentSettings;
        _corpProxy.Committed += () => _ = ReloadForCorpProxyChangeAsync();
        _mainWindow.SetCorpProxySection(_corpProxy);
    }

    private CorpProxySettings CurrentCorpProxySettings()
    {
        if (_corpProxy is { } viewModel)
        {
            return viewModel.ToSettings();
        }

        AppSettings saved = _settingsStore.Load();
        return new CorpProxySettings(
            saved.CorpProxyEnabled, saved.CorpProxyHost, saved.CorpProxyPort,
            saved.CorpProxyUsername, saved.CorpProxyPassword);
    }

    private Task ReloadForCorpProxyChangeAsync()
    {
        if (_processManager?.IsRunning != true || _remoteStore?.IsRemoteTarget == true)
        {
            return Task.CompletedTask;
        }

        try
        {
            return ApplySelectedConfigAsync();
        }
        catch (Exception error)
        {
            AppendLog(L("log.corpproxy.reload_failed", error.Message));
            return Task.CompletedTask;
        }
    }

    // ---- 订阅管理 ----

    private void RefreshConfigList()
    {
        if (_subscriptions == null)
        {
            return;
        }

        IReadOnlyList<string> files = _subscriptions.ListConfigFiles();
        string? selected = _subscriptions.GetSelectedFileName();

        var personalized = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        if (_mergeService is not null)
        {
            string configsDirectory = Path.Combine(ClashBarXPaths.AppDataRoot(), "configs");
            foreach (string name in files)
            {
                if (_mergeService.HasOverride(Path.Combine(configsDirectory, name)))
                {
                    personalized.Add(name);
                }
            }
        }

        // B10：订阅行副行「节点数 · 更新时间」（节点数=配置 proxies 条目计数；更新时间=订阅 LastSuccessAt）
        var subLines = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        // IL3QH9 D4：右键「自动更新」开关态（仅有订阅记录的文件显示该菜单项）
        var autoUpdateStates = new Dictionary<string, bool>(StringComparer.OrdinalIgnoreCase);
        string configsDir = Path.Combine(ClashBarXPaths.AppDataRoot(), "configs");
        string nodesUnit = global::Avalonia.Application.Current is { } app
            && global::Avalonia.Controls.ResourceNodeExtensions.TryFindResource(app, "NetworkSubscriptionNodesUnit", null, out object? unit)
            && unit is string u ? u : "节点";
        foreach (SubscriptionInfo info in _subscriptions.List())
        {
            int nodeCount = CountConfigProxies(Path.Combine(configsDir, info.FileName));
            string updated = info.LastSuccessAt?.ToLocalTime().ToString("MM-dd HH:mm") ?? "—";
            subLines[info.FileName] = $"{nodeCount} {nodesUnit} · {updated}";
            autoUpdateStates[info.FileName] = info.AutoUpdateEnabled;
        }

        _mainWindow.SetConfigFiles(files, selected, personalized, subLines, autoUpdateStates);
        _mainWindow.SetConfigOptions(files, selected);   // TL-19：标题栏配置下拉选项
        _mainWindow.SetConfigName(selected);
    }

    /// <summary>B10：配置 proxies 条目计数（顶层「  - name:」行；供订阅副行节点数）。</summary>
    private static int CountConfigProxies(string path)
    {
        try
        {
            int n = 0;
            foreach (string line in File.ReadLines(path))
            {
                if (line.StartsWith("  - name:", StringComparison.Ordinal))
                {
                    n++;
                }
            }

            return n;
        }
        catch (Exception)
        {
            return 0;
        }
    }

    private async void OnSubscriptionImportRequested(string urlText, bool autoUpdate, int intervalHours)
    {
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        if (!Uri.TryCreate(urlText, UriKind.Absolute, out Uri? url))
        {
            string invalidUrl = L("log.subscription.invalid_url");
            AppendLog(invalidUrl);
            await ShowMessageAsync(L("guide.import_failed.title"), invalidUrl);
            return;
        }

        // IL3HVE 原稿 B11：try 外前段（ListConfigFiles 目录枚举 IO / IsCoreBinaryPresent /
        // SetImportBusy）纳入 try——不得只修本体留前段（A9/A10 同族）
        try
        {
            int configCountBeforeImport = _subscriptions!.ListConfigFiles().Count;
            bool corePresent = IsCoreBinaryPresent();
            _mainWindow.SetImportBusy(true);
            string version = _poller?.Version is string current && current.Length > 0
                ? current
                : DefaultMihomoVersionForUserAgent;
            SubscriptionInfo info = await _subscriptions.AddAsync(url, $"clash.meta/{version}");

            _subscriptions.Select(info.FileName);
            // IL3QH9 D1：导入 UI 的自动更新设置落盘；导入本身即一次成功拉取 → 到期顺延 interval（Mac markChecked 同型）
            _subscriptions.SetAutoUpdatePolicy(info.FileName, autoUpdate, intervalHours);
            DateTimeOffset importedAt = DateTimeOffset.UtcNow;
            _subscriptions.UpdateAutoUpdateState(
                info.FileName, importedAt, SubscriptionAutoUpdatePolicy.NextDueAfterSuccess(importedAt, intervalHours));
            AppendLog(L("log.subscription.imported", info.FileName));
            _mainWindow.ShowInfoToast(L("log.subscription.imported", info.FileName), InfoBarSeverity.Success);
            RefreshConfigList();
            if (Services.FirstRunGuidePolicy.ShouldAnnounceImportSuccess(configCountBeforeImport, corePresent))
            {
                await ShowMessageAsync(
                    L("guide.import_success.title"),
                    L("guide.import_success.message", info.FileName));
            }

            await ApplySelectedConfigAsync();
        }
        catch (Exception error)
        {
            string message = L("log.subscription.import_failed", error.Message);
            AppendLog(message);
            // TL-108：统一瞬态 toast + 首导入失败模态（FR-W09）
            _mainWindow.ShowInfoToast(message, InfoBarSeverity.Error);
            await ShowMessageAsync(L("guide.import_failed.title"), message);
        }
        finally
        {
            _mainWindow.SetImportBusy(false);
        }
    }

    private async void OnLocalImportRequested(string sourcePath)
    {
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        // IL3HVE 原稿 B11：try 外前段（ListConfigFiles / IsCoreBinaryPresent）纳入 try
        try
        {
            int configCountBeforeImport = _subscriptions?.ListConfigFiles().Count ?? 0;
            bool corePresent = IsCoreBinaryPresent();
            string fileName = Path.GetFileName(sourcePath);
            string configsDirectory = Path.Combine(ClashBarXPaths.AppDataRoot(), "configs");
            Directory.CreateDirectory(configsDirectory);
            string destination = Path.Combine(configsDirectory, fileName);
            if (!string.Equals(
                    Path.GetFullPath(sourcePath),
                    Path.GetFullPath(destination),
                    StringComparison.OrdinalIgnoreCase))
            {
                File.Copy(sourcePath, destination, overwrite: true);
            }

            _subscriptions!.Select(fileName);
            AppendLog(L("log.subscription.local_imported", fileName));
            RefreshConfigList();
            if (Services.FirstRunGuidePolicy.ShouldAnnounceImportSuccess(configCountBeforeImport, corePresent))
            {
                await ShowMessageAsync(
                    L("guide.import_success.title"),
                    L("guide.import_success.message", fileName));
            }

            await ApplySelectedConfigAsync();
        }
        catch (Exception error)
        {
            string message = L("log.subscription.local_import_failed", error.Message);
            AppendLog(message);
            await ShowMessageAsync(L("guide.import_failed.title"), message);
        }
    }

    private bool _configActivateInFlight;
    private string? _pendingConfigActivate;

    private async void OnConfigActivateRequested(string fileName)
    {
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        // TL-60：快速连点/切回时排队最后一次请求，避免在途重载吞掉后续切换致「下面没变」
        _pendingConfigActivate = fileName;
        if (_configActivateInFlight)
        {
            return;
        }

        _configActivateInFlight = true;
        try
        {
            while (_pendingConfigActivate is { } target)
            {
                _pendingConfigActivate = null;
                _mainWindow.ShowInfoToast(Tr("ConfigSwitching"));
                try
                {
                    _subscriptions!.Select(target);
                    AppendLog(L("log.config.switched", target));
                    RefreshConfigList();
                    await ApplySelectedConfigAsync();
                    // 热重载用旧凭据完成；新配置的 secret 可能不同，重载后刷新本机凭据
                    (string controller, string? secret) = ResolveActiveController();
                    _apiClient?.UpdateCredentials(controller, secret);
                    // TL-61：PUT 接受≠内核重载完成；等 settle 再刷面板+提示，避免「已切换」早于实际生效/面板读旧态
                    await Task.Delay(1200);
                    _ = RefreshProxyBoardAsync();
                    _ = RefreshRulesAsync(useProvidersRefresh: false);
                    _mainWindow.ShowInfoToast(Tr("ConfigSwitched"), InfoBarSeverity.Success);
                }
                catch (Exception error)
                {
                    AppendLog(L("log.config.switch_failed", error.Message));
                    _mainWindow.ShowInfoToast(Tr("ConfigSwitchFailed"), InfoBarSeverity.Error);
                }
            }
        }
        catch (Exception error)
        {
            // IL3HVE 原稿 B11：外层 while 此前只有 finally 无 catch——ShowInfoToast(ConfigSwitching)
            // 与排队/循环段在内层 try 外，抛则静默失败（用户以为切换了）。内层 catch 保留。
            SafeUi.Fail(L("log.config.switch_failed", error.Message), AppendLog, _mainWindow.ShowInfoToast);
        }
        finally
        {
            _configActivateInFlight = false;
        }
    }

    private void OnConfigRemoveRequested(string fileName)
    {
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        try
        {
            _subscriptions!.Remove(fileName);
            _lastGoodStore?.DiscardLastGood(fileName);   // W2：删配置联动清理 last-good（对齐 Mac discardLastGoodConfig）
            AppendLog(L("log.config.removed", fileName));
            RefreshConfigList();
            if (_subscriptions.GetSelectedConfigPath() == null)
            {
                _ = ApplySelectedConfigAsync();   // 删除的是当前配置 → 回默认配置热重载
            }
        }
        catch (Exception error)
        {
            AppendLog(L("log.config.remove_failed", error.Message));
        }
    }

    private async void OnSubscriptionRefreshRequested(string fileName)
    {
        // IL3HVE A9：本体此前无 catch（仅依赖被调自兜），await 前段抛则静默失败无反馈
        try
        {
            SubscriptionInfo? info = _subscriptions!.List().FirstOrDefault(item => item.FileName == fileName);
            if (info is null)
            {
                AppendLog(L("log.subscription.not_found", fileName));
                return;
            }

            await RefreshSubscriptionCoreAsync(info);
        }
        catch (Exception error)
        {
            string message = Trf("ToastRefreshFailed", error.Message);
            AppendLog(message);
            _mainWindow.ShowInfoToast(message, InfoBarSeverity.Error);
        }
    }

    private async void OnSubscriptionRefreshAllRequested()
    {
        // IL3HVE A10：同 A9，逐个刷新链的枚举/前段抛不得静默
        try
        {
            foreach (SubscriptionInfo info in _subscriptions!.List().ToList())
            {
                await RefreshSubscriptionCoreAsync(info);
            }
        }
        catch (Exception error)
        {
            string message = Trf("ToastRefreshFailed", error.Message);
            AppendLog(message);
            _mainWindow.ShowInfoToast(message, InfoBarSeverity.Error);
        }
    }

    private async Task RefreshSubscriptionCoreAsync(SubscriptionInfo info, bool isAutoUpdate = false)
    {
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        if (!_subscriptionRefreshGate.TryEnter(info.FileName))
        {
            return;   // 并发去抖（IL3QH9 稿 I4，Mac phase != .refreshing 同型）：同订阅第二次调用早退
        }

        bool success = false;
        try
        {
            string version = _poller?.Version is { Length: > 0 } current
                ? current
                : DefaultMihomoVersionForUserAgent;
            Services.AsyncFaultInjector.Throw("refresh");   // H5②：A9/A10 订阅刷新失败（IO 失败同效）
            await _subscriptions!.AddAsync(new Uri(info.Url), $"clash.meta/{version}");
            success = true;   // Mac markSucceeded 在下载成功后即记（后续热重载失败不回滚订阅成功态）
            AppendLog(L("log.subscription.updated", info.FileName));
            _mainWindow.ShowInfoToast(L("log.subscription.updated", info.FileName), InfoBarSeverity.Success);

            if (_subscriptions.GetSelectedFileName() == info.FileName)
            {
                await ApplySelectedConfigAsync();
            }
        }
        catch (Exception error)
        {
            AppendLog(L("log.subscription.update_failed", info.FileName, error.Message));
            // TL-108：统一瞬态 toast
            _mainWindow.ShowInfoToast(
                L("log.subscription.update_failed", info.FileName, error.Message), InfoBarSeverity.Error);
        }
        finally
        {
            _subscriptionRefreshGate.Exit(info.FileName);
            SaveSubscriptionAutoUpdateState(info.FileName, success, isAutoUpdate);
        }
    }

    /// <summary>订阅自动更新 tick（IL3QH9：60s 扫 due → 逐个走既有刷新链，不新造第二条管线）。</summary>
    private void OnSubscriptionAutoUpdateTick(object? state)
    {
        // tick 级去抖：刷新链可能超 60s，上一轮未结束则跳过（Mac Task 循环天然顺序，Timer 需显式守卫）
        if (Interlocked.CompareExchange(ref _subscriptionAutoUpdateTickInFlight, 1, 0) != 0)
        {
            return;
        }

        _ = Dispatcher.UIThread.InvokeAsync(async () =>
        {
            try
            {
                await RunSubscriptionAutoUpdateTickAsync();
            }
            catch (Exception error)
            {
                AppendLog(Trf("SubscriptionAutoUpdateScanFailed", error.Message));
            }
            finally
            {
                Interlocked.Exchange(ref _subscriptionAutoUpdateTickInFlight, 0);
            }
        });
    }

    private async Task RunSubscriptionAutoUpdateTickAsync()
    {
        if (_remoteStore?.IsRemoteTarget == true || _subscriptions is null)
        {
            return;
        }

        IReadOnlyList<SubscriptionInfo> due =
            SubscriptionAutoUpdateWire.SelectDue(_subscriptions.List(), DateTimeOffset.UtcNow);
        foreach (SubscriptionInfo info in due)
        {
            AppendLog(Trf("SubscriptionAutoUpdateTickLog", info.FileName));
            await RefreshSubscriptionCoreAsync(info, isAutoUpdate: true);
        }
    }

    /// <summary>刷新完成 → 自动更新时刻落盘（IL3QH9：成功顺延／失败 min 退避，Mac markSucceeded/markFailed 同型；
    /// 落盘失败仅日志不影响刷新结果）。</summary>
    private void SaveSubscriptionAutoUpdateState(string fileName, bool success, bool isAutoUpdate)
    {
        if (_subscriptions is null)
        {
            return;
        }

        try
        {
            SubscriptionInfo? current = _subscriptions.List().FirstOrDefault(item => item.FileName == fileName);
            if (current is null)
            {
                return;   // 刷新期间记录被删除：无状态可落
            }

            DateTimeOffset completedAt = DateTimeOffset.UtcNow;
            DateTimeOffset? nextDue =
                SubscriptionAutoUpdatePolicy.NextDueAfterRefresh(current, completedAt, success, isAutoUpdate);
            _subscriptions.UpdateAutoUpdateState(fileName, completedAt, nextDue);
        }
        catch (Exception error)
        {
            AppendLog(Trf("SubscriptionAutoUpdateStateSaveFailed", error.Message));
        }
    }

    /// <summary>订阅右键「自动更新」开关（IL3QH9 D4：只动开关，间隔沿用现值；启用且无到期时刻 → 下轮 tick 即更新）。</summary>
    private void OnSubscriptionAutoUpdateToggled(string fileName, bool enabled)
    {
        if (_remoteStore?.IsRemoteTarget == true || _subscriptions is null)
        {
            return;
        }

        SubscriptionInfo? info = _subscriptions.List().FirstOrDefault(item => item.FileName == fileName);
        if (info is null)
        {
            return;
        }

        _subscriptions.SetAutoUpdatePolicy(fileName, enabled, info.AutoUpdateIntervalHours);
        AppendLog(Trf(enabled ? "SubscriptionAutoUpdateEnabledLog" : "SubscriptionAutoUpdateDisabledLog", fileName));
        RefreshConfigList();
    }

    private static async Task ShowMessageAsync(string title, string message)
    {
        _ = title;
        // TL-20（BOSS 定值）：信息类反馈改原型 toast（右下角 4s 自动隐藏），不再模态「确定」框
        if (Application.Current?.ApplicationLifetime
            is IClassicDesktopStyleApplicationLifetime { MainWindow: MainWindow owner })
        {
            await Dispatcher.UIThread.InvokeAsync(() => owner.ShowInfoToast(message));
        }
    }

    // ---- 配置组装链（合并 → 规则覆写 → corp 注入 → TUN 策略禁用） ----

    private (string LaunchPath, string? WorkingDirectory) ResolveCoreLaunchConfig(string configPath)
    {
        string launchPath = configPath;
        string? workingDirectory = null;

        // 链首：订阅合并管道
        _lastLaunchMergePipelined = false;
        if (_mergeService?.HasOverride(configPath) == true)
        {
            try
            {
                string? mergedPath = _mergeService.WriteRuntimeConfig(configPath);
                if (mergedPath is not null)
                {
                    launchPath = mergedPath;
                    workingDirectory = Path.GetDirectoryName(Path.GetFullPath(configPath));
                    _lastLaunchMergePipelined = true;
                    string runtimeName = Path.GetFileName(mergedPath);
                    Dispatcher.UIThread.Post(() =>
                        AppendLog(L("log.merge.applied", runtimeName)));
                }
            }
            catch (Exception error) when (error is not OperationCanceledException)
            {
                if (_processManager?.IsRunning == true)
                {
                    throw;   // 热重载路径：阻断
                }

                // 冷启动：降级裸模板 + 告警
                Dispatcher.UIThread.Post(() =>
                    AppendLog(L("log.merge.runtime_failed", error.Message)));
            }
        }

        if (_settingsStore.Load().RuleOverrideEnabled)
        {
            RuleOverrideContent content = _ruleOverride!.LoadContent();
            if (!content.Counts.IsEmpty)
            {
                // 段输入串联合并产物（Mac 侧实证：读原路径会丢合并结果）
                launchPath = _ruleOverride.WriteRuntimeConfig(launchPath, content);
                workingDirectory ??= Path.GetDirectoryName(Path.GetFullPath(configPath));
                RuleOverrideCounts counts = content.Counts;
                Dispatcher.UIThread.Post(() => AppendLog(L(
                    "log.override.runtime_generated",
                    Path.GetFileName(launchPath),
                    counts.Prepend,
                    counts.Append,
                    counts.RuleProviders)));
            }
        }

        // W7 D2：进程覆写账本前插（规则覆写产物之后、tun 之前；解析失败阻断不降级）
        (launchPath, workingDirectory) = ApplyProcessOverridesToLaunch(launchPath, workingDirectory);
        (launchPath, workingDirectory) = ApplyCorpProxyToLaunch(launchPath, workingDirectory);
        (launchPath, workingDirectory) = ApplyTunPolicyToLaunch(launchPath, workingDirectory);
        if (workingDirectory is null
            && !string.Equals(launchPath, configPath, StringComparison.OrdinalIgnoreCase))
        {
            workingDirectory = Path.GetDirectoryName(Path.GetFullPath(configPath));
        }

        return (launchPath, workingDirectory);
    }

    private (string LaunchPath, string? WorkingDirectory) ApplyCorpProxyToLaunch(
        string launchPath, string? workingDirectory)
    {
        CorpProxySettings settings = CurrentCorpProxySettings();
        if (!settings.IsReady)
        {
            return (launchPath, workingDirectory);
        }

        string raw;
        try
        {
            raw = File.ReadAllText(launchPath);
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            AppendLog(L("log.corpproxy.unreadable"));
            return (launchPath, workingDirectory);
        }

        try
        {
            string? injected = CorpProxyInjector.Inject(raw, settings);
            if (injected is null)
            {
                return (launchPath, workingDirectory);
            }

            string directory = ClashBarXPaths.CorpProxyDirectory();
            Directory.CreateDirectory(directory);
            string target = Path.Combine(directory, "runtime-" + Path.GetFileName(launchPath));
            string temporary = target + ".tmp";
            File.WriteAllText(temporary, injected, new System.Text.UTF8Encoding(false));
            File.Move(temporary, target, overwrite: true);
            AppendLog(L("log.corpproxy.applied", settings.TrimmedHost, settings.Port));
            return (target, workingDirectory);
        }
        catch (Exception error)
        {
            AppendLog(L("log.corpproxy.failed", error.Message));
            return (launchPath, workingDirectory);
        }
    }

    private (string LaunchPath, string? WorkingDirectory) ApplyTunPolicyToLaunch(
        string launchPath, string? workingDirectory)
    {
        string raw;
        try
        {
            raw = File.ReadAllText(launchPath);
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            throw new TunPolicyNormalizer.TunPolicyException(
                $"cannot read the config file: {error.Message}");
        }

        string? aligned = TunPolicyNormalizer.DisableTun(raw);
        if (aligned is null)
        {
            return (launchPath, workingDirectory);
        }

        string directory = ClashBarXPaths.TunPolicyDirectory();
        Directory.CreateDirectory(directory);
        string fileName = Path.GetFileName(launchPath);
        if (fileName.StartsWith("runtime-", StringComparison.OrdinalIgnoreCase))
        {
            fileName = fileName["runtime-".Length..];
        }

        string target = Path.Combine(directory, "runtime-" + fileName);
        string temporary = target + ".tmp";
        File.WriteAllText(temporary, aligned, new System.Text.UTF8Encoding(false));
        File.Move(temporary, target, overwrite: true);
        AppendLog(L("log.tunpolicy.applied"));
        return (target, workingDirectory);
    }

    /// <summary>热重载成功文案按产物目录归因（tun 最前——链路末段叠加全链效果）。</summary>
    private static string HotReloadedProductKey(string launchPath)
    {
        string separator = Path.DirectorySeparatorChar.ToString();
        string normalized = Path.GetFullPath(launchPath);
        if (normalized.Contains($"{separator}tun{separator}", StringComparison.OrdinalIgnoreCase))
        {
            return "log.config.hot_reloaded_tun";
        }

        if (normalized.Contains($"{separator}merged{separator}", StringComparison.OrdinalIgnoreCase))
        {
            return "log.config.hot_reloaded_merge";
        }

        if (normalized.Contains($"{separator}runtime{separator}", StringComparison.OrdinalIgnoreCase))
        {
            return "log.config.hot_reloaded_override";
        }

        return "log.config.hot_reloaded_corp";
    }

    /// <summary>IL3QHH（评审 I3）：切换前校验对象＝launchPath 实际加载物（含生成版注入产物，
    /// 原文件校验会让企业代理/TUN 改写注入错误逃逸）；generated 场景工作目录＝launchPath 所在目录。
    /// 失败短路＋详情 overlay；二进制缺失上抛走既有引导 catch。</summary>
    private async Task<bool> ValidateLaunchConfigBeforeApplyAsync(
        string configPath, string launchPath, string? workingDirectory)
    {
        bool generated = !string.Equals(launchPath, configPath, StringComparison.OrdinalIgnoreCase);
        string? validationWorkingDirectory = generated
            ? Path.GetDirectoryName(Path.GetFullPath(launchPath))
            : workingDirectory;

        ConfigValidationResult result =
            await _processManager!.ValidateConfigAsync(launchPath, validationWorkingDirectory);
        if (result.IsValid)
        {
            return true;
        }

        string details = ConfigValidationDetails.Normalize(result.Output);
        if (result.TimedOut)
        {
            string timeoutNote = Trf("ConfigValidationTimeoutNote", MihomoProcessManager.ValidationTimeoutSeconds);
            details = details.Length > 0 ? timeoutNote + "\n" + details : timeoutNote;
        }

        AppendLog(Trf("ConfigValidationLogFailed", Path.GetFileName(launchPath), details));
        _mainWindow.ShowConfigValidationFailure(
            Trf("ConfigValidationMessage", Path.GetFileName(launchPath)), details);
        return false;
    }

    private async Task ApplySelectedConfigAsync()
    {
        string configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
        try
        {
            string launchPath;
            string? workingDirectory;
            try
            {
                (launchPath, workingDirectory) = ResolveCoreLaunchConfig(configPath);
            }
            catch (Exception error) when (error is not OperationCanceledException)
            {
                // IL3QHH：组装链对坏 YAML 先抛阻断（TunPolicyNormalizer 安全护栏解析失败必须 throw、
                // 合并管道热重载路径同样上抛），不回落则语法错误绕过校验直落 restart_failed 单行日志、
                // 详情 overlay 永不触发（L3 坏配置根因）。回落对原配置 mihomo -t 校验，把语法错误以
                // 行号详情落 overlay；原配置本身合法则属非配置类组装故障，上抛走既有 restart_failed。
                if (!await ValidateLaunchConfigBeforeApplyAsync(configPath, configPath, null))
                {
                    return;   // 校验失败短路：不发起切换、不改变当前运行态
                }

                throw;
            }

            if (!await ValidateLaunchConfigBeforeApplyAsync(configPath, launchPath, workingDirectory))
            {
                return;   // IL3QHH 校验失败短路：不发起切换、不改变当前运行态
            }

            if (_processManager is { IsRunning: true })
            {
                // 生成版配置必须推 payload 全文，否则内核按原配置重载丢注入
                bool generated = !string.Equals(launchPath, configPath, StringComparison.OrdinalIgnoreCase);
                if (generated)
                {
                    string payload = await File.ReadAllTextAsync(launchPath);
                    await _apiClient!.RequestNoResponseAsync(
                        MihomoEndpoint.PutConfigs(force: false, path: launchPath, payload: payload));
                    AppendLog(L(HotReloadedProductKey(launchPath), Path.GetFileName(launchPath)));
                }
                else
                {
                    await _apiClient!.RequestNoResponseAsync(
                        MihomoEndpoint.PutConfigs(force: false, path: launchPath, payload: null));
                    AppendLog(L("log.config.hot_reloaded_plain", Path.GetFileName(launchPath)));
                }

                _configReloadGate.UpdateBaseline(configPath);
                return;
            }

            await _processManager!.StartAsync(launchPath, workingDirectory, ForensicMode.ControllerOverride ?? DefaultController);
            _configReloadGate.UpdateBaseline(configPath);
        }
        catch (MihomoBinaryResolutionException)
        {
            // 内核未安装：引导窗归 3c，先日志指路（无配置可启动时不打扰）
            if (HasRunnableConfig())
            {
                AppendLog(L("log.core.binary_missing", ClashBarXPaths.CoreDirectory()));
                MarkCoreSetupGuideShownIfFirst();
            }
        }
        catch (Exception error)
        {
            AppendLog(L("log.core.restart_failed", error.Message));
        }
        finally
        {
            Dispatcher.UIThread.Post(RefreshPresentationState);
        }
    }

    // ---- 手动内核生命周期 ----

    private async Task StartCoreManualAsync()
    {
        // IL3HVE B17：引导链（无内核引导窗 / 无配置提示）此前在主 try 外——抛则用户点「启动」无响应
        string configPath;
        try
        {
            if (_processManager?.IsRunning == true)
            {
                AppendLog(L("log.core.already_running"));
                return;
            }

            if (!IsCoreBinaryPresent())
            {
                AppendLog(L("log.core.binary_missing", ClashBarXPaths.CoreDirectory()));
                NoteLaunchRestoreCoreFailure();
                await ShowCoreSetupGuideAsync(CoreSetupGuideTrigger.Manual);
                return;
            }

            if (!HasRunnableConfig())
            {
                NoteLaunchRestoreCoreFailure();
                await ShowNoConfigPromptAsync();
                return;
            }

            configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
        }
        catch (Exception error)
        {
            SafeUi.Fail(Trf("ToastGuideFailed", error.Message), AppendLog, _mainWindow.ShowInfoToast);
            NoteLaunchRestoreCoreFailure();
            Dispatcher.UIThread.Post(RefreshPresentationState);
            return;
        }

        try
        {
            (string launchPath, string? workingDirectory) = ResolveCoreLaunchConfig(configPath);
            await _processManager!.StartAsync(launchPath, workingDirectory, ForensicMode.ControllerOverride ?? DefaultController);
            AppendLog(L("log.core.started"));
            _mainWindow.ShowInfoToast(L("log.core.started"), InfoBarSeverity.Success);
            _configReloadGate.UpdateBaseline(configPath);
        }
        catch (MihomoBinaryResolutionException)
        {
            AppendLog(L("log.core.binary_missing", ClashBarXPaths.CoreDirectory()));
            NoteLaunchRestoreCoreFailure();
        }
        catch (Exception error)
        {
            AppendLog(L("log.core.start_failed", error.Message));
            NoteLaunchRestoreCoreFailure();
        }
        finally
        {
            Dispatcher.UIThread.Post(RefreshPresentationState);
        }
    }

    private async Task StopCoreManualAsync()
    {
        if (_processManager?.IsRunning != true)
        {
            AppendLog(L("log.core.not_running"));
            return;
        }

        try
        {
            InvalidateProcessTransaction();   // W7：停止 invalidate 运行态指纹
            await _processManager.StopAsync();
            AppendLog(L("log.core.stopped"));
            _mainWindow.ShowInfoToast(L("log.core.stopped"));
        }
        catch (Exception error)
        {
            AppendLog(L("log.core.stop_failed", error.Message));
        }
        finally
        {
            Dispatcher.UIThread.Post(RefreshPresentationState);
        }
    }

    private async Task RestartCoreManualAsync(bool isGuardTriggered = false)
    {
        // IL3HVE B17 同族：重启链的引导段同样在主 try 外
        string configPath;
        try
        {
            if (!IsCoreBinaryPresent())
            {
                AppendLog(L("log.core.restart_binary_missing", ClashBarXPaths.CoreDirectory()));
                await ShowCoreSetupGuideAsync(CoreSetupGuideTrigger.Manual);
                return;
            }

            if (!HasRunnableConfig())
            {
                await ShowNoConfigPromptAsync();
                return;
            }

            configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
        }
        catch (Exception error)
        {
            SafeUi.Fail(Trf("ToastGuideFailed", error.Message), AppendLog, _mainWindow.ShowInfoToast);
            Dispatcher.UIThread.Post(RefreshPresentationState);
            return;
        }

        try
        {
            (string launchPath, string? workingDirectory) = ResolveCoreLaunchConfig(configPath);
            InvalidateProcessTransaction();   // W7：重载 invalidate
            await _processManager!.RestartAsync(launchPath, workingDirectory, ForensicMode.ControllerOverride ?? DefaultController);
            NoteCoreStartedForProcessTransaction(launchPath);
            if (isGuardTriggered)
            {
                // IL3QHI：守护触发改日志口径，通知归触发方 balloon（不弹手动 toast）
                AppendLog(L("log.memory_guard.restarted"));
            }
            else
            {
                AppendLog(L("log.core.restarted"));
                _mainWindow.ShowInfoToast(L("log.core.restarted"), InfoBarSeverity.Success);
            }

            _configReloadGate.UpdateBaseline(configPath);
        }
        catch (MihomoBinaryResolutionException)
        {
            AppendLog(L("log.core.restart_binary_missing", ClashBarXPaths.CoreDirectory()));
        }
        catch (Exception error)
        {
            AppendLog(L("log.core.restart_failed", error.Message));
        }
        finally
        {
            Dispatcher.UIThread.Post(RefreshPresentationState);
        }
    }

    // ---- 远程机器 ----

    private void RefreshMachineSelector()
    {
        // A19：机器钮窄标签「本机」（地址收 tooltip/状态点；Core machine.local_label 含地址不改，走 App 层短串）
        string localLabel = global::Avalonia.Application.Current is { } app
            && global::Avalonia.Controls.ResourceNodeExtensions.TryFindResource(app, "MachineLocalShort", null, out object? shortLabel)
            && shortLabel is string shortText
            ? shortText
            : L("machine.local_label", ForensicMode.ControllerOverride ?? DefaultController);
        _mainWindow.IsDashboardMode = string.Equals(_settingsStore.Load().StartupMode, "dashboard", StringComparison.Ordinal);
        _mainWindow.SetMachineTargets(
            localLabel,
            _remoteStore!.Machines.Select(machine => (machine.Id, machine.Name)).ToList(),
            _remoteStore.ActiveMachineId);
        UpdateMachineStatusDot(null);
    }

    private void UpdateMachineStatusDot(Guid? _)
    {
        if (_remoteStore?.ActiveMachine is { } machine)
        {
            MachineConnectionStatus status = _remoteStore.StatusOf(machine.Id);
            (string color, string text) = status.Kind switch
            {
                MachineConnectionKind.Checking => ("#7FA8D9", L("machine.tooltip.checking")),
                MachineConnectionKind.Connected => ("#34A853", L("machine.tooltip.connected", status.Version ?? "OK")),
                MachineConnectionKind.Failed => ("#D93025", L("machine.tooltip.failed", status.Reason ?? L("machine.tooltip.unknown"))),
                _ => ("#B0B7C0", L("machine.tooltip.unknown")),
            };
            _mainWindow.SetMachineStatusDot(color, text);
        }
        else
        {
            bool healthy = _poller?.Status == ApiHealth.Healthy;
            _mainWindow.SetMachineStatusDot(
                healthy ? "#34A853" : "#B0B7C0",
                healthy ? L("machine.tooltip.local_healthy") : L("machine.tooltip.local_unhealthy"));
        }
    }

    private void ApplyRemoteReadonlyState()
    {
        bool isRemote = _remoteStore?.IsRemoteTarget == true;
        _mainWindow.SetRemoteReadonly(isRemote);
        if (_settingsPage is not null)
        {
            _settingsPage.IsRemoteTarget = isRemote;
            _settingsPage.CoreSettings.IsRemoteTarget = isRemote;   // W4 A9：端口草稿远程分支
            _settingsPage.CoreSettings.ReadRemotePortsAsync = ReadRemotePortsAsync;
        }
    }

    /// <summary>W4 A9：读远程 /configs 五端口（回读比对清草稿用）。</summary>
    private async Task<IReadOnlyDictionary<string, int?>?> ReadRemotePortsAsync()
    {
        if (_apiClient is null)
        {
            return null;
        }

        try
        {
            ConfigSnapshot config = await _apiClient.RequestAsync<ConfigSnapshot>(MihomoEndpoint.GetConfigs());
            return new Dictionary<string, int?>
            {
                ["port"] = config.Port,
                ["socks-port"] = config.SocksPort,
                ["mixed-port"] = config.MixedPort,
                ["redir-port"] = config.RedirPort,
                ["tproxy-port"] = config.TproxyPort,
            };
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            return null;
        }
    }

    /// <summary>切换目标后清空各页数据并重启流（W1 移植冻结轨 ClearPresentationForTargetSwitch；
    /// 旧机 WS 存活期的残留 payload 由 StreamGenerationGuard 世代护栏丢弃）。UI 线程调用。</summary>
    private void ClearPresentationForTargetSwitch()
    {
        if (_streams is not null)
        {
            _streams.CancelAll();
            StartTrafficStream();
            StartMemoryStream();
            StartConnectionsStream();
            StartLogsStream();
        }

        _proxyPage?.Groups.Clear();
        _rulesPage?.Rows.Clear();
        _rulesPage?.PolicyOptions.Clear();
        _connectionsPage?.Connections.Clear();
        _connectionsPage?.StatisticsRows.Clear();
        _logsPage?.ClearAll();
    }

    private async Task SwitchMachineTargetAsync(Guid? machineId)
    {
        // IL3HVE B7：pre-try 的连通性探测 await 与 try 段此前均无 catch（仅 finally 复位）
        try
        {
            if (_isSwitchingMachine || _remoteStore == null)
            {
                return;
            }

            RemoteMachine? machine = machineId is { } id
                ? _remoteStore.Machines.FirstOrDefault(item => item.Id == id)
                : null;
            if (machineId is not null && machine is null)
            {
                return;
            }

            if (machine is not null)
            {
                MachineConnectionStatus status = await _remoteStore.RefreshConnectivityAsync(machine).ConfigureAwait(true);
                if (!status.IsConnected)
                {
                    AppendLog(L(
                        "log.machine.unreachable",
                        machine.Name,
                        machine.DisplayAddress,
                        status.Reason ?? L("machine.tooltip.unknown")));
                    Dispatcher.UIThread.Post(RefreshMachineSelector);
                    return;
                }
            }

            _isSwitchingMachine = true;
            _mainWindow.SetMachineSwitching(true);
            try
            {
                Guid? previousTarget = _remoteStore.ActiveMachineId;
                SuspendMachineSettingsCache(previousTarget);   // W4 A9：离机挂起设置缓存
                _remoteStore.SelectTarget(machineId);
                (string controller, string? secret) = ResolveActiveController();
                _apiClient?.UpdateCredentials(controller, secret);
                ClearPresentationForTargetSwitch();
                ResumeMachineSettingsCache(machineId);   // W4 A9：到机恢复设置缓存

                _coreSettingsLoaded = false;
                if (machine is null)
                {
                    AppendLog(L("log.remote.switched_local"));
                    _mainWindow.ShowInfoToast(L("log.remote.switched_local"));
                    if (_processManager?.IsRunning != true)
                    {
                        _ = StartCoreAtStartupAsync();
                    }
                }
                else
                {
                    AppendLog(L("log.remote.switched_remote", machine.Name, machine.DisplayAddress));
                    _mainWindow.ShowInfoToast(L("log.remote.switched_remote", machine.Name, machine.DisplayAddress));
                }

                Dispatcher.UIThread.Post(() =>
                {
                    RefreshMachineSelector();
                    ApplyRemoteReadonlyState();
                    RefreshPresentationState();
                });
            }
            finally
            {
                _isSwitchingMachine = false;
                _mainWindow.SetMachineSwitching(false);
            }
        }
        catch (Exception error)
        {
            SafeUi.Fail(Trf("ToastMachineSwitchFailed", error.Message), AppendLog, _mainWindow.ShowInfoToast);
        }
    }

    // ---- 配置目录监视 ----

    private void SetupConfigMonitoring()
    {
        string configsDirectory = Path.Combine(ClashBarXPaths.AppDataRoot(), "configs");
        Directory.CreateDirectory(configsDirectory);
        var watcher = new FileSystemWatcher(configsDirectory)
        {
            NotifyFilter = NotifyFilters.LastWrite | NotifyFilters.FileName | NotifyFilters.Size,
            IncludeSubdirectories = false,
            EnableRaisingEvents = true,
        };
        // 事件当信号、签名做判定（原子保存的临时文件、rename 覆盖等各形态按路径放行会漏检）
        watcher.Changed += OnConfigEvent;
        watcher.Created += OnConfigEvent;
        watcher.Renamed += OnConfigEvent;
        watcher.Deleted += OnConfigEvent;
        watcher.Error += OnConfigWatcherError;
        _configWatcher = watcher;

        string rootConfig = ClashBarXPaths.DefaultConfigPath();
        if (File.Exists(rootConfig))
        {
            var rootWatcher = new FileSystemWatcher(Path.GetDirectoryName(rootConfig)!)
            {
                Filter = Path.GetFileName(rootConfig),
                NotifyFilter = NotifyFilters.LastWrite | NotifyFilters.FileName | NotifyFilters.Size,
                EnableRaisingEvents = true,
            };
            rootWatcher.Changed += OnConfigEvent;
            rootWatcher.Created += OnConfigEvent;
            rootWatcher.Renamed += OnConfigEvent;
            rootWatcher.Deleted += OnConfigEvent;
            rootWatcher.Error += OnConfigWatcherError;
            _configRootWatcher = rootWatcher;
        }
    }

    private void OnConfigEvent(object sender, FileSystemEventArgs e)
    {
        ScheduleConfigChangeDebounce(ConfigChangeDebounceDelay);
    }

    /// <summary>配置事件防抖（W2：350ms→1000ms 对齐 Mac B1 debounce 1s）。</summary>
    private static readonly TimeSpan ConfigChangeDebounceDelay = TimeSpan.FromSeconds(1);

    /// <summary>可变时延防抖重排（正常事件 1s；空文件静默期 15s 复判复用）。</summary>
    private void ScheduleConfigChangeDebounce(TimeSpan delay)
    {
        lock (_configDebounceGate)
        {
            _configDebounceTimer?.Dispose();
            _configDebounceTimer = new System.Threading.Timer(
                _ => Dispatcher.UIThread.Post(() => _ = ApplyPendingConfigChangeAsync()),
                null,
                delay,
                Timeout.InfiniteTimeSpan);
        }
    }

    private void OnConfigWatcherError(object sender, ErrorEventArgs e) =>
        Dispatcher.UIThread.Post(() =>
            AppendLog(L("log.config.watcher_error", e.GetException().Message)));

    private async Task ApplyPendingConfigChangeAsync()
    {
        // IL3HVE B6：监视器防抖回调丢弃点，本体此前无 catch（Load 的 UnauthorizedAccess 穿透被调过滤 catch）
        try
        {
            if (_processManager?.IsRunning != true || _remoteStore?.IsRemoteTarget == true)
            {
                return;
            }

            string selectedPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();

            // W2：自有写入命中→按「自写」处理，更新基线不重载（recordConfigWrite 语义）
            if (_configWriteLedger.TryConsumeOwnWrite(selectedPath))
            {
                _configReloadGate.UpdateBaseline(selectedPath);
                return;
            }

            // W2：空文件静默期（对齐 Mac 15s 空文件不告警）——原子写中段的瞬时空态不重载；
            // 静默一轮后仍为空再放行判定（后续 mihomo -t 自然拒绝）
            if (IsBlankConfigFile(selectedPath) && !_configEmptySilenced)
            {
                _configEmptySilenced = true;
                ScheduleConfigChangeDebounce(TimeSpan.FromSeconds(15));
                return;
            }

            _configEmptySilenced = false;

            if (!_configReloadGate.TryConsumeChange(selectedPath))
            {
                return;
            }

            AppendLog(L("log.config.hot_reloaded", Path.GetFileName(selectedPath)));
            await ApplySelectedConfigAsync();
        }
        catch (Exception error)
        {
            SafeUi.Fail(Trf("ToastConfigReloadFailed", error.Message), AppendLog, _mainWindow.ShowInfoToast);
        }
    }

    /// <summary>配置文件是否空白（零字节或仅空白字符；W2 空文件静默期判定）。</summary>
    private static bool IsBlankConfigFile(string path)
    {
        try
        {
            if (!File.Exists(path))
            {
                return false;   // 缺失走判定门的「不放行」语义
            }

            return new LocalConfigRevision(string.Empty, File.ReadAllBytes(path)).IsBlank;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            return false;
        }
    }

    // ---- 持久化 ----

    /// <summary>合并当前守护与覆写设置后落盘（其他字段保持已存值）。</summary>
    private void SaveCurrentSettings()
    {
        AppSettings saved = _settingsStore.Load();
        _settingsStore.Save(saved with
        {
            ProxyGuardEnabled = _guardSettings?.IsGuardEnabled ?? saved.ProxyGuardEnabled,
            ProxyGuardIntervalSeconds = _guardIntervalSeconds,
            RuleOverrideEnabled = saved.RuleOverrideEnabled,
            SystemProxyBypassList = _systemProxySection?.NormalizedExceptions() ?? saved.SystemProxyBypassList,
            AppearanceMode = _settingsPage?.AppearanceMode switch
            {
                AppAppearanceMode.Light => "light",
                AppAppearanceMode.Dark => "dark",
                _ => "system",
            },
            Language = _settingsPage?.Language == AppLanguage.English ? "en" : "zh-Hans",
            LaunchAtLogin = _settingsPage?.LaunchAtLogin ?? saved.LaunchAtLogin,
            ShowTrafficOverview = _settingsPage?.ShowTrafficOverview ?? saved.ShowTrafficOverview,
            SilentStartupEnabled = _settingsPage?.SilentStartupEnabled ?? saved.SilentStartupEnabled,
            AutoEnableSystemProxyOnLaunch = _settingsPage?.AutoEnableSystemProxy ?? saved.AutoEnableSystemProxyOnLaunch,
            CloseConnectionsOnSwitch = _settingsPage?.CoreSettings.CloseConnections ?? saved.CloseConnectionsOnSwitch,
            SsidStrategyEnabled = _ssidStrategy?.IsEnabled ?? saved.SsidStrategyEnabled,
            CorpProxyEnabled = _corpProxy?.IsEnabled ?? saved.CorpProxyEnabled,
            CorpProxyHost = _corpProxy?.Host ?? saved.CorpProxyHost,
            CorpProxyPort = _corpProxy?.Port ?? saved.CorpProxyPort,
            CorpProxyUsername = _corpProxy?.Username ?? saved.CorpProxyUsername,
            CorpProxyPassword = _corpProxy?.Password ?? saved.CorpProxyPassword,
        });
    }

    // ---- TUN（M5-1：源 AppViewModel+Tun.swift + ProxyTabView 的 tunModeQuickToggleRow/tunStackMenu。
    //      权限语义：macOS 对 mihomo 二进制 setuid root；Windows 无 setuid，TUN 需内核进程持
    //      管理员令牌（内核由本应用拉起、令牌继承），故收敛为「应用以管理员身份运行」——
    //      未提权开启时经 UAC 重启引导，拒绝/失败如实反馈并回滚开关意图。
    //      提权判定/重启为 WPF 版 WindowsElevationService（ClashBarX.App.Core，WPF 工程私有类，
    //      本工程不可引用）的就地内联对应物 ----

    private void SetupTunSection()
    {
        AppSettings saved = _settingsStore.Load();
        _tunControl = new TunControlService(_apiClient!);
        // 源：isTunToggleEnabled = (isRemoteTarget || isRuntimeRunning) && !isCoreActionProcessing && !isTunSyncing
        _tunSection = new TunSectionViewModel(
            () => _remoteStore?.IsRemoteTarget == true || _processManager?.IsRunning == true);
        // 启动初值来自持久化快照（源：overlay）；运行态待 API 就绪后校验（restore 链路）
        _tunSection.ApplySnapshot(saved.TunEnabled, saved.TunStack);
        _tunSection.ToggleRequested += enable => _ = OnTunToggleRequestedAsync(enable);
        _tunSection.StackSelected += stack => _ = OnTunStackSelectedAsync(stack);
        _mainWindow.SetTunSection(_tunSection);
        SyncTrayTunState();
        RefreshTunMipsSupport();
    }

    /// <summary>托盘 TUN 二级同步（快照/开关/stack 变化与 mips 门槛刷新共用）。</summary>
    private void SyncTrayTunState() =>
        _trayMenu?.SetTunMenuState(
            _tunSection?.IsTunEnabled ?? false,
            _tunSection?.SelectedStack,
            _poller?.Version);

    /// <summary>mips stack 门槛随内核版本刷新（源：isMipsStackSupported；版本未知时不支持）。</summary>
    /// <summary>TL-52：流量概览开关 → 主窗状态栏速率段 + 飞窗速率/曲线可见性。</summary>
    private void ApplyTrafficOverviewVisibility()
    {
        bool on = _settingsPage?.ShowTrafficOverview ?? true;
        _mainWindow.ShowTrafficOverview = on;
        if (_flyout is { } flyout)
        {
            flyout.ShowTrafficOverview = on;
        }
    }

    private void RefreshTunMipsSupport()
    {
        // TL-47：版本取 poller 现值，未就绪时用最近已知版本兜底
        _tunSection?.SetMipsSupport(TunControlService.IsMipsStackSupported(_poller?.Version ?? _lastKnownCoreVersion));
        SyncTrayTunState();
    }

    /// <summary>开关请求（源：toggleTunMode——防重入、PATCH、GET 验证、状态回填与日志）。</summary>
    private async Task OnTunToggleRequestedAsync(bool enable)
    {
        // IL3HVE B9：await 前段（同步态判定/提权判定）此前裸奔
        try
        {
            if (_tunSection is not { IsTunSyncing: false })
            {
                return;
            }

            // 源：if enabled, !isRemoteTarget { ensureTunPermissions }（远程目标免本机提权）
            if (enable && _remoteStore?.IsRemoteTarget != true && !IsCurrentProcessElevated())
            {
                await PromptElevationForTunAsync(enable: true, requestedStack: null);
                return;
            }

            await RunTunPatchAsync(enable, stack: null, reason: "user toggle");
        }
        catch (Exception error)
        {
            SafeUi.Fail(L("log.tun.toggle_failed", "user toggle", error.Message), AppendLog, _mainWindow.ShowInfoToast);
        }
    }

    /// <summary>stack 选择请求（源：selectTunStack——mips 门槛、开态判等防抖、PATCH+验证）。</summary>
    private async Task OnTunStackSelectedAsync(string stack)
    {
        // IL3HVE B10：mips 门槛段与 await 前段此前均在 try 外
        try
        {
            if (_tunSection is not { IsTunSyncing: false })
            {
                return;
            }

            if (stack.Equals("mips", StringComparison.OrdinalIgnoreCase)
                && !TunControlService.IsMipsStackSupported(_poller?.Version))
            {
                // 源：banner 警告 + log warning + return（Windows 对应物：tooltip 闪现）
                string detail = L("log.tun.mips_requires", TunControlService.MipsStackMinimumCoreVersion);
                AppendLog(L("log.tun.mips_unsupported", detail));
                ShowTransientMessage(detail);
                RollbackTunSelection();
                return;
            }

            // 源：isTunEnabled 且 stack 与当前一致（忽略大小写）时跳过
            if (_tunSection.IsTunEnabled
                && string.Equals(_tunSection.SelectedStack, stack, StringComparison.OrdinalIgnoreCase))
            {
                return;
            }

            if (_remoteStore?.IsRemoteTarget != true && !IsCurrentProcessElevated())
            {
                await PromptElevationForTunAsync(enable: true, requestedStack: stack);
                return;
            }

            await RunTunPatchAsync(enable: true, stack, reason: "stack switch");
        }
        catch (Exception error)
        {
            SafeUi.Fail(L("log.tun.toggle_failed", "stack switch", error.Message), AppendLog, _mainWindow.ShowInfoToast);
        }
    }

    /// <summary>
    /// UAC 重启引导（Windows 特有；源对应物：ensureTunPermissions 的管理员授权）：
    /// 先落盘开关意图（新实例启动恢复链路自动开启 TUN），再拆内核与系统代理
    /// （避免新旧实例内核端口竞态），runas 提权启动新实例后退出。拒绝/失败回滚意图。
    /// </summary>
    private async Task PromptElevationForTunAsync(bool enable, string? requestedStack)
    {
        // IL3HVE B1：本体此前无 catch——提权链抛则静默失败，用户以为开了 TUN 实则没开
        try
        {
            // H6 门内免交互（elevation-auto）：取证不点弹窗；提权本身已被门内短路，不真提权不开 TUN
            MessageDialogResult choice = Services.AsyncFaultInjector.Has("elevation-auto")
                ? MessageDialogResult.Yes
                : await MessageDialog.ShowAsync(
                    _mainWindow, L("log.tun.elevation_prompt"), MessageDialogButtons.YesNo);
            if (choice != MessageDialogResult.Yes)
            {
                // E6：用户主动拒绝 UAC 属正常选择，轻反馈（日志页 + 状态行），不弹 Error 模态
                AppendLog(L("log.tun.auth_cancelled"));
                ShowTransientMessage(L("log.tun.auth_cancelled"));
                RollbackTunSelection();
                return;
            }

            if (requestedStack is null)
            {
                requestedStack = await ResolvePreferredTunStackAsync().ConfigureAwait(true);
            }

            AppSettings saved = _settingsStore.Load();
            _settingsStore.Save(saved with { TunEnabled = true, TunStack = NormalizeTunStack(requestedStack) });

            // 提权换位是「先启新再退旧」：提前拆除单实例锁，新实例冷启动走到防双开检查时
            // 才不会撞上本进程尚未释放的互斥体被激活-退出（拆除后语义=新实例当首实例）
            SingleInstanceGuard.Release();

            if (!TryRestartAsAdministrator(out string? failureMessage, out bool userCancelled))
            {
                // 提权失败回滚开关与 stack 意图（评审 P1：TunStack 未回滚会静默改写偏好）
                _settingsStore.Save(_settingsStore.Load() with { TunEnabled = saved.TunEnabled, TunStack = saved.TunStack });
                if (userCancelled)
                {
                    // E6/M-3：1223 用户主动取消 → 轻反馈（日志页＋状态行），不弹 Error toast/模态
                    AppendLog(L("log.tun.auth_cancelled"));
                    ShowTransientMessage(L("log.tun.auth_cancelled"));
                }
                else
                {
                    // 非 1223（路径为空／其它异常）→ Error toast
                    string message = L("log.tun.elevation_failed", failureMessage ?? L("log.tun.unknown_error"));
                    SafeUi.Fail(message, AppendLog, _mainWindow.ShowInfoToast);
                }

                RollbackTunSelection();
                return;
            }

            // 先拆内核与系统代理再退出（新实例拉内核时旧内核必然已死，规避 9090 端口竞态）
            if (_systemProxy?.ExpectedTarget != null)
            {
                _systemProxy.Disable();
            }

            _processManager?.StopImmediately();
            _mainWindow.RequestExit();   // WPF Shutdown() 的对应物（放行 Closing → host.Dispose 全链收尾）
        }
        catch (Exception error)
        {
            string message = L("log.tun.elevation_failed", error.Message);
            SafeUi.Fail(message, AppendLog, _mainWindow.ShowInfoToast);
            // 原稿 B1①：异常路径 → 日志页＋Error toast＋模态（模态自身抛不得逃出 catch）
            try
            {
                await MessageDialog.ShowAsync(_mainWindow, message, MessageDialogButtons.Ok);
            }
            catch (Exception dialogError)
            {
                FatalLog.Note("[tun-elevation-dialog] " + dialogError.Message);
            }
        }
    }

    /// <summary>TUN PATCH 主链路（源：toggleTunMode/selectTunStack 的 try 段）：PATCH → 验证 → 回填 → 持久化。</summary>
    private async Task RunTunPatchAsync(bool enable, string? stack, string reason)
    {
        _tunSection!.SetSyncing(true);
        try
        {
            string? effectiveStack = stack;
            if (enable && string.IsNullOrWhiteSpace(effectiveStack))
            {
                effectiveStack = await ResolvePreferredTunStackAsync().ConfigureAwait(true);
            }

            TunToggleResult result = await _tunControl!
                .ToggleAsync(enable, effectiveStack)
                .ConfigureAwait(true);
            _tunSection.ApplySnapshot(result.State.Enabled, result.State.Stack);
            PersistTunState(result.State);
            if (result.Outcome == TunToggleOutcome.Applied)
            {
                string message = stack is null
                    ? L("log.tun.toggled", result.State.Enabled ? L("log.tun.enabled") : L("log.tun.disabled"))
                    : L("log.tun.stack_changed", result.State.Stack ?? string.Empty);
                AppendLog(message);
                _mainWindow.ShowInfoToast(message);
            }
            else
            {
                // 源：runtime_state_mismatch → log error（不抛）
                AppendLog(L("log.tun.state_mismatch"));
            }
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            AppendLog(L("log.tun.toggle_failed", reason, error.Message));
            await RefreshTunFromRuntimeAsync().ConfigureAwait(true);
        }
        finally
        {
            _tunSection.SetSyncing(false);
            Dispatcher.UIThread.Post(RefreshPresentationState);
        }
    }

    /// <summary>偏好 stack（源：preferredTunStack）：保存值优先；配置自带 stack 时不注入；否则 mixed。</summary>
    private async Task<string?> ResolvePreferredTunStackAsync()
    {
        AppSettings saved = _settingsStore.Load();
        if (!string.IsNullOrWhiteSpace(saved.TunStack))
        {
            return saved.TunStack.Trim();
        }

        string? configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
        try
        {
            if (File.Exists(configPath)
                && TunYamlStackScanner.DeclaresTunStack(await File.ReadAllTextAsync(configPath).ConfigureAwait(true)))
            {
                return null;   // 配置已声明 stack，交内核使用配置值
            }
        }
        catch (IOException)
        {
            // 读取失败按未声明处理（用默认值兜底）
        }

        return TunControlService.DefaultStack;
    }

    /// <summary>启动恢复（源：validateTunPermissionsOnStartup + verifyTunAfterOverlayIfNeeded +
    /// ensureTunStackOnStartupIfNeeded 的组合）：API 就绪后执行一次。远程目标免本机提权判定。</summary>
    private async Task RestoreTunAtStartupAsync()
    {
        // IL3HVE B18 同族：Load 只兜 JsonException/IOException，UnauthorizedAccess 穿透；
        // 本方法经 `_ =` 丢弃，抛则静默——启动恢复类无用户成功预期，只留痕不弹 toast
        AppSettings saved;
        try
        {
            saved = _settingsStore.Load();
        }
        catch (Exception error)
        {
            FatalLog.Note("[tun-restore-load] " + error.Message);
            return;
        }

        if (!saved.TunEnabled)
        {
            return;
        }

        if (_remoteStore?.IsRemoteTarget != true && !IsCurrentProcessElevated())
        {
            // 源：权限失败 → 关闭 TUN + 持久化 + warning（Windows：未以管理员运行）
            try
            {
                if (_processManager?.IsRunning == true)
                {
                    await _tunControl!.ToggleAsync(enable: false).ConfigureAwait(true);
                }
            }
            catch (Exception)
            {
                // 关闭失败不阻断启动（源：try? patchTunConfig）
            }

            // IL3HVE B18 同族：Save 无兜且在内层 try 外（磁盘/权限/双轨共用文件占用可抛）
            try
            {
                _settingsStore.Save(_settingsStore.Load() with { TunEnabled = false });
                _tunSection?.ApplySnapshot(enabled: false, saved.TunStack);
                AppendLog(L("log.tun.needs_admin"));
                Dispatcher.UIThread.Post(RefreshPresentationState);
            }
            catch (Exception error)
            {
                FatalLog.Note("[tun-restore-persist] " + error.Message);
            }

            return;
        }

        try
        {
            TunToggleResult result = await _tunControl!
                .RestoreAtStartupAsync(savedEnabled: true, await ResolvePreferredTunStackAsync().ConfigureAwait(true))
                .ConfigureAwait(true);
            _tunSection?.ApplySnapshot(result.State.Enabled, result.State.Stack);
            PersistTunState(result.State);
            if (result.Outcome == TunToggleOutcome.Applied)
            {
                AppendLog(L("log.tun.restored"));
                await TryAlignTunStackAsync().ConfigureAwait(true);
            }
            else
            {
                AppendLog(L("log.tun.restore_mismatch"));
                await RefreshTunFromRuntimeAsync().ConfigureAwait(true);
            }
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            AppendLog(L("log.tun.restore_failed", error.Message));
            await RefreshTunFromRuntimeAsync().ConfigureAwait(true);
        }

        Dispatcher.UIThread.Post(RefreshPresentationState);
    }

    /// <summary>启动 stack 对齐（源：ensureTunStackOnStartupIfNeeded；失败仅记日志）。</summary>
    private async Task TryAlignTunStackAsync()
    {
        try
        {
            string? preferred = await ResolvePreferredTunStackAsync().ConfigureAwait(true);
            if (await _tunControl!.AlignStackIfEnabledAsync(preferred).ConfigureAwait(true))
            {
                TunRuntimeState state = await _tunControl.FetchRuntimeStateAsync().ConfigureAwait(true);
                _tunSection?.ApplySnapshot(state.Enabled, state.Stack);
                PersistTunState(state);
                AppendLog(L("log.tun.aligned", state.Stack ?? string.Empty));
            }
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            AppendLog(L("log.tun.align_failed", error.Message));
        }
    }

    /// <summary>从运行态回读开关与 stack（源：refreshTunStatusFromRuntimeConfig；失败静默）。</summary>
    private async Task RefreshTunFromRuntimeAsync()
    {
        try
        {
            TunRuntimeState state = await _tunControl!.FetchRuntimeStateAsync().ConfigureAwait(true);
            await Dispatcher.UIThread.InvokeAsync(() =>
            {
                _tunSection?.ApplySnapshot(state.Enabled, state.Stack);
                PersistTunState(state);
            });
        }
        catch (Exception error)
        {
            // IL3HVE：原带 not-OCE 过滤器，超时/取消穿透——本方法被 RunTunPatchAsync 与
            // RestoreTunAtStartupAsync 的 **catch 块内** await，catch 内抛会穿透外层 catch。
            // 回读本就是尽力而为（源：catch {} 静默），改为全捕获使其永不抛。
            FatalLog.Note("[tun-readback] " + error.Message);
        }
    }

    /// <summary>回滚 UI 开关/stack 到当前实际显示前的值（拒绝授权或失败后，抑制事件回放）。</summary>
    private void RollbackTunSelection()
    {
        if (_tunSection == null)
        {
            return;
        }

        AppSettings saved = _settingsStore.Load();
        _tunSection.ApplySnapshot(saved.TunEnabled, saved.TunStack);
        Dispatcher.UIThread.Post(RefreshPresentationState);
    }

    /// <summary>持久化 TUN 实际态（源：persistEditableSettingsSnapshot 的 tun 字段对）。</summary>
    private void PersistTunState(TunRuntimeState state)
    {
        AppSettings saved = _settingsStore.Load();
        _settingsStore.Save(saved with
        {
            TunEnabled = state.Enabled,
            TunStack = string.IsNullOrWhiteSpace(state.Stack) ? saved.TunStack : state.Stack.Trim(),
        });
    }

    private static string NormalizeTunStack(string? stack) =>
        string.IsNullOrWhiteSpace(stack) ? TunControlService.DefaultStack : stack.Trim();

    // ---- Windows 提权（WPF 版 WindowsElevationService 的就地内联对应物） ----

    /// <summary>当前进程是否已提权（管理员令牌；UAC 关闭时管理员组直通亦为 true）。</summary>
    private static bool IsCurrentProcessElevated()
    {
        using var identity = WindowsIdentity.GetCurrent();
        return new WindowsPrincipal(identity).IsInRole(WindowsBuiltInRole.Administrator);
    }

    /// <summary>
    /// 以管理员身份重启应用（runas verb 提权启动新实例）。返回是否成功启动；
    /// 用户在 UAC 弹窗点「否」返回 false（调用方回滚开关意图并如实反馈）。
    /// </summary>
    /// <summary>提权重启。false 有三源，经 <paramref name="userCancelled"/> 结构化区分（IL3HVE M-3：
    /// 不得靠猜异常类型）——1223 用户取消 → 轻反馈；路径为空／其它异常 → Error toast。
    /// 1223 分支保留不删（其它用户机器可能开 UAC）；BOSS 机器 UAC 关闭，取证走门内注入。</summary>
    private static bool TryRestartAsAdministrator(out string? failureMessage, out bool userCancelled)
    {
        userCancelled = false;
        // H6/E6 门内注入（不弹真 UAC、不真提权；双重门，产品路径零改动）
        string? elevationFault = Services.AsyncFaultInjector.NextElevationFault();
        if (elevationFault == "cancel")
        {
            failureMessage = "已取消管理员授权";
            userCancelled = true;
            return false;
        }

        if (elevationFault == "fail")
        {
            failureMessage = "[async-fault:elevation-fail] injected";
            return false;
        }

        string? executablePath = Environment.ProcessPath;
        if (string.IsNullOrWhiteSpace(executablePath))
        {
            failureMessage = "无法确定应用可执行文件路径";
            return false;
        }

        try
        {
            using var process = System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(executablePath)
            {
                Verb = "runas",
                UseShellExecute = true,
                WorkingDirectory = Environment.CurrentDirectory,
            });
            failureMessage = null;
            return true;
        }
        catch (System.ComponentModel.Win32Exception error) when (error.NativeErrorCode == 1223)
        {
            // 用户取消了 UAC 授权（源：authorizationCancelled 的对应物）
            failureMessage = "已取消管理员授权";
            userCancelled = true;
            return false;
        }
        catch (Exception error)
        {
            failureMessage = error.Message;
            return false;
        }
    }

    // ---- 托盘状态与呈现刷新 ----

    /// <summary>主窗状态行的统一刷新（源：macOS 菜单栏 run/sleep 状态语义；托盘图标四态在下方 SetKind）。</summary>
    private void RefreshPresentationState()
    {
        bool coreRunning = _processManager?.IsRunning == true;
        ApiHealth apiHealth = _poller?.Status ?? ApiHealth.Unknown;
        if (_poller?.Version is { Length: > 0 } version)
        {
            _lastKnownCoreVersion = version;
        }

        // TL-47：每次呈现刷新（含轮询快照）同步 mips 门槛，避免版本就绪前判不支持后不再刷新
        RefreshTunMipsSupport();

        // 代理页空态：未运行时显示「启动内核后…」并清掉陈旧面板（源：stopCore 的 clearProxyPresentation）
        _proxyPage?.ApplyCoreRunning(coreRunning);
        if (!coreRunning)
        {
            _proxyProviders?.ClearProviders();
        }

        // TUN 开启用 TUN 品牌图（源：StatusItemContentView 的 tunBrandStatusIconImage 分支）
        _tray?.SetKind(coreRunning
            ? apiHealth == ApiHealth.Healthy
                ? _tunSection?.IsTunEnabled == true ? TrayIconKind.Tun : TrayIconKind.Running
                : TrayIconKind.Logo
            : TrayIconKind.Sleeping);

        _trayMenu?.SetCoreMenuState(coreRunning, _remoteStore?.IsRemoteTarget == true);
        // TL-26：无当前节点时 head 仅「运行中」，不挂「· —」占位（BOSS：「运行中后面是什么」）
        string headNode = _flyout?.NodeName is { Length: > 0 } n && n != "—" ? n : string.Empty;
        _trayMenu?.SetTrayHead(
            coreRunning, headNode,
            Res("TrayMenuHeadRunning") ?? "运行中", Res("TrayMenuHeadStopped") ?? "已停止");
        UpdateTrayToolTip();

        _mainWindow.SetCoreRunning(coreRunning);
        if (_flyout is { } flyout)
        {
            flyout.StateText = coreRunning ? Res("FlyoutStateRunning") ?? "运行中" : Res("FlyoutStateStopped") ?? "已停止";
            flyout.StateIsOk = coreRunning;
        }

        _mainWindow.SetCoreStatusDot(!coreRunning
            ? "#B0B7C0"
            : apiHealth == ApiHealth.Healthy ? "#34A853" : "#B45309");

        if (_settingsPage is not null)
        {
            _settingsPage.KernelVersionText = _lastKnownCoreVersion is { Length: > 0 } kernelVersion
                ? kernelVersion
                : "—";
            _settingsPage.KernelStatusText = coreRunning
                ? _processManager?.RunningProcessId is { } pid
                    ? L("tray.core_status.running_healthy", pid, string.Empty)
                    : null
                : L("tray.core_status.stopped");
        }

        if (!coreRunning)
        {
            _trayCoreStatus = _lastKnownCoreVersion is { Length: > 0 } stoppedVersion
                ? L("tray.core_status.stopped_with_version", stoppedVersion)
                : L("tray.core_status.stopped");
            _mainWindow.SetCoreStatus(_trayCoreStatus);
            _mainWindow.SetStatusRate("↓ —", "↑ —");
            _mainWindow.SetStatusMisc(CoreL10n.T("proxy.traffic.connections", 0));
        }
        else if (apiHealth == ApiHealth.Healthy)
        {
            string healthyVersion = _poller?.Version is string v ? $" · {v}" : string.Empty;
            _trayCoreStatus = L("tray.core_status.running_healthy", _processManager!.RunningProcessId, healthyVersion);
            _mainWindow.SetCoreStatus(_trayCoreStatus);
        }
        else if (apiHealth == ApiHealth.Degraded)
        {
            _trayCoreStatus = L("tray.core_status.running_degraded", _processManager!.RunningProcessId);
            _mainWindow.SetCoreStatus(_trayCoreStatus);
        }
        else
        {
            _trayCoreStatus = L("tray.core_status.running_waiting", _processManager!.RunningProcessId);
            _mainWindow.SetCoreStatus(_trayCoreStatus);
        }
    }

    // ---- 清理 ----


    // ---- 规则页 + 规则覆写（批3 子批 B-2：FR-R01-18；WPF App.xaml.cs 1940-2010 平移） ----

    private void SetupRulesPage()
    {
        _rulesBoard = new RulesBoardService(_apiClient!);
        _rulesPage = new RulesPageViewModel(
            () => RefreshRulesAsync(useProvidersRefresh: true),
            () => _processManager?.IsRunning == true);
        _mainWindow.SetRulesPage(_rulesPage);

        // 规则 tab 前台低频轮询（20s；3s 初延迟——源 refreshLowFrequency）
        _rulesRefreshTimer = new System.Threading.Timer(
            _ => Dispatcher.UIThread.Post(() => _ = RefreshRulesAsync(useProvidersRefresh: false)),
            null,
            TimeSpan.FromSeconds(3),
            TimeSpan.FromSeconds(20));

        // tab 激活即刷（切到规则页立即拉取，不等下一周期；刷新内部自判窗口可见+规则页选中+内核在跑）
        _mainWindow.TabSelectionChanged += (_, _) =>
            Dispatcher.UIThread.Post(() => _ = RefreshRulesAsync(useProvidersRefresh: false));

        SetupRuleOverride();
    }

    private async Task RefreshRulesAsync(bool useProvidersRefresh)
    {
        if (DumpFreezeUiRefresh)
        {
            return;
        }

        if (!_mainWindow.IsVisible || !_mainWindow.IsRulesTabSelected || _processManager?.IsRunning != true)
        {
            // TL-48：用户主动刷新但条件不满足也要给反馈（不再静默）
            if (useProvidersRefresh)
            {
                _mainWindow.ShowInfoToast(Tr("RulesRefreshUnavailable"), InfoBarSeverity.Warning);
            }

            return;
        }

        // 防重入：tab 激活即刷/20s 定时器三源叠加时只保留一次在途请求
        if (Interlocked.CompareExchange(ref _rulesRefreshInFlight, 1, 0) != 0)
        {
            // TL-48：在途被跳过时给用户「刷新中」反馈（原静默 return 致「连个提醒都没有」）
            if (useProvidersRefresh)
            {
                _mainWindow.ShowInfoToast(Tr("RulesRefreshing"));
            }

            return;
        }

        try
        {
            RulesBoard board = useProvidersRefresh
                ? await _rulesBoard!.RefreshProvidersAsync()
                : await _rulesBoard!.RefreshAsync();
            _rulesPage?.ApplyBoard(board);
            _lastRulesRefreshError = null;
            // TL-11：用户主动刷新给瞬态反馈（轮询不弹，避免刷屏）
            if (useProvidersRefresh)
            {
                _mainWindow.ShowInfoToast(Tr("RulesRefreshed"));
            }
        }
        catch (Exception error)
        {
            string fingerprint = error.GetType().FullName + ":" + error.Message;
            if (_lastRulesRefreshError != fingerprint)
            {
                _lastRulesRefreshError = fingerprint;
                AppendLog(L("log.rules.board_refresh_failed", error.Message));
            }

            if (useProvidersRefresh)
            {
                _mainWindow.ShowInfoToast(Tr("RulesRefreshFailed"), InfoBarSeverity.Error);
            }
        }
        finally
        {
            Volatile.Write(ref _rulesRefreshInFlight, 0);
        }
    }

    private void SetupRuleOverride()
    {
        _ruleOverridePage = new RuleOverrideViewModel(
            _ruleOverride!,
            ApplyRuleOverridesAsync,
            () => _processManager?.IsRunning == true,
            message => Dispatcher.UIThread.Post(() => AppendLog(message)),
            OpenOverridesFolder);
        _ruleOverridePage.Restore(_settingsStore.Load().RuleOverrideEnabled);
        _ruleOverridePage.ReloadFromFilesystem();
        _ruleOverridePage.EnabledToggled += enabled =>
        {
            Dispatcher.UIThread.Post(SaveCurrentSettings);
            if (enabled)
            {
                Dispatcher.UIThread.Post(() => _ = ApplyRuleOverridesAsync());
            }
        };
        _mainWindow.SetRuleOverride(_ruleOverridePage);
    }

    private async Task ApplyRuleOverridesAsync()
    {
        if (!_ruleOverridePage?.IsEnabled == true || _remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        if (_processManager?.IsRunning != true)
        {
            _ruleOverridePage?.MarkPending();
            return;
        }

        try
        {
            string configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
            RuleOverrideContent content = _ruleOverride!.LoadContent();
            if (content.Counts.IsEmpty)
            {
                _ruleOverridePage?.MarkEmpty();
                return;
            }

            // 重载走完整组装链（覆写→前置代理注入）：推 payload 全文
            (string launchPath, string? _) = ResolveCoreLaunchConfig(configPath);
            string payload = await File.ReadAllTextAsync(launchPath).ConfigureAwait(false);
            await _apiClient!.RequestNoResponseAsync(
                MihomoEndpoint.PutConfigs(force: false, path: launchPath, payload: payload))
                .ConfigureAwait(false);
            RuleOverrideCounts counts = content.Counts;
            Dispatcher.UIThread.Post(() =>
            {
                _ruleOverridePage?.MarkApplied(Path.GetFileName(configPath), counts);
                AppendLog(L("log.override.applied_running", Path.GetFileName(launchPath)));
            });
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            Dispatcher.UIThread.Post(() =>
            {
                _ruleOverridePage?.MarkFailed(error.Message);
                AppendLog(L("log.override.apply_failed", error.Message));
            });
        }
    }

    /// <summary>打开覆写目录（不存在则先创建）。</summary>
    private void OpenOverridesFolder()
    {
        try
        {
            string directory = ClashBarXPaths.OverridesDirectory();
            _ruleOverride?.EnsureOverridesDirectory();
            Process.Start(new ProcessStartInfo("explorer.exe", directory) { UseShellExecute = true });
        }
        catch (Exception error)
        {
            AppendLog(L("log.override.open_folder_failed", error.Message));
        }
    }


    // ---- 连接页（批3 子批 B-2b：FR-C01-15；WPF App.xaml.cs 2229-2345 平移） ----

    private void SetupConnectionsPage()
    {
        _connectionStatistics = new ConnectionStatisticsService();
        var connectionsPage = new ConnectionsPageViewModel(
            CloseConnectionAsync,
            CloseAllConnectionsAsync,
            message => Dispatcher.UIThread.Post(() => AppendLog(message)),
            isRemoteTarget: () => _remoteStore?.IsRemoteTarget == true);   // W5：远程全量/本地截断分岔键
        _connectionsPage = connectionsPage;
        ConnectionsViewPreferences.Restore(connectionsPage, _settingsStore.Load());
        _mainWindow.SetConnectionsPage(connectionsPage);

        // UI 可见性在 UI 线程上缓存成快照（WS 回调线程直读 UI 属性会跨线程）
        _mainWindow.TabSelectionChanged += (_, _) => RefreshConnectionsVisibility();
        _mainWindow.PropertyChanged += (_, e) =>
        {
            if (e.Property == global::Avalonia.Controls.Window.IsVisibleProperty
                || e.Property == global::Avalonia.Controls.Window.WindowStateProperty)
            {
                RefreshConnectionsVisibility();
            }
        };
        _connectionsPage.PropertyChanged += (_, e) =>
        {
            if (e.PropertyName == nameof(ConnectionsPageViewModel.ShowsStatistics)
                || e.PropertyName == nameof(ConnectionsPageViewModel.StatisticsDimension))
            {
                RefreshConnectionsVisibility();
            }

            if (ConnectionsViewPreferences.IsPreferenceProperty(e.PropertyName))
            {
                ConnectionsViewPreferences.Save(connectionsPage, _settingsStore);
            }
        };
        RefreshConnectionsVisibility();
        StartConnectionsStream();
    }

    /// <summary>连接页可见性与统计视图态快照（仅 UI 线程调用：tab 选中 + 窗口可见且非最小化）。</summary>
    private void RefreshConnectionsVisibility()
    {
        _connectionsUiVisible = _mainWindow
            is { IsVisible: true, WindowState: not global::Avalonia.Controls.WindowState.Minimized, IsConnectionsTabSelected: true };
        _connectionsShowsStatistics = _connectionsPage?.ShowsStatistics == true;
        _connectionsStatisticsDimension = _connectionsPage?.StatisticsDimension ?? TrafficStatisticsDimension.Node;
    }

    private void StartConnectionsStream()
    {
        _connectionsProcessMatchingEnabled = false;
        _streams!.Start(
            "connections",
            () => _apiClient!.CreateWebSocketConnection(MihomoEndpoint.Connections(intervalMilliseconds: 1000)),
            StreamGenerationGuard.Wrap(() => _apiClient!.Generation, async payload =>
            {
                try
                {
                    // 首帧确认 controller 就绪后开启进程识别（FR-C14：应用维度统计前提）
                    if (!_connectionsProcessMatchingEnabled)
                    {
                        _connectionsProcessMatchingEnabled = true;
                        try
                        {
                            await _apiClient!.RequestNoResponseAsync(MihomoEndpoint.PatchConfigs(
                                new JsonObject { ["find-process-mode"] = "always" })).ConfigureAwait(false);
                        }
                        catch (Exception error) when (error is not OperationCanceledException)
                        {
                            Dispatcher.UIThread.Post(() =>
                                AppendLog(L("log.connections.process_matching_failed", error.Message)));
                        }
                    }

                    // 可见性感知（FR-C15）：列表仅连接页可见且非统计视图时输出；统计视图喂当前维度
                    bool statisticsVisible = _connectionsUiVisible && _connectionsShowsStatistics;
                    bool connectionsVisible = _connectionsUiVisible && !_connectionsShowsStatistics;
                    ConnectionStatisticsUpdate update = _connectionStatistics!.Process(
                        payload,
                        includeConnections: connectionsVisible,
                        statisticsDimension: statisticsVisible ? _connectionsStatisticsDimension : null);
                    Dispatcher.UIThread.Post(() =>
                    {
                        if (DumpFreezeUiRefresh)
                        {
                            return;
                        }

                        _connectionsPage?.IngestSnapshot(update);
                        _proxyPage?.UpdateConnectionsCount(update.TotalCount);
                        _mainWindow.SetStatusMisc(_proxyPage?.StatusMiscText ?? string.Empty);
                    });
                }
                catch (JsonException)
                {
                    // 噪声/半包 payload 丢弃（normalize 已滤常见噪声）
                }
                catch (Exception error)
                {
                    Dispatcher.UIThread.Post(() => AppendLog(L("log.connections.handle_failed", error.Message)));
                }
            }));
    }

    private async Task CloseConnectionAsync(string connectionId)
    {
        // IL3HVE B15：单条关闭全链无 catch（同族「全部关闭」有兜）——API 客户端末次尝试 throw 重抛穿透
        try
        {
            await _apiClient!.RequestNoResponseAsync(MihomoEndpoint.CloseConnection(connectionId));
        }
        catch (Exception error)
        {
            SafeUi.Fail(Trf("ToastCloseConnectionFailed", error.Message), AppendLog, _mainWindow.ShowInfoToast);
        }
    }

    private Task CloseAllConnectionsAsync() =>
        _apiClient!.RequestNoResponseAsync(MihomoEndpoint.CloseAllConnections());


    // ---- 日志页（批3 子批 B-2c：FR-L01-13；WPF App.xaml.cs 2358-2400 平移） ----

    private void SetupLogsPage()
    {
        _logsPage = new LogsPageViewModel();
        _logsPage.LogLevelChanged += level =>
        {
            _settingsPage?.CoreSettings.SyncLogLevel(level);   // 设置页同步显示（不重复 PATCH）
            _ = PatchLogLevelAsync(level);
        };
        _mainWindow.SetLogsPage(_logsPage);

        // IL3HVE D 组：全局钩子兜住的异常此前只落文件/事件日志，用户无感知——转写日志页。
        // 回调契约仅 UI 线程（FatalLog 侧已按 CheckAccess 编组）；摘除在 Dispose。
        FatalLog.SetUiSink(line =>
        {
            Services.AsyncFaultInjector.Throw("hook-sink");   // H5①：验①层同步转写 catch 永不抛
            _logsPage?.AppendClashBarLog("error", line);
        });

        // H5①：钩子兜底证据——抛点须在**无 catch 逃逸面**（A 组补 catch 后 handler 内抛点
        // 会被兜住走 toast，到不了钩子），故用无 catch 的 Post lambda 注入。
        if (Services.AsyncFaultInjector.Has("hook-post"))
        {
            Dispatcher.UIThread.Post(() => Services.AsyncFaultInjector.Throw("hook-post"));
        }

        // H5③（承接 H3②）：非 UI 源 Report → Post 跨线程 → lambda 内 sink 抛 → ②层 catch
        // 只走文件通道。用 ThreadPool 而非 Task 丢弃，避免新增丢弃式 fire-and-forget。
        if (Services.AsyncFaultInjector.Has("hook-post-ui"))
        {
            ThreadPool.QueueUserWorkItem(_ => FatalLog.Report(
                "Dispatcher", new InvalidOperationException("[async-fault:hook-post-ui] non-UI source")));
        }

        // H5②/H6：A 组失败反馈端到端取证（A12 托盘复制命令 + A9 订阅刷新）。
        // 门内自动触发真实 handler，配合 clipboard/refresh 抛点产出失败 toast 与日志页行。
        if (Services.AsyncFaultInjector.Has("auto-a"))
        {
            Dispatcher.UIThread.Post(async () =>
            {
                // async lambda 塞进 Post(Action)＝async void 伪装，自身必须包 catch（A11 同款纪律）
                try
                {
                    await TriggerAsyncFaultsForForensicAsync();
                }
                catch (Exception error)
                {
                    FatalLog.Note("[async-fault:auto-a] " + error.Message);
                }
            }, DispatcherPriority.Background);
        }

        // mihomo 日志 150ms 批量刷（FR-L11：40 条缓冲）
        _mihomoLogFlushTimer = new global::Avalonia.Threading.DispatcherTimer
        {
            Interval = LogsPageViewModel.MihomoLogFlushInterval,
        };
        _mihomoLogFlushTimer.Tick += (_, _) =>
        {
            if (!DumpFreezeUiRefresh)
            {
                _logsPage.FlushPendingMihomoLogs();
            }
        };
        _mihomoLogFlushTimer.Start();

        // 面板可见性：隐藏或最小化时收紧内存上限到 20（FR-L12）
        _mainWindow.PropertyChanged += (_, e) =>
        {
            if (e.Property == global::Avalonia.Controls.Window.IsVisibleProperty
                || e.Property == global::Avalonia.Controls.Window.WindowStateProperty)
            {
                UpdateLogsPanelVisibility();
            }
        };
        UpdateLogsPanelVisibility();

        StartLogsStream();
    }

    private void UpdateLogsPanelVisibility() =>
        _logsPage?.SetPanelVisible(
            _mainWindow is { IsVisible: true, WindowState: not global::Avalonia.Controls.WindowState.Minimized });

    private async Task PatchLogLevelAsync(string level)
    {
        try
        {
            await _apiClient!.RequestNoResponseAsync(MihomoEndpoint.PatchConfigs(
                new JsonObject { ["log-level"] = level })).ConfigureAwait(false);
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            AppendLog(L("log.logs.handle_failed", error.Message));
        }
    }

    private void StartLogsStream()
    {
        _streams!.Start(
            "logs",
            () => _apiClient!.CreateWebSocketConnection(MihomoEndpoint.Logs(level: null)),
            StreamGenerationGuard.Wrap(() => _apiClient!.Generation, HandleLogsPayload));
    }

    /// <summary>logs WS payload 解码+入队（lambda 体提取；无 await 的 async lambda 报 CS1998）。</summary>
    private Task HandleLogsPayload(ReadOnlyMemory<byte> payload)
    {
        try
        {
            if (MihomoLogDecoder.TryDecode(payload.Span, out string level, out string message))
            {
                // 守护开启时统计「TCP 走代理的拨号失败」（日志流常开为即时触发源）
                _proxyGuard?.NoteKernelLogLine(level, message);
                Dispatcher.UIThread.Post(() => _logsPage?.QueueMihomoLog(level, message));
            }
        }
        catch (Exception error)
        {
            Dispatcher.UIThread.Post(() => AppendLog(L("log.logs.handle_failed", error.Message)));
        }

        return Task.CompletedTask;
    }

    public void Dispose()
    {
        if (_disposed)
        {
            return;
        }

        _disposed = true;
        DisposeNetworkRecovery();   // W3：摘 NetworkChange 订阅＋取消恢复任务
        FatalLog.SetUiSink(null);   // 日志页随壳收尾摘除，钩子转写回落文件通道
        _proxyRefreshTimer?.Dispose();
        _subscriptionAutoUpdateTimer?.Dispose();
#if DEBUG
        _fakeMemoryGuardTimer?.Dispose();
#endif
        _rulesRefreshTimer?.Dispose();
        _mihomoLogFlushTimer?.Stop();
        _streams?.Dispose();   // traffic WS（连接/重连循环随会话取消收尾）
        _ssidMonitor?.Dispose();
        _serviceCheckStore?.Dispose();
        _releaseService?.Dispose();
        _mihomoReleaseService?.Dispose();
        _configWatcher?.Dispose();
        _configRootWatcher?.Dispose();
        _configDebounceTimer?.Dispose();
        _proxyGuard?.Dispose();
        _guardTriggerEvent?.Dispose();   // 监听线程经 ObjectDisposedException 退循环（后台线程不挡退出）
        _exitEvent?.Dispose();
        _proxyWatcher?.Dispose();
        _poller?.Dispose();
        _apiClient?.Dispose();

        // W9 D4：退出清理结果落 key——有 managed 前提且非远程才清；Disable 写后读回成功记 true，
        // 失败/无前提/远程记 false。reader 启动时据此挂恢复意图（残留由 --cleanup-proxy 兜底收）。
        bool quitCleanupSucceeded = _systemProxy is not null
            && SystemProxyQuitCleanup.TryCleanup(_systemProxy, _remoteStore?.IsRemoteTarget == true);
        try
        {
            _settingsStore.Save(_settingsStore.Load() with { SystemProxyQuitCleanupSucceeded = quitCleanupSucceeded });
        }
        catch (Exception error)
        {
            FatalLog.Note("[system-proxy-quit-key] " + error.Message);
        }

        _systemProxy?.Dispose();
        _tray?.Dispose();
        _processManager?.StopImmediately();
        _processManager?.Dispose();
    }

}
