// [V5-GUARD-PROBE-A] frozen-guard 反向验证探针，下一笔提交即还原，净 diff 为零（IL3HVD）。
using System.Diagnostics;
using System.IO;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Windows;
using System.Windows.Threading;
using ClashBarX.App.Core;
using ClashBarX.Core.Config;
using ClashBarX.Core.Connections;
using ClashBarX.Core.CorpProxy;
using ClashBarX.Core.Tun;
using ClashBarX.Core.Json;
using ClashBarX.Core.Logging;
using ClashBarX.Core.Maintenance;
using ClashBarX.Core.Mihomo;
using ClashBarX.Core.Models;
using ClashBarX.Core.Overrides;
using ClashBarX.Core.Proxies;
using ClashBarX.Core.ProxyGuard;
using ClashBarX.Core.Remote;
using ClashBarX.Core.ServiceChecks;
using ClashBarX.Core.Ssid;
using ClashBarX.Core.Rules;
using ClashBarX.Core.Runtime;
using ClashBarX.Core.Streams;
using ClashBarX.Core.Subscriptions;
using ClashBarX.Core.SystemProxy;
using ClashBarX.Core.Updates;
using ClashBarX.Core.WebUI;

namespace ClashBarX.App;

/// <summary>
/// 应用入口与生命周期：托盘常驻、mihomo sidecar 启停、API 就绪轮询、系统代理开关与订阅管理。
/// 启动序列：托盘就绪 → 探测内核与配置（优先订阅选中配置）→ 拉起 sidecar → 轮询 /version
/// → 按持久化设置恢复系统代理开启意图。
/// </summary>
public partial class App : Application
{
    /// <summary>MVP 默认控制器地址（后续接入「从配置读取 external-controller」后移除）。</summary>
    private const string DefaultController = "127.0.0.1:9090";

    /// <summary>订阅下载 UA 的缺省内核版本（源：defaultMihomoVersionForUserAgent）。</summary>
    private const string DefaultMihomoVersionForUserAgent = "v1.19.27";

    private static readonly TimeSpan ForegroundPollInterval = TimeSpan.FromSeconds(4);
    private static readonly TimeSpan BackgroundPollInterval = TimeSpan.FromSeconds(12);

    private readonly AppSettingsStore _settingsStore = new();
    private SubscriptionService? _subscriptions;

    private MihomoProcessManager? _processManager;
    private MihomoApiClient? _apiClient;
    private ApiStatusPoller? _poller;
    private SystemProxyService? _systemProxy;
    private SystemProxySectionViewModel? _systemProxySection;
    /// <summary>启动自动开启系统代理的挂起意图台账（源：SystemProxyLaunchRestoreMachine——只记账，执行走既有恢复链）。</summary>
    private SystemProxyLaunchRestoreMachine _launchRestore = new();
    private RegistryWatcher? _proxyWatcher;
    private TrayIconService? _tray;
    private MainWindow? _mainWindow;
    private ProxyPageViewModel? _proxyPage;
    private ProxyBoardService? _proxyBoard;
    private ProxyProvidersSectionViewModel? _proxyProviders;
    private TunControlService? _tunControl;
    private TunSectionViewModel? _tunSection;
    private RemoteMachineStore? _remoteStore;
    /// <summary>机器目标切换中（源：isSwitchingMachine——禁用头部切换器与 WebUI 入口）。</summary>
    private bool _isSwitchingMachine;
    private WlanSsidMonitor? _ssidMonitor;
    private SsidStrategySectionViewModel? _ssidStrategy;
    private ServiceCheckStore? _serviceCheckStore;
    private ServiceChecksSectionViewModel? _serviceChecks;
    /// <summary>SSID 策略日志指纹去重（源：ssidStrategyLastLogFingerprint）。</summary>
    private string? _ssidStrategyLastLogFingerprint;
    private AppReleaseService? _releaseService;
    private AppReleaseService? _mihomoReleaseService;
    /// <summary>状态栏版本项的可用更新缓存（语言切换重推复用；null=无更新）。</summary>
    private AppReleaseInfo? _availableAppUpdate;
    /// <summary>WebUI 入口地址（源：controllerUIURL——随配置快照与切换目标刷新）。</summary>
    private string _controllerUiUrl = ControllerWebUiUrl.Build(
        DefaultController, null, externalUiConfigured: false, externalUiName: null);
    private ConnectionsPageViewModel? _connectionsPage;
    private ConnectionStatisticsService? _connectionStatistics;
    private bool _connectionsProcessMatchingEnabled;
    private RulesBoardService? _rulesBoard;
    private RulesPageViewModel? _rulesPage;
    private RuleOverrideService? _ruleOverride;
    private RuleOverrideViewModel? _ruleOverridePage;

    // ---- 订阅合并管道（Issue #3，源：macOS AppViewModel+SubscriptionMerge） ----

    private SubscriptionMergeService? _mergeService;
    private SubscriptionMergeViewModel? _mergeEditor;
    /// <summary>最近一次组装链是否产出合并版（内核异常退出时归因用；mihomo -t 前置校验的 Windows 对应语义）。</summary>
    private bool _lastLaunchMergePipelined;
    private CorpProxySectionViewModel? _corpProxy;
    private SettingsPageViewModel? _settingsPage;
    private bool _coreSettingsLoaded;
    private FileSystemWatcher? _configWatcher;
    private FileSystemWatcher? _configRootWatcher;
    private readonly object _configDebounceGate = new();
    private System.Threading.Timer? _configDebounceTimer;
    /// <summary>配置重载判定门（事件当信号、签名做判定；基线在内核加载配置的时点刷新）。</summary>
    private readonly ConfigReloadGate _configReloadGate = new();

    /// <summary>连接页 UI 可见性快照（UI 线程维护，供 WS 后台线程读取——直接读 WPF 属性会跨线程异常）。</summary>
    private volatile bool _connectionsUiVisible;

    /// <summary>连接页统计视图态快照（UI 线程维护：VM 属性变化经 PropertyChanged 联动刷新）。</summary>
    private volatile bool _connectionsShowsStatistics;
    private TrafficStatisticsDimension _connectionsStatisticsDimension = TrafficStatisticsDimension.Node;
    private LogsPageViewModel? _logsPage;
    private DispatcherTimer? _mihomoLogFlushTimer;
    private ProxyGuardService? _proxyGuard;
    private ProxyGuardSettingsViewModel? _guardSettings;
    /// <summary>守护周期秒数（UI 线程写、守护后台循环每轮读——volatile 保证可见性）。</summary>
    private volatile int _guardIntervalSeconds = 300;
    private bool _cliProxyGuardTrigger;
    private EventWaitHandle? _guardTriggerEvent;
    /// <summary>防双开互斥体（首实例持有到退出；提权换位前显式拆除）。</summary>
    private Mutex? _singleInstanceMutex;
    private EventWaitHandle? _activateInstanceEvent;
    private StreamCoordinator? _streams;
    private System.Threading.Timer? _proxyRefreshTimer;
    private string? _lastProxyRefreshError;
    private System.Threading.Timer? _rulesRefreshTimer;
    private string? _lastRulesRefreshError;

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);

        // 未处理异常兜底：写文件留栈（否则 WinExe 崩溃无任何现场，真机排障无从下手）
        DispatcherUnhandledException += (_, args) =>
        {
            File.WriteAllText(
                Path.Combine(ClashBarXPaths.AppDataRoot(), "crash-ui.log"),
                $"[UI {DateTime.Now:O}] {args.Exception}");
            args.Handled = true;
        };
        AppDomain.CurrentDomain.UnhandledException += (_, args) =>
        {
            File.WriteAllText(
                Path.Combine(ClashBarXPaths.AppDataRoot(), "crash.log"),
                $"[{DateTime.Now:O}] {args.ExceptionObject}");
        };
        TaskScheduler.UnobservedTaskException += (_, args) =>
        {
            File.WriteAllText(
                Path.Combine(ClashBarXPaths.AppDataRoot(), "crash-task.log"),
                $"[task {DateTime.Now:O}] {args.Exception}");
            args.SetObserved();
        };

        // CLI 触发（源：--proxy-guard——已有实例时通知其立即探测后本进程退出
        //（ProxyGuardCLI 的 exit(0) 语义）；本实例为首个实例时随启动触发）
        _cliProxyGuardTrigger = Environment.GetCommandLineArgs()
            .Contains(ProxyGuardService.CliTriggerArgument, StringComparer.OrdinalIgnoreCase);
        if (_cliProxyGuardTrigger && TryTriggerRunningGuardInstance())
        {
            Shutdown();   // 已通知运行中实例，不再启动第二份主窗/托盘/内核（避免抢占 9090 控制端口）
            return;
        }

        // 卸载器温和关闭（源：UninstallRun 的 --exit——通知运行实例退出后自身退出）
        if (Environment.GetCommandLineArgs().Contains(ExitArgument, StringComparer.OrdinalIgnoreCase))
        {
            TryNotifyExitToRunningInstance();
            Shutdown();
            return;
        }

        // 防双开（Issue IL27V7；macOS LaunchServices 天然单实例的 Windows 对应物）：
        // 第二实例到此即退——不建主窗/托盘/内核，避免 mihomo 抢 9090/7890 端口、
        // 双托盘图标、系统代理互覆与 AppData 并发写。排在 --exit / --proxy-guard 之后：
        // 那两条是「通知既有实例后即退」的 CLI 语义，先过单实例会把激活语义错安在
        // 卸载/守护触发头上（卸载通知反而唤起主窗）。
        if (!TryAcquireSingleInstanceLock())
        {
            ActivateRunningInstance();
            Shutdown();
            return;
        }

        StartActivateInstanceListener();

        // 静默启动（开机自启命令携带 --minimized）：只进托盘，主窗延迟到托盘打开
        _startMinimized = Environment.GetCommandLineArgs()
            .Contains(MinimizedArgument, StringComparer.OrdinalIgnoreCase);

        _processManager = new MihomoProcessManager();
        _processManager.OnLog += line => PostUi(() =>
            _logsPage?.QueueMihomoLog(MihomoLogDecoder.NormalizeLevel(line), line));
        // Windows 侧无 mihomo -t 前置校验（Mac 的 handleConfigValidationFailure 归因点）：
        // 非预期退出时若最近一次启动用过合并产物，归因提示指向订阅合并管道
        _processManager.OnTermination += exitCode => PostUi(() =>
        {
            if (_lastLaunchMergePipelined)
            {
                _mainWindow?.AppendLog(L("log.merge.core_exit_hint", exitCode));
            }

            NoteLaunchRestoreCoreTermination();   // 源：onTermination 的 note 触点（与启动失败共用幂等位，开关开才记）
            RefreshPresentationState();
        });

        _subscriptions = new SubscriptionService(
            Path.Combine(ClashBarXPaths.AppDataRoot(), "configs"),
            Path.Combine(ClashBarXPaths.AppDataRoot(), "subscriptions.json"));
        // 订阅下载经企业代理（Issue #2 决策点 3，源：corpProxySubscriptionEndpoint）；未启用返回 null 走默认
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

        // 订阅合并管道服务（Issue #3）：必须在 StartCoreAtStartupAsync 之前就绪——启动组装链链首要用
        _mergeService = new SubscriptionMergeService(
            ClashBarXPaths.MergeOverridesDirectory(), ClashBarXPaths.MergedRuntimeDirectory());

        _mainWindow = new MainWindow();
        _mainWindow.SubscriptionImportRequested += OnSubscriptionImportRequested;
        _mainWindow.LocalImportRequested += OnLocalImportRequested;
        _mainWindow.ConfigActivateRequested += OnConfigActivateRequested;
        _mainWindow.ConfigRemoveRequested += OnConfigRemoveRequested;
        _mainWindow.CoreStartRequested += () => RunFireAndForget(() => StartCoreManualAsync(), "StartCoreManualAsync");
        _mainWindow.CoreStopRequested += () => RunFireAndForget(() => StopCoreManualAsync(), "StopCoreManualAsync");
        _mainWindow.CoreRestartRequested += () => RunFireAndForget(() => RestartCoreManualAsync(), "RestartCoreManualAsync");
        _mainWindow.SubscriptionRefreshRequested += OnSubscriptionRefreshRequested;
        _mainWindow.SubscriptionRefreshAllRequested += OnSubscriptionRefreshAllRequested;
        _mainWindow.ConfigPersonalizeRequested += name => PostUi(
            new Action(() => OpenSubscriptionMergeEditor(name)));
        _mainWindow.CopyProxyCommandRequested += shell => RunFireAndForget(() => OnCopyProxyCommandRequestedAsync(shell), "OnCopyProxyCommandRequestedAsync");
        _mainWindow.MachineTargetSwitchRequested += machineId => RunFireAndForget(() => SwitchMachineTargetAsync(machineId), "SwitchMachineTargetAsync");
        _mainWindow.ManageMachinesRequested += OpenRemoteMachineManager;
        _mainWindow.OpenWebUIRequested += OpenControllerWebUI;
        // 应用菜单（左上角 App 图标）：关于=弹关于对话框（关于卡已随 1.0.0 定稿从设置页移除，
        // 旧落点成了无效果入口）；检查更新=设置页滚到维护卡（让「检查中…」按钮即时可见）再执行检查命令
        _mainWindow.AppAboutRequested += () => PostUi(() => ShowAboutDialog());
        _mainWindow.AppCheckUpdateRequested += () => PostUi(() =>
        {
            _mainWindow.SelectSettingsTabAtMaintenance();
            _settingsPage?.CheckUpdateCommand.Execute(null);
        });
        // 状态栏右下角版本项打开发布页（与设置页发布页入口共用 OpenReleasePageUrl）
        _mainWindow.StatusStripReleaseOpenRequested += OpenReleasePageUrl;

        _tray = new TrayIconService();
        _tray.ShowMainWindowRequested += ShowMainWindow;
        _tray.ExitRequested += ExitFromTray;
        _tray.SystemProxyToggled += OnSystemProxyToggled;
        _tray.CopyProxyCommandRequested += shell => RunFireAndForget(() => OnCopyProxyCommandRequestedAsync(shell), "OnCopyProxyCommandRequestedAsync");
        // 托盘内核操作组（定稿：与主窗互斥按钮同链路）
        _tray.CoreStartRequested += () => RunFireAndForget(() => StartCoreManualAsync(), "StartCoreManualAsync");
        _tray.CoreStopRequested += () => RunFireAndForget(() => StopCoreManualAsync(), "StopCoreManualAsync");
        _tray.CoreRestartRequested += () => RunFireAndForget(() => RestartCoreManualAsync(), "RestartCoreManualAsync");
        // 托盘 TUN 二级菜单（定稿：关 TUN / 选 stack=开启并切换，走与主窗同链路含 UAC 引导）
        _tray.TunOffRequested += () => PostUiAsync(() => OnTunToggleRequestedAsync(false));
        _tray.TunStackSelected += stack => PostUiAsync(() => OnTunStackSelectedAsync(stack));
        // 托盘分流模式子菜单：经代理页 VM 走统一 PATCH 链路（UI radio 同步）
        _tray.ModeChanged += mode => PostUi(() =>
        {
            if (_proxyPage != null)
            {
                _proxyPage.Mode = mode;
            }
        });

        // 启动即显示主窗（可见反馈）；静默形态只进托盘（--minimized 自启参数显式静默，
        // 或默认静默进托盘开关开着——IL28TK）；关闭主窗 = 隐藏到托盘，退出走托盘菜单；
        // 二次启动经 ActivateInstance 唤窗不受此判定影响
        if (StartupWindowPolicy.ShouldShowMainWindow(_startMinimized, _settingsStore.Load().SilentStartupEnabled))
        {
            _mainWindow.Show();
        }
        RefreshConfigList();

        // 远程机器仓库（源：RemoteMachineStore——启动恢复激活目标，远程目标下
        // 不拉本机内核（源：Initialization 的 isRemoteTarget guard）且 API 指向远程）
        _remoteStore = new RemoteMachineStore();
        _remoteStore.MachinesChanged += () => PostUi(() =>
        {
            RefreshMachineSelector();
            ApplyRemoteReadonlyState();
        });
        _remoteStore.StatusChanged += machineId => PostUi(() => UpdateMachineStatusDot(machineId));
        RefreshMachineSelector();
        ApplyRemoteReadonlyState();

        // 启动自动开启系统代理求值（IL28TQ）：先于自动拉起挂起意图（失败记账看来源）
        EvaluateLaunchRestoreAtStartup();
       RunFireAndForget(() => StartCoreAtStartupAsync(), "StartCoreAtStartupAsync");
        StartApiPolling();
        SetupSystemProxy();
        SetupProxyPage();
        SetupTunSection();
        SetupSsidStrategy();
        SetupServiceChecks();
        SetupRulesPage();
        SetupSubscriptionMerge();
        SetupConnectionsPage();
        SetupLogsPage();
        SetupProxyGuard();
        SetupSettingsPage();
        SetupConfigMonitoring();
    }

    // ---- 设置页（M4-3：外观/语言/自启/流量概览；源 AppViewModel+Settings.swift） ----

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
                new LaunchAtLoginService().Apply(enabled, Environment.ProcessPath!);
                SaveCurrentSettings();
                return Task.CompletedTask;
            },
        };
        _settingsPage.CoreSettings.PatchConfigAsync = async (key, value) =>
        {
            try
            {
                await _apiClient!.RequestNoResponseAsync(
                    MihomoEndpoint.PatchConfigs(new JsonObject { [key] = JsonValue.Create(value) }));
            }
            catch (Exception error) when (error is not OperationCanceledException)
            {
                _mainWindow?.AppendLog(L("log.settings.patch_failed", key, error.Message));
            }
        };
        _settingsPage.CoreSettings.RestoreCloseConnections(saved.CloseConnectionsOnSwitch);
        _settingsPage.CoreSettings.CloseConnectionsChanged += _ => SaveCurrentSettings();
        _settingsPage.CoreSettings.LogLevelChanged += level => _logsPage?.SyncLogLevel(level);

        // 维护动作（源：AppViewModel+Maintenance——GEO 热更新与内核自升级）
        var maintenance = new MaintenanceService(_apiClient!);
        _settingsPage.UpgradeGeoRequested = async () =>
        {
            // 源：upgradeGeo 的 requestNoResponse——内核回 204 无响应体，2xx 即成功
            await maintenance.UpgradeGeoAsync();
            string message = L("log.maintenance.geo_updated");
            _mainWindow?.AppendLog($"[maintenance] {message}");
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
            _mainWindow?.AppendLog($"[maintenance] {message}");
            return message;
        };
        _settingsPage.FlushFakeIPRequested = async () =>
        {
            await maintenance.FlushFakeIPCacheAsync();
            string message = L("log.maintenance.flush_fakeip");
            _mainWindow?.AppendLog($"[maintenance] {message}");
            return message;
        };
        _settingsPage.FlushDNSRequested = async () =>
        {
            await maintenance.FlushDNSCacheAsync();
            string message = L("log.maintenance.flush_dns");
            _mainWindow?.AppendLog($"[maintenance] {message}");
            return message;
        };
        _settingsPage.AppearanceChanged += mode =>
        {
            AppearanceManager.ApplyTheme(mode);
            SaveCurrentSettings();
        };
        // 静默启动开关即时落盘（下次启动生效）
        _settingsPage.SilentStartupChanged += _ => SaveCurrentSettings();
        // 启动时自动开启系统代理开关即时落盘（下次启动生效）
        _settingsPage.AutoEnableSystemProxyChanged += _ => SaveCurrentSettings();
        _settingsPage.LanguageChanged += languageChanged =>
        {
            AppearanceManager.ApplyLanguage(languageChanged);
            _settingsPage?.ReloadLocalizedTexts();   // 开关行标题/说明随语言即时重推（代码侧动态文案）
            SaveCurrentSettings();
            RefreshPresentationState();   // 托盘 tooltip 与状态行随语言即时更新（评审 P2）
            _serviceChecks?.RefreshLanguage();   // 服务连通性区块文案随语言即时更新
            _mainWindow?.SetStatusStripRelease(_availableAppUpdate);   // 状态栏版本项悬停提示随语言即时重排
        };

        // 关于与更新检查（源：refreshLatestAppRelease + availableAppUpdate + footer 链接）。
        // 应用自身走发版列表按 Windows 资产过滤：/releases/latest 不区分平台，macOS 发版较新时会误报
        _releaseService = new AppReleaseService();
        string currentVersion = CurrentAppVersionText();
        _settingsPage.CurrentVersionText = currentVersion;
        _mainWindow?.SetStatusStripVersion(currentVersion);   // 右下角版本基线（启动查回来前先显当前版本）
        _settingsPage.CheckUpdateRequested = async () =>
        {
            AppReleaseInfo? update = AppReleaseService.ResolveAvailableUpdate(
                await _releaseService!.FetchLatestWindowsReleaseAsync(currentVersion), currentVersion);
            PostUi(() => ApplyStatusStripRelease(update));   // 手动查同步喂状态栏版本项
            return update;
        };
        // 内核块更新检查（定稿：mihomo releases latest 对比当前内核版本；发现新版后才显示升级按钮）
        _mihomoReleaseService = new AppReleaseService(
            latestReleaseUrl: "https://api.github.com/repos/MetaCubeX/mihomo/releases/latest");
        _settingsPage.CheckKernelUpdateRequested = async () =>
        {
            string kernelVersion = _lastKnownCoreVersion is { Length: > 0 } known ? known : "0.0.0";
            return AppReleaseService.ResolveAvailableUpdate(
                await _mihomoReleaseService.FetchLatestReleaseAsync(kernelVersion), kernelVersion);
        };
        _settingsPage.OpenReleasePageRequested += OpenReleasePageUrl;
       RunFireAndForget(() => CheckUpdateAtStartupAsync(), "CheckUpdateAtStartupAsync");
        _settingsPage.TrafficOverviewChanged += visible =>
        {
            if (_proxyPage != null)
            {
                _proxyPage.ShowTrafficOverview = visible;
            }

            SaveCurrentSettings();
        };
        _settingsPage.Restore(appearance, language, saved.LaunchAtLogin, saved.ShowTrafficOverview, saved.SilentStartupEnabled, saved.AutoEnableSystemProxyOnLaunch);
        _settingsPage.IsRemoteTarget = _remoteStore?.IsRemoteTarget == true;   // 远程目标下开关行追加「(本地)」标注
        _proxyPage!.ShowTrafficOverview = saved.ShowTrafficOverview;
        AppearanceManager.ApplyTheme(appearance);   // 启动应用持久化外观
        AppearanceManager.ApplyLanguage(language);   // 启动应用持久化语言
        _mainWindow!.SetSettingsPage(_settingsPage);
        _mainWindow.SetProxyPortsSection(_settingsPage.CoreSettings);   // 网络页端口卡跨页共享核心设置 VM
    }

    /// <summary>切换内核日志等级（日志页快捷入口；PATCH /configs log-level）。</summary>
    private async Task PatchLogLevelAsync(string level)
    {
        try
        {
            await _apiClient!.RequestNoResponseAsync(
                MihomoEndpoint.PatchConfigs(new JsonObject { ["log-level"] = level }));
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            _mainWindow?.AppendLog(L("log.logs.level_failed", error.Message));
        }
    }

    /// <summary>切换分流模式（rule/global/direct；PATCH /configs 即时生效）。</summary>
    private async Task PatchModeAsync(string mode)
    {
        try
        {
            await _apiClient!.RequestNoResponseAsync(
                MihomoEndpoint.PatchConfigs(new JsonObject { ["mode"] = mode }));
            _mainWindow?.AppendLog(L("log.mode.switched", mode));
            _tray?.ShowTransientMessage(L("log.tray.mode_changed", mode));
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            _mainWindow?.AppendLog(L("log.mode.switch_failed", error.Message));
        }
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
            ConfigSnapshot snapshot = await _apiClient!.RequestAsync<ConfigSnapshot>(MihomoEndpoint.GetConfigs());
            _coreSettingsLoaded = true;
            await Dispatcher.BeginInvoke(() =>
            {
                _settingsPage?.CoreSettings.ApplySnapshot(
                    snapshot.AllowLan, snapshot.Ipv6, snapshot.TcpConcurrent, snapshot.LogLevel,
                    snapshot.MixedPort, snapshot.Port, snapshot.SocksPort, snapshot.RedirPort, snapshot.TproxyPort);
                _proxyPage?.ApplyMode(snapshot.Mode ?? "rule");
                _tray?.SetModeChecked(snapshot.Mode ?? "rule");
                _logsPage?.SyncLogLevel(snapshot.LogLevel ?? "info");
                _tunSection?.ApplySnapshot(snapshot.TunEnabled ?? false, snapshot.Tun?.Stack);   // 运行态显示同步（源：AppViewModel+Polling 的 tunStack 同步）
               RunFireAndForget(() => RestoreTunAtStartupAsync(), "RestoreTunAtStartupAsync");   // API 就绪后的 TUN 恢复链路（源：validate/verify/align 三连）
                ApplyControllerUiUrl(snapshot);   // WebUI 入口随配置刷新（源：applyExternalUIConfiguration + controllerUIURL）
            });
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            // API 未就绪/瞬断：静默等待下次 healthy 事件重试
            _ = error;
        }
    }

    protected override void OnExit(ExitEventArgs e)
    {
        // 兜底：正常退出路径也会先在此终结内核，避免任何路径漏杀
        _proxyRefreshTimer?.Dispose();
        _rulesRefreshTimer?.Dispose();
        _ssidMonitor?.Dispose();
        _serviceCheckStore?.Dispose();   // 停周期与在途探测（探测为纯观察，无需其他收尾）
        _releaseService?.Dispose();
        _mihomoReleaseService?.Dispose();
        _configWatcher?.Dispose();
        _configRootWatcher?.Dispose();
        _configDebounceTimer?.Dispose();
        _mihomoLogFlushTimer?.Stop();
        _proxyGuard?.Dispose();
        _guardTriggerEvent?.Dispose();
        _activateInstanceEvent?.Dispose();
        // 不显式 ReleaseMutex：进程退出由内核回收；持有中关闭句柄，若恰有第二实例
        // 开着句柄会 abandoned——对方按崩溃残留当首实例，语义正确
        _singleInstanceMutex?.Dispose();
        _streams?.Dispose();
        _proxyWatcher?.Dispose();
        _poller?.Dispose();
        _apiClient?.Dispose();

        // 内核随退出终结，系统代理必须一并关闭——否则注册表指向死端口、用户断网
        if (_systemProxy?.ExpectedTarget != null)
        {
            _systemProxy.Disable();
        }

        _systemProxy?.Dispose();
        _tray?.Dispose();
        _processManager?.StopImmediately();
        _processManager?.Dispose();
        base.OnExit(e);
    }

    private async Task StartCoreAtStartupAsync()
    {
        // 远程目标不拉本机内核（源：AppViewModel+Initialization 的 isRemoteTarget guard）
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        // no-core 策略：内核未放置时不尝试启动；首次启动弹一次安装引导（源：presentInitialNoCoreSetupGuideIfNeeded），
        // 其后只记日志提示（代理页空态与订阅区引导负责指路）
        if (!IsCoreBinaryPresent())
        {
            _mainWindow?.AppendLog(L("log.core.startup_hint", ClashBarXPaths.CoreDirectory(), ClashBarXPaths.DefaultConfigPath()));
            NoteLaunchRestoreCoreFailure();   // 内核就绪无望：挂起意图记账一条「请手动开启」（开关开才记）
            // 延后到启动流程收尾再弹：模态对话框的嵌套消息循环不能卡在 OnStartup 中间（PostUi 显式 fire-and-forget 封装）
            PostUi(
                DispatcherPriority.ApplicationIdle,
                new Action(() => ShowCoreSetupGuide(CoreSetupGuideTrigger.Startup)));
            return;
        }

        // 没有可启动的配置（还没导入订阅）：不把不存在的配置路径交给内核（内核会立刻退出）；
        // 启动自动拉起不弹窗（源：auto trigger 的 startupErrorMessage 语义），由代理页与订阅区的空态提示引导
        if (!HasRunnableConfig())
        {
            _mainWindow?.AppendLog(L("log.start.no_config_hint"));
            NoteLaunchRestoreCoreFailure();   // 同上：内核就绪无望，挂起意图记账
            return;
        }

        MihomoProcessManager manager = _processManager!;
        try
        {
            // 优先订阅选中配置；否则根目录手工 config.yaml；组装链按需换覆写 runtime / 前置代理注入版
            string configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
            (string launchPath, string? workingDirectory) = ResolveCoreLaunchConfig(configPath);
            CoreLifecycleStatus status = await manager.StartAsync(
                launchPath,
                workingDirectory,
                DefaultController);
            _ = status;
            // 内核已按该配置内容启动：刷新监视基线（签名判定不再放行同一签名）
            _configReloadGate.UpdateBaseline(configPath);
        }
        catch (MihomoBinaryResolutionException)
        {
_mainWindow?.AppendLog(L("log.core.startup_hint", ClashBarXPaths.CoreDirectory(), ClashBarXPaths.DefaultConfigPath()));
            NoteLaunchRestoreCoreFailure();   // 同上：内核就绪无望，挂起意图记账
        }
        catch (Exception error)
        {
            _mainWindow?.AppendLog($"[startup] {error.Message}");
            NoteLaunchRestoreCoreFailure();   // 源：reportCoreStartFailure 的 note 触点（开关开才记，幂等）
        }
        finally
        {
            PostUi(RefreshPresentationState);
        }
    }

    /// <summary>
    /// API 就绪轮询（源：AppViewModel+Polling.swift）：前台 4s / 后台 12s，
    /// healthy/degraded 状态与错误指纹去重日志由 Core 的 ApiStatusPoller 承担。
    /// </summary>
    private void StartApiPolling()
    {
        // 远程目标时 API 指向远程控制器（源：switchToMachineTarget 的 controller 切换）；
        // UpdateCredentials 后流与轮询随连接工厂闭包自动跟随新目标
        (string controller, string? secret) = ResolveActiveController();
        _apiClient = new MihomoApiClient(controller, secret);
        _poller = new ApiStatusPoller(
            _apiClient,
            intervalProvider: () => _mainWindow is { IsVisible: true } ? ForegroundPollInterval : BackgroundPollInterval);
        _poller.StatusChanged += status =>
        {
            PostUi(RefreshPresentationState);
            PostUi(() => UpdateMachineStatusDot(null));   // 本机目标时头部点跟随 API 健康
            if (status == ApiHealth.Healthy && !_coreSettingsLoaded)
            {
                PostUiAsync(() => LoadCoreSettingsSnapshotAsync());
            }

            // 内核就绪信号消费（源：coreBootstrapCompleted→applyRestore，复用「就绪即拉」先例）：
            // 挂起意图未消费时走既有恢复链开系统代理（含切回本机补拉内核后的就绪；状态迁移才触发非轮询）
            if (status == ApiHealth.Healthy)
            {
                PostUiAsync(() => ConsumeLaunchRestoreOnCoreReadyAsync());
            }

            // API 转健康即刷规则页（源：就绪即拉）：启动后首轮数据不再等 20s 定时器第二跳
            // ——定时器首跳 3s 常早于内核就绪而静默失败，用户要盯 20 秒空页；
            // 刷新内部自判可见性，规则页不在前台时零开销
            if (status == ApiHealth.Healthy && _rulesBoard is not null)
            {
                PostUiAsync(() => RefreshRulesAsync(useProvidersRefresh: false));
            }
        };
        _poller.VersionChanged += _ => PostUi(() =>
        {
            RefreshPresentationState();
            RefreshTunMipsSupport();   // 内核版本就绪后刷新 mips 门槛（源：isMipsStackSupported）
        });
        _poller.ErrorLogged += message => PostUi(() => _mainWindow?.AppendLog($"[api] {message}"));
        _poller.Start();
    }

    // ---- 系统代理（源：AppViewModel+SystemProxy.swift 的意图/守护语义） ----

    private void SetupSystemProxy()
    {
        var controller = new WindowsSystemProxyController();
        _systemProxy = new SystemProxyService(controller);
        _systemProxy.Logged += message => PostUi(() => _mainWindow?.AppendLog(message));
        _systemProxy.EnabledChanged += enabled => PostUi(() =>
        {
            _tray?.SetSystemProxyChecked(enabled);
            _systemProxySection?.SetEnabled(enabled);   // 网络页开关镜像
        });

        _proxyWatcher = new RegistryWatcher(
            WindowsSystemProxyController.InternetSettingsRegistryPath,
            () => PostUi(() => _systemProxy?.NotifyRegistryChanged()))
        {
            Logged = message => PostUi(() => _mainWindow?.AppendLog(message)),
        };
        _proxyWatcher.Start();

        // 网络页系统代理区块（开关 + 绕过列表）
        SetupNetworkPage();

        // 初始观测同步（外部工具可能已开/关代理）
        SystemProxySnapshot snapshot = _systemProxy.RefreshState();
        _tray?.SetSystemProxyChecked(snapshot.Enabled);
        _systemProxySection?.SetEnabled(snapshot.Enabled);

        // 既有退出记忆恢复链（源：startup repair 语义）：开关关时保持启动即发零变化；
        // 开关开时收编为就绪后消费（求值已在 OnStartup 前段完成，就绪信号触发
        // ConsumeLaunchRestoreOnCoreReadyAsync）——启动路径不直设系统代理（护栏：内核未就绪不设置）
        AppSettings saved = _settingsStore.Load();
        if (saved.SystemProxyEnabled && !saved.AutoEnableSystemProxyOnLaunch)
        {
           RunFireAndForget(() => EnableSystemProxyFromCoreConfigAsync(reason: "startup restore"), "EnableSystemProxyFromCoreConfigAsync");
        }
    }

    /// <summary>
    /// 启动求值（源：evaluateSystemProxyLaunchRestore——开关快照×退出记忆，启动早期只挂起意图不直设）：
    /// 必须先于 StartCoreAtStartupAsync（其无内核/无配置同步早退路径的失败记账要看挂起来源，对齐 Mac
    /// startupRefreshTask 求值先于 attemptAutoStart 的时序）；消费由就绪信号（API 转健康）触发走既有
    /// 恢复链；来源含启动开关才记「等待内核就绪」info 日志（排队到启动同步块后——SetupLogsPage 装配
    /// 在 OnStartup 序后段，直发会被丢弃）。
    /// </summary>
    private void EvaluateLaunchRestoreAtStartup()
    {
        AppSettings saved = _settingsStore.Load();
        foreach (SystemProxyLaunchRestoreAction action in _launchRestore.EvaluateAtLaunch(
                     saved.AutoEnableSystemProxyOnLaunch, saved.SystemProxyEnabled))
        {
            if (action == SystemProxyLaunchRestoreAction.LogArmed)
            {
                PostUi(() => _mainWindow?.AppendLog(L("log.system_proxy.auto_enable_armed")));
            }
        }
    }

    /// <summary>
    /// 就绪信号消费（源：restoreCoreFeaturesAfterStartupIfNeeded 的 isRuntimeRunning guard + 机器
    /// coreBootstrapCompleted→applyRestore）：API 转健康=内核就绪；远程目标挂起不设置（退出即消失）。
    /// 设置成功即消费清账；失败仅由既有链记日志，不自愈（状态机事件驱动重放，无紧轮询循环）。
    /// </summary>
    private async Task ConsumeLaunchRestoreOnCoreReadyAsync()
    {
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        if (!_launchRestore.NoteCoreBootstrapCompleted().Contains(SystemProxyLaunchRestoreAction.ApplyRestore))
        {
            return;
        }

        if (await EnableSystemProxyFromCoreConfigAsync(reason: "startup restore"))
        {
            _launchRestore.RestoreConsumed();
        }
    }

    /// <summary>内核启动失败记账（源：noteSystemProxyLaunchRestoreCoreFailure——归并 Mac reportCoreStartFailure 触点）：
    /// 仅挂起来源含启动开关且未记过时记一条「请手动开启」warning（幂等一次；无内核/无配置等同步早退路径
    /// 早于日志页装配，日志一律排队到启动同步块后补记）。</summary>
    private void NoteLaunchRestoreCoreFailure()
    {
        if (_launchRestore.NoteCoreStartFailed().Contains(SystemProxyLaunchRestoreAction.LogSkipped))
        {
            PostUi(() => _mainWindow?.AppendLog(L("log.system_proxy.auto_enable_skipped")));
        }
    }

    /// <summary>内核意外退出记账（源：noteSystemProxyLaunchRestoreCoreTermination；与启动失败共用幂等位）。</summary>
    private void NoteLaunchRestoreCoreTermination()
    {
        if (_launchRestore.NoteCoreTerminatedUnexpectedly().Contains(SystemProxyLaunchRestoreAction.LogSkipped))
        {
            PostUi(() => _mainWindow?.AppendLog(L("log.system_proxy.auto_enable_skipped")));
        }
    }

    /// <summary>网络页系统代理区块：开关上抛 + 绕过列表持久化与重写（源：saveSystemProxyExceptions）。</summary>
    private void SetupNetworkPage()
    {
        _systemProxySection = new SystemProxySectionViewModel(SaveSystemProxyBypassListAsync);
        _systemProxySection.LoadExceptions(_settingsStore.Load().SystemProxyBypassList);
        _systemProxySection.ToggleRequested += enable =>
        {
            if (enable)
            {
               RunFireAndForget(() => EnableSystemProxyFromCoreConfigAsync(reason: "user toggle"), "EnableSystemProxyFromCoreConfigAsync");
            }
            else
            {
                _systemProxy?.Disable();
                _settingsStore.Save(_settingsStore.Load() with { SystemProxyEnabled = false });
            }
        };
        _mainWindow!.SetSystemProxySection(_systemProxySection);
        SetupCorpProxy();
    }

    /// <summary>保存绕过列表：持久化到设置；系统代理开着时用新列表重写（源：setExceptionsList 语义）。</summary>
    private async Task SaveSystemProxyBypassListAsync()
    {
        IReadOnlyList<string> bypass = _systemProxySection?.NormalizedExceptions()
            ?? SystemProxySectionViewModel.DefaultBypassList.ToList();

        AppSettings saved = _settingsStore.Load();
        _settingsStore.Save(saved with { SystemProxyBypassList = bypass });

        if (_systemProxy?.ExpectedTarget is { } expected)
        {
            try
            {
                _systemProxy.Enable(new SystemProxyTarget(expected.Host, expected.Port, bypass));
                _mainWindow?.AppendLog(L("log.system_proxy.bypass_saved_rewrite", bypass.Count));
            }
            catch (Exception error)
            {
                _mainWindow?.AppendLog(L("log.system_proxy.bypass_rewrite_failed", error.Message));
            }
        }
        else
        {
            _mainWindow?.AppendLog(L("log.system_proxy.bypass_saved", bypass.Count));
        }

        await Task.CompletedTask;
    }

    private void OnSystemProxyToggled(bool enable)
    {
        if (enable)
        {
           RunFireAndForget(() => EnableSystemProxyFromCoreConfigAsync(reason: "user toggle"), "EnableSystemProxyFromCoreConfigAsync");
        }
        else
        {
            _systemProxy?.Disable();
            _settingsStore.Save(_settingsStore.Load() with { SystemProxyEnabled = false });
        }
    }

    /// <summary>开启系统代理：从 GET /configs 取混合端口后写入期望目标；返回是否设置成功（消费方记账用）。</summary>
    private async Task<bool> EnableSystemProxyFromCoreConfigAsync(string reason)
    {
        try
        {
            ConfigSnapshot config = await _apiClient!.RequestAsync<ConfigSnapshot>(MihomoEndpoint.GetConfigs());
            int mixedPort = config.MixedPort ?? 0;
            if (mixedPort <= 0)
            {
                _mainWindow?.AppendLog(L("log.system_proxy.no_mixed_port", reason));
                PostUi(() =>
                {
                    _tray?.SetSystemProxyChecked(false);
                });
                _settingsStore.Save(_settingsStore.Load() with { SystemProxyEnabled = false });
                return false;
            }

            // 绕过列表优先用持久化值（源：saveSystemProxyExceptions 后的启用链路）
            IReadOnlyList<string> bypass =
                _settingsStore.Load().SystemProxyBypassList ?? SystemProxyDefaults.DefaultBypassList;
            // 远程目标时系统代理指向远程内核（源：resolveSystemProxyTargetFromRuntimeConfig 的 controllerHost）
            string proxyHost = _remoteStore?.ActiveMachine is { } machine ? machine.Host : "127.0.0.1";
            _systemProxy?.Enable(new SystemProxyTarget(proxyHost, mixedPort, bypass));
            _settingsStore.Save(_settingsStore.Load() with { SystemProxyEnabled = true });
            _tray?.ShowTransientMessage(L("log.system_proxy.enabled", proxyHost, mixedPort));
            return true;
        }
        catch (Exception error)
        {
            _mainWindow?.AppendLog($"[system proxy] {reason}: {error.Message}");
            return false;
        }
    }

    // ---- 代理页（M2-4：信息架构源 ProxyTabView 的分组卡） ----

    private void SetupProxyPage()
    {
        _proxyBoard = new ProxyBoardService(_apiClient!);
        _proxyPage = new ProxyPageViewModel(
            _proxyBoard,
            message => PostUi(() => _mainWindow?.AppendLog(message)),
            () => _processManager?.IsRunning == true);
        _proxyPage.ModeChanged += mode =>
        {
            _tray?.SetModeChecked(mode);   // 托盘子菜单勾选同步（抑制回环）
           RunFireAndForget(() => PatchModeAsync(mode), "PatchModeAsync");
        };
        _mainWindow!.DataContext = _proxyPage;

        // Provider 区（M5-5：源 proxyProvidersSection——更新全部/单刷/healthcheck）
        _proxyProviders = new ProxyProvidersSectionViewModel();
        _proxyProviders.UpdateAllRequested += () => RunFireAndForget(() => UpdateAllProvidersAsync(), "UpdateAllProvidersAsync");
        _proxyProviders.UpdateProviderRequested += name => RunFireAndForget(() => UpdateProviderAsync(name), "UpdateProviderAsync");
        _proxyProviders.HealthcheckProviderRequested += name => RunFireAndForget(() => HealthcheckProviderAsync(name), "HealthcheckProviderAsync");
        _mainWindow.SetProxyProvidersSection(_proxyProviders);

        // 一键测全部分组（M5-6：源 refreshAllGroupLatencies——hidden 视开关、并发组测速）
        _proxyPage.TestAllGroupsRequested += () => RunFireAndForget(() => TestAllGroupsAsync(), "TestAllGroupsAsync");

        // traffic WS 流（M1 的 StreamCoordinator：重连去抖复用）
        _streams = new StreamCoordinator
        {
            ShouldReconnect = () => _processManager?.IsRunning == true,
            OnDisconnect = (key, message) =>
                PostUi(() => _mainWindow?.AppendLog(L("log.stream.disconnected", key, message))),
        };
        StartTrafficStream();

        // 代理 tab 前台时的分组刷新（源：medium 频率 4s 随 tab 激活）
        _proxyRefreshTimer = new System.Threading.Timer(
            _ => PostUiAsync(() => RefreshProxyBoardAsync()),
            null,
            TimeSpan.FromSeconds(2),
            TimeSpan.FromSeconds(4));
    }

    private void StartTrafficStream()
    {
        _streams!.Start(
            "traffic",
            () => _apiClient!.CreateWebSocketConnection(MihomoEndpoint.Traffic()),
            async payload =>
            {
                try
                {
                    TrafficSnapshot? snapshot = JsonSerializer.Deserialize<TrafficSnapshot>(
                        payload.Span, JsonSharedOptions.Json);
                    if (snapshot != null)
                    {
                        await Dispatcher.BeginInvoke(() =>
                        {
                            _proxyPage?.UpdateTraffic(
                                snapshot.Up, snapshot.Down, snapshot.UpTotal, snapshot.DownTotal);
                            _trayTraffic = _proxyPage?.TrafficSummary ?? string.Empty;
                            UpdateTrayToolTip();
                            _mainWindow?.SetStatusRate(_proxyPage?.StatusRateText ?? "—");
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
                    PostUi(() => _mainWindow?.AppendLog(L("log.traffic.handle_failed", error.Message)));
                }
            });
    }

    private async Task RefreshProxyBoardAsync()
    {
        if (_mainWindow is not { IsVisible: true, IsProxyTabSelected: true }
            || _processManager?.IsRunning != true)
        {
            return;
        }

        try
        {
            ProxyBoard board = await _proxyBoard!.RefreshAsync();
            _proxyPage?.ApplyBoard(board);
            _proxyProviders?.ApplyProviders(board.Providers);
            _lastProxyRefreshError = null;   // 成功即清除指纹，下次失败可再记录
        }
        catch (Exception error)
        {
            // 连续失败按指纹去重记录（避免每 4 秒刷屏）
            string fingerprint = error.GetType().FullName + ":" + error.Message;
            if (_lastProxyRefreshError != fingerprint)
            {
                _lastProxyRefreshError = fingerprint;
                _mainWindow?.AppendLog(L("log.proxy.board_refresh_failed", error.Message));
            }
        }
    }

    // ---- 远程机器（M5-2：源 RemoteMachineStore/RemoteMachineManagerView/
    //      AppViewModel+RemoteMachine.swift——切换前连通验证、状态清空、只读联动） ----

    /// <summary>当前控制器地址与密钥（远程目标用机器值；本机用默认 127.0.0.1:9090 + 生效配置的 secret）。</summary>
    private (string Controller, string? Secret) ResolveActiveController() =>
        _remoteStore?.ActiveMachine is { } machine
            ? (machine.ControllerAddress, machine.Secret)
            : (DefaultController, LocalConfigSecret());

    /// <summary>
    /// 本机控制器密钥：读生效配置顶层 secret（源：macOS parseYAMLScalarValue(forKey:"secret")）。
    /// 不读则带 secret 的配置全部 401、「API 未就绪」（真机实测 BOSS 生产配置即带 secret）；无 secret 返回 null。
    /// </summary>
    private string? LocalConfigSecret()
    {
        try
        {
            string? path = _subscriptions?.GetSelectedConfigPath();
            return path is not null && File.Exists(path)
                ? ClashBarX.Core.Mihomo.ConfigSecretReader.TryRead(File.ReadAllText(path))
                : null;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            return null;   // 读不到按无 secret 处理，启动链路不因鉴权预读失败而断
        }
    }

    /// <summary>重建头部目标下拉并选中当前目标（不回环触发切换）。</summary>
    private void RefreshMachineSelector()
    {
        if (_remoteStore == null || _mainWindow == null)
        {
            return;
        }

        string localLabel = L("machine.local_label", DefaultController);
        _mainWindow.SetMachineTargets(
            localLabel,
            _remoteStore.Machines.Select(machine => (machine.Id, machine.Name)).ToList(),
            _remoteStore.ActiveMachineId);
        UpdateMachineStatusDot(null);
    }

    /// <summary>头部状态点（当前目标的连通态；本机跟随 API 健康，远程跟随机器探测）。</summary>
    private void UpdateMachineStatusDot(Guid? _)
    {
        if (_mainWindow == null || _remoteStore == null)
        {
            return;
        }

        if (_remoteStore.ActiveMachine is { } machine)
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

    /// <summary>远程目标的只读联动（订阅/守护/覆写/内核动作禁用 + 提示条）。</summary>
    private void ApplyRemoteReadonlyState()
    {
        bool isRemote = _remoteStore?.IsRemoteTarget == true;
        _mainWindow?.SetRemoteReadonly(isRemote);
        _tray?.SetRemoteDisabled(isRemote);   // 定稿：远程目标下托盘内核操作组整组置灰
        if (_settingsPage is not null)
        {
            _settingsPage.IsRemoteTarget = isRemote;   // 设置页「启动自动开启系统代理」行的「(本地)」标注
        }
        if (_mergeEditor is not null)
        {
            _mergeEditor.IsRemote = isRemote;   // 远程目标下覆写保存禁用（源：isRemoteTarget guard）
        }
    }

    /// <summary>
    /// 切换机器目标（源：switchToMachineTarget——远程先连通验证，失败不切换；
    /// 成功后停流清数据、API 跟随新目标、快照重拉；切回本机时补拉内核）。
    /// </summary>
    private async Task SwitchMachineTargetAsync(Guid? machineId)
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
                _mainWindow?.AppendLog(L(
                    "log.machine.unreachable",
                    machine.Name,
                    machine.DisplayAddress,
                    status.Reason ?? L("machine.tooltip.unknown")));
                PostUi(RefreshMachineSelector);   // 下拉回滚到当前目标
                return;
            }
        }

        _isSwitchingMachine = true;
        _mainWindow?.SetMachineSwitching(true);
        try
        {
            _remoteStore.SelectTarget(machineId);
            (string controller, string? secret) = ResolveActiveController();
            _apiClient?.UpdateCredentials(controller, secret);
            ClearPresentationForTargetSwitch();

            _coreSettingsLoaded = false;   // 新目标快照待拉（源：lastSyncedEditableSettings = nil）
            if (machine is null)
            {
                _mainWindow?.AppendLog(L("log.remote.switched_local"));
                if (_processManager?.IsRunning != true)
                {
                   RunFireAndForget(() => StartCoreAtStartupAsync(), "StartCoreAtStartupAsync");   // 本机内核未跑则补拉（源：local 分支的启动恢复）
                }
            }
            else
            {
                _mainWindow?.AppendLog(L("log.remote.switched_remote", machine.Name, machine.DisplayAddress));
            }

            PostUi(() =>
            {
                RefreshMachineSelector();
                ApplyRemoteReadonlyState();
                RefreshPresentationState();
            });
        }
        finally
        {
            _isSwitchingMachine = false;
            _mainWindow?.SetMachineSwitching(false);
        }
    }

    /// <summary>切换目标后清空各页数据并重启流（源：cancelPolling + 各 store 清空 + 重连）。</summary>
    private void ClearPresentationForTargetSwitch()
    {
        if (_streams != null)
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

    /// <summary>打开机器管理窗（模态；源：RemoteMachineManagerView 面板）。</summary>
    private void OpenRemoteMachineManager()
    {
        if (_remoteStore == null)
        {
            return;
        }

        var window = new RemoteMachineManagerWindow(_remoteStore, () => DefaultController)
        {
            Owner = _mainWindow,
        };
        window.SwitchTargetRequested += machineId => RunFireAndForget(() => SwitchMachineTargetAsync(machineId), "SwitchMachineTargetAsync");
        window.MachineSaved += machine =>
        {
            // 新增或更新（编辑既有 id 时走 update；源：save 分支）
            if (_remoteStore!.Machines.Any(item => item.Id == machine.Id))
            {
                _remoteStore.UpdateMachine(machine);
                _mainWindow?.AppendLog(L("log.remote.machine_updated", machine.Name));
            }
            else
            {
                _remoteStore.AddMachine(machine);
                _mainWindow?.AppendLog(L("log.remote.machine_added", machine.Name));
            }
        };
        window.MachineDeleted += id =>
        {
            string? name = _remoteStore!.Machines.FirstOrDefault(item => item.Id == id)?.Name;
            _remoteStore.RemoveMachine(id);
            _mainWindow?.AppendLog(L("log.remote.machine_deleted", name ?? id.ToString()));
            PostUi(RefreshMachineSelector);
        };
        window.ShowDialog();
    }

    /// <summary>
    /// 打开控制器 WebUI（源：openControllerWebUI）：已配置 external-ui 时指向 {controller}/ui，
    /// 否则打开 metacubexd setup 引导页（带 controller 连接参数——「未配置的引导」对应物）。
    /// </summary>
    private void OpenControllerWebUI()
    {
        try
        {
            Process.Start(new ProcessStartInfo(_controllerUiUrl) { UseShellExecute = true });
        }
        catch (Exception error)
        {
            _mainWindow?.AppendLog(L("log.webui.open_failed", error.Message));
        }
    }

    /// <summary>external-ui 判定与入口地址刷新（源：applyExternalUIConfiguration + makeControllerUIURL）。</summary>
    private void ApplyControllerUiUrl(ConfigSnapshot snapshot)
    {
        (string controller, string? secret) = ResolveActiveController();
        bool configured = !string.IsNullOrWhiteSpace(snapshot.ExternalUiUrl);
        _controllerUiUrl = ControllerWebUiUrl.Build(
            controller, secret, configured, snapshot.ExternalUiName);
    }

    /// <summary>L10n 快捷取文案（日志与动态消息统一走 CoreL10n 字典）。</summary>
    private static string L(string key, params object?[] args) =>
        ClashBarX.Core.L10n.CoreL10n.T(key, args);

    // ---- 应用更新（M5-4：源 AppViewModel+Maintenance.swift 的 currentAppVersionText/
    //      refreshLatestAppRelease + MenuBarCommonViews footer） ----

    /// <summary>当前应用版本（源：currentAppVersionText——程序集产品版本，缺省 0.0.1）。</summary>
    private static string CurrentAppVersionText() =>
        typeof(App).Assembly.GetName().Version?.ToString(3) is { Length: > 0 } version ? version : "0.0.1";

    /// <summary>启动自动检查（源：refreshLatestAppRelease——失败记日志、同结果不刷）。</summary>
    private async Task CheckUpdateAtStartupAsync()
    {
        try
        {
            AppReleaseInfo? latest = await _releaseService!
                .FetchLatestWindowsReleaseAsync(CurrentAppVersionText())
                .ConfigureAwait(true);
            AppReleaseInfo? update = AppReleaseService.ResolveAvailableUpdate(latest, CurrentAppVersionText());
            PostUi(() =>
            {
                _settingsPage?.ApplyLatestRelease(latest);
                ApplyStatusStripRelease(update);   // 状态栏右下角版本项同源喂数（footerVersionInfo）
            });
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            // 源：f74e257——失败仅在未取消时记日志（无 UI 打断）
            PostUi(() => _mainWindow?.AppendLog(L("log.update_check.fetch_failed", error.Message)));
        }
    }

    /// <summary>状态栏版本项回填（源：footerVersionInfo——启动查与设置页手动查两路共喂）。</summary>
    private void ApplyStatusStripRelease(AppReleaseInfo? update)
    {
        _availableAppUpdate = update;
        _mainWindow?.SetStatusStripRelease(update);
    }

    /// <summary>打开发布页（设置页入口与状态栏版本项共用；失败记日志）。</summary>
    private void OpenReleasePageUrl(string url)
    {
        try
        {
            Process.Start(new ProcessStartInfo(url) { UseShellExecute = true });
        }
        catch (Exception error)
        {
            _mainWindow?.AppendLog(L("log.about.open_failed", error.Message));
        }
    }

    // ---- SSID 策略（M5-3：源 AppViewModel+SSIDStrategy.swift + SSIDMonitorService.swift。
    //      Windows 读 SSID 走 WLAN API（WlanSsidMonitor，P/Invoke 隔离在 App 层），
    //      无 macOS 的定位授权门槛；命中即热重载目标配置） ----

    private void SetupSsidStrategy()
    {
        AppSettings saved = _settingsStore.Load();
        _ssidMonitor = new WlanSsidMonitor();
        _ssidMonitor.SsidChanged += ssid =>
            PostUi(() => OnSsidChanged(ssid));

        _ssidStrategy = new SsidStrategySectionViewModel();
        _ssidStrategy.RestoreEnabled(saved.SsidStrategyEnabled);
        _ssidStrategy.ApplyBindings(LoadSsidStrategyRules());
        _ssidStrategy.EnabledToggled += enabled =>
        {
            // 源：handleSSIDStrategyEnabledStateChanged——开即监听并应用，关即停
            SaveCurrentSettings();
            if (enabled)
            {
                _ssidMonitor?.Start();
               RunFireAndForget(() => ApplySsidStrategyForCurrentSsidAsync(), "ApplySsidStrategyForCurrentSsidAsync");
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
            // 源：removeSSIDStrategyBinding
            IReadOnlyList<SsidStrategyRule> next = SsidStrategyRule.Remove(ssid, LoadSsidStrategyRules());
            SaveSsidStrategyRules(next);
            _mainWindow?.AppendLog(L("log.ssid.unbound", ssid));
           RunFireAndForget(() => ApplySsidStrategyForCurrentSsidAsync(), "ApplySsidStrategyForCurrentSsidAsync");
        };
        _mainWindow!.SetSsidStrategySection(_ssidStrategy);

        if (saved.SsidStrategyEnabled)
        {
            _ssidMonitor.Start();
        }
    }

    // ---- 服务连通性（IL28TN：源 ServiceCheckStore/ServiceCheckEngine/ServiceChecksSectionView）。
    //      纯观察不动作：任何结果零联动（不改代理、不触碰守护、不发通知）；探测启停挂主窗
    //      可见性（开窗即全量刷+60s 周期，关窗即停），与 IL28TK 静默进托盘衔接（--minimized
    //      启动不 Show，探测不触发）；持久化走既有 settings 存储（key 语义 service_checks.entries.v1） ----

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
            // 编辑态带原 id（VM 已保留原 isEnabled）；新 id 走添加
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
        _mainWindow!.SetServiceChecksSection(_serviceChecks);

        // 状态回填编组到 UI 线程（StatusChanged 可能从探测线程发出，对齐 RemoteMachineStore 口径）
        _serviceCheckStore.EntriesChanged += () =>
            PostUi(() => _serviceChecks?.ApplyEntries(_serviceCheckStore!.Entries));
        _serviceCheckStore.StatusChanged += id =>
            PostUi(() => _serviceChecks?.ApplyStatus(id, _serviceCheckStore!.StatusOf(id)));

        // 面板可见性（口径对齐日志页先例：最小化时 IsVisible 不变，联动 StateChanged——
        // 面板关闭即停的语义）
        _mainWindow.IsVisibleChanged += (_, _) => UpdateServiceChecksPanelPresented();
        _mainWindow.StateChanged += (_, _) => UpdateServiceChecksPanelPresented();
        // 启动即显示主窗时 Show 早于本订阅（OnStartup 序：270 行 Show 在前），可见性事件已
        // 错过——主动对齐一次，否则开窗状态丢失、探测不发起（幂等 guard 保证只生效一次）
        UpdateServiceChecksPanelPresented();
    }

    /// <summary>服务连通性探测启停挂钩（主窗显示=面板打开；隐藏/最小化=面板关闭）。</summary>
    private void UpdateServiceChecksPanelPresented() =>
        _serviceCheckStore?.SetPanelPresented(
            _mainWindow is { IsVisible: true, WindowState: not WindowState.Minimized });

    /// <summary>SSID 变化（源：handleSSIDMonitorSnapshot——回填显示并触发策略应用）。</summary>
    private void OnSsidChanged(string? ssid)
    {
        _ssidStrategy?.ApplyCurrentSsid(ssid);
        if (_ssidStrategy?.IsEnabled == true && _remoteStore?.IsRemoteTarget != true)
        {
           RunFireAndForget(() => ApplySsidStrategyForCurrentSsidAsync(), "ApplySsidStrategyForCurrentSsidAsync");
        }
    }

    /// <summary>绑定当前 SSID 到当前选中配置（源：toggleCurrentSSIDBinding——同绑定则解绑）。</summary>
    private void OnBindCurrentSsidRequested()
    {
        // 源：guard !isRemoteTarget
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
            _mainWindow?.AppendLog(L("log.ssid.ssid_unavailable"));
            return;
        }

        string? selectedConfig = _subscriptions?.GetSelectedFileName();
        if (string.IsNullOrWhiteSpace(selectedConfig))
        {
            _mainWindow?.AppendLog(L("log.ssid.no_selected_config"));
            return;
        }

        IReadOnlyList<SsidStrategyRule> rules = LoadSsidStrategyRules();
        if (rules.Any(rule => rule.Ssid == currentSsid && rule.ConfigFileName == selectedConfig))
        {
            // 源：重复绑定 → 解除（toggle 语义）
            IReadOnlyList<SsidStrategyRule> next = SsidStrategyRule.Remove(currentSsid, rules);
            SaveSsidStrategyRules(next);
            _mainWindow?.AppendLog(L("log.ssid.unbound", currentSsid));
            return;
        }

        IReadOnlyList<SsidStrategyRule> upserted = SsidStrategyRule.Upsert(currentSsid, selectedConfig, rules);
        SaveSsidStrategyRules(upserted);
        _mainWindow?.AppendLog(L("log.ssid.bound", currentSsid, selectedConfig));
       RunFireAndForget(() => ApplySsidStrategyForCurrentSsidAsync(), "ApplySsidStrategyForCurrentSsidAsync");
    }

    /// <summary>
    /// 命中应用（源：applySSIDStrategyForCurrentSSIDIfNeeded + resolveSSIDStrategyConfig）：
    /// noAction 清指纹；missingConfig 指纹告警；switchToConfig 热重载 + banner 对应物。
    /// </summary>
    private async Task ApplySsidStrategyForCurrentSsidAsync()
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
                _mainWindow?.AppendLog(L("log.ssid.switching", ssidDisplay, resolution.ConfigFileName));
                _subscriptions!.Select(resolution.ConfigFileName!);
                RefreshConfigList();
                await ApplySelectedConfigAsync();
                // 源：StatusItemBanner（wifi.circle.fill）的 Windows 对应物：tooltip 闪现
                _tray?.ShowTransientMessage(L("log.ssid.banner", ssidDisplay, resolution.ConfigFileName));
                break;
        }
    }

    private IReadOnlyList<SsidStrategyRule> LoadSsidStrategyRules()
    {
        try
        {
            string json = _settingsStore.Load().SsidStrategyRulesJson;
            if (string.IsNullOrWhiteSpace(json))
            {
                return Array.Empty<SsidStrategyRule>();
            }

            return SsidStrategyRule.Normalize(
                System.Text.Json.JsonSerializer.Deserialize<List<SsidStrategyRule>>(json) ?? new());
        }
        catch (System.Text.Json.JsonException)
        {
            return Array.Empty<SsidStrategyRule>();   // 损坏 JSON 按空规则处理
        }
    }

    private void SaveSsidStrategyRules(IReadOnlyList<SsidStrategyRule> rules)
    {
        string json = System.Text.Json.JsonSerializer.Serialize(rules);
        _settingsStore.Save(_settingsStore.Load() with { SsidStrategyRulesJson = json });
        _ssidStrategy?.ApplyBindings(rules);
    }

    /// <summary>指纹去重日志（源：logSSIDStrategyOnce）。</summary>
    private void LogSsidStrategyOnce(string level, string fingerprint, string message)
    {
        if (_ssidStrategyLastLogFingerprint == fingerprint)
        {
            return;
        }

        _ssidStrategyLastLogFingerprint = fingerprint;
        _mainWindow?.AppendLog(message);
        _ = level;   // 级别区分保留字段（当前只有 warning 路径使用）
    }

    // ---- TUN（M5-1：源 AppViewModel+Tun.swift + ProxyTabView 的 tunModeQuickToggleRow/tunStackMenu。
    //      权限语义：macOS 对 mihomo 二进制 setuid root；Windows 无 setuid，TUN 需内核进程持
    //      管理员令牌（内核由本应用拉起、令牌继承），故收敛为「应用以管理员身份运行」——
    //      未提权开启时经 UAC 重启引导，拒绝/失败如实反馈并回滚开关意图） ----

    private void SetupTunSection()
    {
        AppSettings saved = _settingsStore.Load();
        _tunControl = new TunControlService(_apiClient!);
        // 源：isTunToggleEnabled = (isRemoteTarget || isRuntimeRunning) && !isCoreActionProcessing && !isTunSyncing
        _tunSection = new TunSectionViewModel(
            () => _remoteStore?.IsRemoteTarget == true || _processManager?.IsRunning == true);
        // 启动初值来自持久化快照（源：overlay）；运行态待 API 就绪后校验（restore 链路）
        _tunSection.ApplySnapshot(saved.TunEnabled, saved.TunStack);
        _tunSection.ToggleRequested += enable => RunFireAndForget(() => OnTunToggleRequestedAsync(enable), "OnTunToggleRequestedAsync");
        _tunSection.StackSelected += stack => RunFireAndForget(() => OnTunStackSelectedAsync(stack), "OnTunStackSelectedAsync");
        _mainWindow!.SetTunSection(_tunSection);
        // 托盘 TUN 二级菜单随开关/stack 变化同步（勾选态 + 当前项 + mips 门槛）
        _tunSection.PropertyChanged += (_, _) => PostUi(SyncTrayTunState);
        SyncTrayTunState();
        RefreshTunMipsSupport();
    }

    /// <summary>托盘 TUN 二级菜单同步（勾选/单选/mips 门槛随内核版本）。</summary>
    private void SyncTrayTunState() =>
        _tray?.SetTunMenuState(
            _tunSection?.IsTunEnabled == true,
            _tunSection?.SelectedStack,
            TunControlService.IsMipsStackSupported(_poller?.Version));

    /// <summary>mips stack 门槛随内核版本刷新（源：isMipsStackSupported；版本未知时不支持）。</summary>
    private void RefreshTunMipsSupport()
    {
        _tunSection?.SetMipsSupport(TunControlService.IsMipsStackSupported(_poller?.Version));
        SyncTrayTunState();
    }

    /// <summary>开关请求（源：toggleTunMode——防重入、PATCH、GET 验证、状态回填与日志）。</summary>
    private async Task OnTunToggleRequestedAsync(bool enable)
    {
        if (_tunSection is not { IsTunSyncing: false })
        {
            return;
        }

        // 源：if enabled, !isRemoteTarget { ensureTunPermissions }（远程目标免本机提权）
        if (enable && _remoteStore?.IsRemoteTarget != true && !WindowsElevationService.IsCurrentProcessElevated())
        {
            await PromptElevationForTunAsync(enable: true, requestedStack: null);
            return;
        }

        await RunTunPatchAsync(enable, stack: null, reason: "user toggle");
    }

    /// <summary>stack 选择请求（源：selectTunStack——mips 门槛、开态判等防抖、PATCH+验证）。</summary>
    private async Task OnTunStackSelectedAsync(string stack)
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
            _mainWindow?.AppendLog(L("log.tun.mips_unsupported", detail));
            _tray?.ShowTransientMessage(detail);
            RollbackTunSelection();
            return;
        }

        // 源：isTunEnabled 且 stack 与当前一致（忽略大小写）时跳过
        if (_tunSection.IsTunEnabled
            && string.Equals(_tunSection.SelectedStack, stack, StringComparison.OrdinalIgnoreCase))
        {
            return;
        }

        if (_remoteStore?.IsRemoteTarget != true && !WindowsElevationService.IsCurrentProcessElevated())
        {
            await PromptElevationForTunAsync(enable: true, requestedStack: stack);
            return;
        }

        await RunTunPatchAsync(enable: true, stack, reason: "stack switch");
    }

    /// <summary>
    /// UAC 重启引导（Windows 特有；源对应物：ensureTunPermissions 的管理员授权）：
    /// 先落盘开关意图（新实例启动恢复链路自动开启 TUN），再拆内核与系统代理
    /// （避免新旧实例内核端口竞态），runas 提权启动新实例后退出。拒绝/失败回滚意图。
    /// </summary>
    private async Task PromptElevationForTunAsync(bool enable, string? requestedStack)
    {
        var choice = System.Windows.MessageBox.Show(
            _mainWindow,
            L("log.tun.elevation_prompt"),
            L("log.tun.elevation_prompt_title"),
            MessageBoxButton.YesNo,
            MessageBoxImage.Question);
        if (choice != MessageBoxResult.Yes)
        {
            _mainWindow?.AppendLog(L("log.tun.auth_cancelled"));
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
        _singleInstanceMutex?.Dispose();
        _singleInstanceMutex = null;

        if (!WindowsElevationService.TryRestartAsAdministrator(out string? failureMessage))
        {
            // 提权失败回滚开关与 stack 意图（评审 P1：TunStack 未回滚会静默改写偏好）
            _settingsStore.Save(_settingsStore.Load() with { TunEnabled = saved.TunEnabled, TunStack = saved.TunStack });
            _mainWindow?.AppendLog(L("log.tun.elevation_failed", failureMessage ?? L("log.tun.unknown_error")));
            RollbackTunSelection();
            return;
        }

        // 先拆内核与系统代理再退出（新实例拉内核时旧内核必然已死，规避 9090 端口竞态）
        if (_systemProxy?.ExpectedTarget != null)
        {
            _systemProxy.Disable();
        }

        _processManager?.StopImmediately();
        Shutdown();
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
                _mainWindow?.AppendLog(message);
            }
            else
            {
                // 源：runtime_state_mismatch → log error（不抛）
                _mainWindow?.AppendLog(L("log.tun.state_mismatch"));
            }
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            _mainWindow?.AppendLog(L("log.tun.toggle_failed", reason, error.Message));
            await RefreshTunFromRuntimeAsync().ConfigureAwait(true);
        }
        finally
        {
            _tunSection.SetSyncing(false);
            PostUi(RefreshPresentationState);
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
        AppSettings saved = _settingsStore.Load();
        if (!saved.TunEnabled)
        {
            return;
        }

        if (_remoteStore?.IsRemoteTarget != true && !WindowsElevationService.IsCurrentProcessElevated())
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

            _settingsStore.Save(_settingsStore.Load() with { TunEnabled = false });
            _tunSection?.ApplySnapshot(enabled: false, saved.TunStack);
            _mainWindow?.AppendLog(
                L("log.tun.needs_admin"));
            PostUi(RefreshPresentationState);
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
                _mainWindow?.AppendLog(L("log.tun.restored"));
                await TryAlignTunStackAsync().ConfigureAwait(true);
            }
            else
            {
                _mainWindow?.AppendLog(L("log.tun.restore_mismatch"));
                await RefreshTunFromRuntimeAsync().ConfigureAwait(true);
            }
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            _mainWindow?.AppendLog(L("log.tun.restore_failed", error.Message));
            await RefreshTunFromRuntimeAsync().ConfigureAwait(true);
        }

        PostUi(RefreshPresentationState);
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
                _mainWindow?.AppendLog(L("log.tun.aligned", state.Stack ?? string.Empty));
            }
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            _mainWindow?.AppendLog(L("log.tun.align_failed", error.Message));
        }
    }

    /// <summary>从运行态回读开关与 stack（源：refreshTunStatusFromRuntimeConfig；失败静默）。</summary>
    private async Task RefreshTunFromRuntimeAsync()
    {
        try
        {
            TunRuntimeState state = await _tunControl!.FetchRuntimeStateAsync().ConfigureAwait(true);
            await Dispatcher.BeginInvoke(() =>
            {
                _tunSection?.ApplySnapshot(state.Enabled, state.Stack);
                PersistTunState(state);
            });
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            _ = error;   // 回读失败静默（源：catch {}）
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
        PostUi(RefreshPresentationState);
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
            List<ProxyGroupViewModel> groups = _proxyPage.Groups.ToList();
            await Task.WhenAll(groups.Select(group => TestGroupAndApplyAsync(group.Name))).ConfigureAwait(true);
            _mainWindow?.AppendLog(L("log.proxy.test_all_done", groups.Count));
        }
        finally
        {
            _proxyPage.IsTestingAllGroupLatencies = false;
        }
    }

    private async Task TestGroupAndApplyAsync(string groupName)
    {
        try
        {
            IReadOnlyDictionary<string, int> results = await _proxyBoard!
                .TestGroupAsync(groupName)
                .ConfigureAwait(true);
            _proxyPage?.ApplyGroupTestResults(groupName, results);
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            _mainWindow?.AppendLog(L("log.proxy.group_test_failed", groupName, error.Message));
        }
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
            _mainWindow?.AppendLog(L("log.provider.update_all_done", updated.Count));
            ProxyBoard board = await _proxyBoard.RefreshAsync().ConfigureAwait(true);
            _proxyProviders.ApplyProviders(board.Providers);
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            _mainWindow?.AppendLog(L("log.provider.update_all_failed", error.Message));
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
            _mainWindow?.AppendLog(L("log.provider.updated", providerName));
            ProxyBoard board = await _proxyBoard.RefreshAsync().ConfigureAwait(true);
            _proxyProviders.ApplyProviderDetail(
                providerName, board.Providers.GetValueOrDefault(providerName));
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            _mainWindow?.AppendLog(L("log.provider.update_failed", providerName, error.Message));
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
            _mainWindow?.AppendLog(L("log.provider.healthcheck_submitted", providerName));
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            _mainWindow?.AppendLog(L("log.provider.healthcheck_failed", providerName, error.Message));
        }
    }

    // ---- 规则页（M4-1：信息架构源 RulesTabView/RulesViewModel；源数据流 refreshProvidersAndRules） ----

    private void SetupRulesPage()
    {
        _rulesBoard = new RulesBoardService(_apiClient!);
        _rulesPage = new RulesPageViewModel(
            () => RefreshRulesAsync(useProvidersRefresh: true),
            () => _processManager?.IsRunning == true);
        _mainWindow!.SetRulesPage(_rulesPage);

        // 规则 tab 激活时的低频轮询（源：refreshLowFrequency 的 rules 前台 20s 间隔）
        _rulesRefreshTimer = new System.Threading.Timer(
            _ => PostUiAsync(() => RefreshRulesAsync(useProvidersRefresh: false)),
            null,
            TimeSpan.FromSeconds(3),
            TimeSpan.FromSeconds(20));

        // tab 激活即刷（源：RulesTabView onAppear——切到规则页立即拉取，不等下一个 20s 周期；
        // 刷新内部自判「窗口可见 + 规则页选中 + 内核在跑」，其余 tab 上零开销）
        _mainWindow.TabSelectionChanged += (_, _) =>
            PostUiAsync(() => RefreshRulesAsync(useProvidersRefresh: false));

        SetupRuleOverride();
    }

    // ---- 规则覆写（M4-1b：源 RuleOverrideService/AppViewModel+RuleOverride.swift） ----

    private void SetupRuleOverride()
    {
        _ruleOverride = new RuleOverrideService(
            ClashBarXPaths.OverridesDirectory(), ClashBarXPaths.RuntimeConfigDirectory());
        _ruleOverridePage = new RuleOverrideViewModel(
            _ruleOverride,
            ApplyRuleOverridesAsync,
            () => _processManager?.IsRunning == true,
            message => PostUi(() => _mainWindow?.AppendLog(message)),
            OpenOverridesFolder)
        {
            // 初始化需要读文件，放在 UI 线程同步段（文件小，开销可忽略）
        };
        _ruleOverridePage.Restore(_settingsStore.Load().RuleOverrideEnabled);
        _ruleOverridePage.ReloadFromFilesystem();
        _ruleOverridePage.EnabledToggled += enabled =>
        {
            SaveCurrentSettings();
            if (enabled)
            {
                PostUiAsync(() => ApplyRuleOverridesAsync());
            }
        };
        _mainWindow!.SetRuleOverridePage(_ruleOverridePage);
    }

    /// <summary>打开覆写目录（不存在则先创建，源：openRuleOverridesFolder）。</summary>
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
            _mainWindow?.AppendLog(L("log.override.open_folder_failed", error.Message));
        }
    }

    // ---- 订阅合并管道（Issue #3：编辑窗装配与失败归因，源 AppViewModel+SubscriptionMerge） ----

    private void SetupSubscriptionMerge()
    {
        _mergeEditor = new SubscriptionMergeViewModel(
            _mergeService!,
            ConfigPathForName,
            () => _processManager?.IsRunning == true && _remoteStore?.IsRemoteTarget != true,
            ApplySelectedConfigAsync,
            message => PostUi(() => _mainWindow?.AppendLog(message)))
        {
            IsRemote = _remoteStore?.IsRemoteTarget == true,
        };
        // 覆写文件落盘后刷新订阅列表个性化徽标
        _mergeEditor.OverrideFileChanged += () => PostUi(RefreshConfigList);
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

    /// <summary>打开订阅个性化编辑窗（网络页订阅列表入口；源：openSubscriptionMergeEditor——
    /// 独立无模态窗口，沿用 AboutWindow 的每次实例化模式）。</summary>
    private void OpenSubscriptionMergeEditor(string configName)
    {
        if (_mergeEditor is not { } editor || !editor.OpenFor(configName))
        {
            return;
        }

        var window = new SubscriptionMergeEditorWindow(editor, _mainWindow!);
        // 用户关窗时同步清理编辑草稿（源：windowWillClose → closeSubscriptionMergeEditor）
        window.Closed += (_, _) => editor.Close();
        window.Show();
        window.Activate();
    }

    /// <summary>合并失败归因：状态行 + 错误日志（源：markSubscriptionMergeFailed）。</summary>
    private void MarkSubscriptionMergeFailed(string message) => PostUi(() =>
        _mergeEditor?.MarkFailed(message));

    /// <summary>
    /// 启动/手动启动/重启/热重载共用的配置组装链（源：prepareCoreLaunchConfig）：链首过订阅
    /// 合并管道（Issue #3）——模板订阅 + merge-overrides 覆写层生成 state/merged 产物；覆写启用且
    /// 内容非空时生成 runtime 配置（沿用原文件名）；末段统一过内网前置代理注入（Issue #2）：
    /// 启用时在覆写产物之上再生成 state/corp 注入版——所有调用方共用同一条组装链，任一生效路径
    /// 都不会漏注入。覆写生成失败抛错不回退（源语义：避免用户误以为覆写已生效）；注入失败降级
    /// 原配置不阻塞。
    /// 合并失败语义与 corp 的静默降级刻意不同（静默会让个性化「看似生效实则丢失」）：
    /// 内核在跑（热重载路径）抛错阻断——PUT 不发、内核保持旧运行态；冷启动降级裸模板并告警。
    /// </summary>
    private (string LaunchPath, string? WorkingDirectory) ResolveCoreLaunchConfig(string configPath)
    {
        string launchPath = configPath;
        string? workingDirectory = null;

        // 链首：订阅合并管道（源：applySubscriptionMergeToLaunch）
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
                    string configName = Path.GetFileName(configPath);
                    string runtimeName = Path.GetFileName(mergedPath);
                    PostUi(() =>
                    {
                        _mergeEditor?.MarkApplied(configName);
                        _mainWindow?.AppendLog(L("log.merge.applied", runtimeName));
                    });
                }
            }
            catch (Exception error) when (error is not OperationCanceledException)
            {
                MarkSubscriptionMergeFailed(error.Message);
                if (_processManager?.IsRunning == true)
                {
                    throw;   // 热重载路径：阻断（PUT 不发、内核保持旧运行态）
                }

                // 冷启动：降级裸模板 + 告警（launchPath 保持原配置，起比不起好）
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
                PostUi(() =>
                {
                    _ruleOverridePage?.MarkApplied(Path.GetFileName(configPath), counts);
                    _mainWindow?.AppendLog(L(
                        "log.override.runtime_generated",
                        Path.GetFileName(launchPath),
                        counts.Prepend,
                        counts.Append,
                        counts.RuleProviders));
                });
            }
        }

        (launchPath, workingDirectory) = ApplyCorpProxyToLaunch(launchPath, workingDirectory);
        (launchPath, workingDirectory) = ApplyTunPolicyToLaunch(launchPath, workingDirectory);
        // 注入版必须显式携带原配置目录作 -d：进程管理器对 null 会从（注入版）路径推导工作目录，
        // 内核 home 漂到 state/corp 后，按路径 PUT 重载会被 SAFE_PATHS 拒绝（真机 400 实证）、
        // provider 等相对路径资源也错位。未生成时保持 null 交由进程管理器按原路径推导。
        if (workingDirectory is null
            && !string.Equals(launchPath, configPath, StringComparison.OrdinalIgnoreCase))
        {
            workingDirectory = Path.GetDirectoryName(Path.GetFullPath(configPath));
        }

        return (launchPath, workingDirectory);
    }

    /// <summary>运行中应用覆写（源：applyRuleOverridesIfRunning——PUT /configs 推 payload 全文；远程禁用）。</summary>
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

            // 重载走完整组装链（覆写 → 前置代理注入，源：putSelectedConfig 经 prepareCoreLaunchConfig）：
            // 生成版（覆写 runtime 或 state/corp 注入版）不在内核 -d 之内，必须推 payload 全文
            (string launchPath, string? _) = ResolveCoreLaunchConfig(configPath);
            string payload = await File.ReadAllTextAsync(launchPath).ConfigureAwait(false);
            await _apiClient!.RequestNoResponseAsync(
                MihomoEndpoint.PutConfigs(force: false, path: launchPath, payload: payload))
                .ConfigureAwait(false);
            RuleOverrideCounts counts = content.Counts;
            await Dispatcher.BeginInvoke(() =>
            {
                _ruleOverridePage?.MarkApplied(Path.GetFileName(configPath), counts);
                _mainWindow?.AppendLog(L("log.override.applied_running", Path.GetFileName(launchPath)));
            });
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            await Dispatcher.BeginInvoke(() =>
            {
                _ruleOverridePage?.MarkFailed(error.Message);
                _mainWindow?.AppendLog(L("log.override.apply_failed", error.Message));
            });
        }
    }

    /// <summary>规则刷新防重入标记（防御纵深：钩子与定时器叠加触发时跳过重叠请求）。</summary>
    private int _rulesRefreshInFlight;

    private async Task RefreshRulesAsync(bool useProvidersRefresh)
    {
        if (_mainWindow is not { IsVisible: true, IsRulesTabSelected: true }
            || _processManager?.IsRunning != true)
        {
            return;
        }

        // 防重入：tab 激活即刷 / API 转健康即刷 / 20s 定时器三源叠加时只保留一次在途请求
        if (System.Threading.Interlocked.CompareExchange(ref _rulesRefreshInFlight, 1, 0) != 0)
        {
            return;
        }

        try
        {
            RulesBoard board = useProvidersRefresh
                ? await _rulesBoard!.RefreshProvidersAsync()
                : await _rulesBoard!.RefreshAsync();
            _rulesPage?.ApplyBoard(board);
            _lastRulesRefreshError = null;
        }
        catch (Exception error)
        {
            // 连续失败按指纹去重记录（照代理页面板刷新的模式）
            string fingerprint = error.GetType().FullName + ":" + error.Message;
            if (_lastRulesRefreshError != fingerprint)
            {
                _lastRulesRefreshError = fingerprint;
                _mainWindow?.AppendLog(L("log.rules.board_refresh_failed", error.Message));
            }
        }
        finally
        {
            System.Threading.Volatile.Write(ref _rulesRefreshInFlight, 0);
        }
    }

    // ---- 连接页（M3-1：信息架构源 ConnectionsTabView/ConnectionsViewModel） ----

    private void SetupConnectionsPage()
    {
        _connectionStatistics = new ConnectionStatisticsService();
        _connectionsPage = new ConnectionsPageViewModel(
            CloseConnectionAsync,
            CloseAllConnectionsAsync,
            message => PostUi(() => _mainWindow?.AppendLog(message)));
        _mainWindow!.SetConnectionsPage(_connectionsPage);

        // UI 可见性在 UI 线程上缓存成快照（WS 回调线程直接读 WPF 属性会抛跨线程异常）；
        // 统计视图态（VM 普通属性）同样纳入快照，避免 WS 线程与 UI 线程的帧间错配
        _mainWindow.TabSelectionChanged += (_, _) => RefreshConnectionsVisibility();
        _mainWindow.IsVisibleChanged += (_, _) => RefreshConnectionsVisibility();
        _mainWindow.StateChanged += (_, _) => RefreshConnectionsVisibility();
        _connectionsPage.PropertyChanged += (_, e) =>
        {
            if (e.PropertyName is nameof(ConnectionsPageViewModel.ShowsStatistics)
                or nameof(ConnectionsPageViewModel.StatisticsDimension))
            {
                RefreshConnectionsVisibility();
            }
        };
        RefreshConnectionsVisibility();
        StartConnectionsStream();
        StartMemoryStream();
    }

    /// <summary>memory WS 流（概览内存占用；源：Swift startMemoryStream）。</summary>
    private void StartMemoryStream()
    {
        _streams!.Start(
            "memory",
            () => _apiClient!.CreateWebSocketConnection(MihomoEndpoint.Memory()),
            async payload =>
            {
                try
                {
                    MemorySnapshot? snapshot = JsonSerializer.Deserialize<MemorySnapshot>(
                        payload.Span, JsonSharedOptions.Json);
                    if (snapshot != null)
                    {
                        await Dispatcher.BeginInvoke(() =>
                        {
                            _proxyPage?.UpdateMemory(snapshot.Inuse);
                            _mainWindow?.SetStatusMisc(_proxyPage?.StatusMiscText ?? string.Empty);
                        });
                    }
                }
                catch (JsonException)
                {
                    // 噪声 payload 丢弃
                }
            });
    }

    /// <summary>日志页内存上限档位（仅 UI 线程：窗口可见且非最小化才用 5000 档）。</summary>
    private void UpdateLogsPanelVisibility() =>
        _logsPage?.SetPanelVisible(
            _mainWindow is { IsVisible: true, WindowState: not WindowState.Minimized });

    /// <summary>连接页可见性与统计视图态快照（仅 UI 线程调用：tab 选中 + 窗口可见且非最小化）。</summary>
    private void RefreshConnectionsVisibility()
    {
        _connectionsUiVisible = _mainWindow
            is { IsVisible: true, WindowState: not WindowState.Minimized, IsConnectionsTabSelected: true };
        _connectionsShowsStatistics = _connectionsPage?.ShowsStatistics == true;
        _connectionsStatisticsDimension = _connectionsPage?.StatisticsDimension ?? TrafficStatisticsDimension.Node;
    }

    private void StartConnectionsStream()
    {
        _connectionsProcessMatchingEnabled = false;
        _streams!.Start(
            "connections",
            () => _apiClient!.CreateWebSocketConnection(MihomoEndpoint.Connections(intervalMilliseconds: 1000)),
            async payload =>
            {
                try
                {
                    // 首帧确认 controller 就绪后开启进程识别（应用维度统计前提；源：enableTrafficStatisticsProcessMatching）
                    if (!_connectionsProcessMatchingEnabled)
                    {
                        _connectionsProcessMatchingEnabled = true;
                        try
                        {
                            await _apiClient!.RequestNoResponseAsync(MihomoEndpoint.PatchConfigs(
                                new JsonObject { ["find-process-mode"] = "always" }));
                        }
                        catch (Exception error) when (error is not OperationCanceledException)
                        {
                            PostUi(() =>
                                _mainWindow?.AppendLog(L("log.connections.process_matching_failed", error.Message)));
                        }
                    }

                    // 可见性感知：列表仅在连接页可见且非统计视图时输出；统计视图喂当前维度
                    //（源：applyConnectionsUpdate 的 includeConnections/statisticsDimension 口径）。
                    // 窗口/tab/统计态全部读 UI 线程维护的快照
                    bool statisticsVisible = _connectionsUiVisible && _connectionsShowsStatistics;
                    bool connectionsVisible = _connectionsUiVisible && !_connectionsShowsStatistics;
                    ConnectionStatisticsUpdate update = _connectionStatistics!.Process(
                        payload,
                        includeConnections: connectionsVisible,
                        statisticsDimension: statisticsVisible ? _connectionsStatisticsDimension : null);
                    await Dispatcher.BeginInvoke(() =>
                    {
                        _connectionsPage?.IngestSnapshot(update);
                        _proxyPage?.UpdateConnectionsCount(update.TotalCount);   // 概览连接数
                        _mainWindow?.SetStatusMisc(_proxyPage?.StatusMiscText ?? string.Empty);
                    });
                }
                catch (JsonException)
                {
                    // 噪声/半包 payload 丢弃（normalize 已滤常见噪声）
                }
                catch (Exception error)
                {
                    // 解码侧意外异常编组到 UI 线程记录，避免在线程池直调 UI 控件后循环触发重连
                    PostUi(() => _mainWindow?.AppendLog(L("log.connections.handle_failed", error.Message)));
                }
            });
    }

    private Task CloseConnectionAsync(string connectionId) =>
        _apiClient!.RequestNoResponseAsync(MihomoEndpoint.CloseConnection(connectionId));

    private Task CloseAllConnectionsAsync() =>
        _apiClient!.RequestNoResponseAsync(MihomoEndpoint.CloseAllConnections());

    // ---- 日志页（M3-2：信息架构源 LogsTabView/LogsViewModel + Logging 管线） ----

    private void SetupLogsPage()
    {
        _logsPage = new LogsPageViewModel();
        _logsPage.LogLevelChanged += level =>
        {
            _settingsPage?.CoreSettings.SyncLogLevel(level);   // 设置页同步显示（不重复 PATCH）
           RunFireAndForget(() => PatchLogLevelAsync(level), "PatchLogLevelAsync");
        };
        _mainWindow!.SetLogsPage(_logsPage);

        // mihomo 日志 150ms 批量刷（源：mihomoLogFlushIntervalNanoseconds = 150ms）
        _mihomoLogFlushTimer = new DispatcherTimer { Interval = LogsPageViewModel.MihomoLogFlushInterval };
        _mihomoLogFlushTimer.Tick += (_, _) => _logsPage.FlushPendingMihomoLogs();
        _mihomoLogFlushTimer.Start();

        // 面板可见性：隐藏或最小化时收紧内存上限到 20（源：hiddenPanelMaxInMemoryLogEntries；
        // 最小化时 IsVisible 不变，需联动 StateChanged——对齐 Swift 面板关闭即停的语义）
        _mainWindow.IsVisibleChanged += (_, _) => UpdateLogsPanelVisibility();
        _mainWindow.StateChanged += (_, _) => UpdateLogsPanelVisibility();
        UpdateLogsPanelVisibility();

        StartLogsStream();
    }

    private void StartLogsStream()
    {
        _streams!.Start(
            "logs",
            () => _apiClient!.CreateWebSocketConnection(MihomoEndpoint.Logs(level: null)),
            async payload =>
            {
                try
                {
                    if (MihomoLogDecoder.TryDecode(payload.Span, out string level, out string message))
                    {
                        // 守护开启时统计「TCP 走代理的拨号失败」（源：noteProxyGuardKernelDialError——
                        // 日志流常开是即时触发源；守护关闭时入口直接返回，行为与现状一致）
                        _proxyGuard?.NoteKernelLogLine(level, message);
                        await Dispatcher.BeginInvoke(() => _logsPage?.QueueMihomoLog(level, message));
                    }
                }
                catch (Exception error)
                {
                    // 解码侧意外异常编组到 UI 线程记录，避免在线程池直调 UI 后循环触发重连
                    PostUi(() => _mainWindow?.AppendLog(L("log.logs.handle_failed", error.Message)));
                }
            });
    }

    // ---- 代理守护（M3-3：源 AppViewModel+ProxyGuard.swift；CLI 触发的进程间通知
    //      选型为命名 EventWaitHandle——对齐 macOS 的 DistributedNotificationCenter，
    //      语义为「通知运行中实例立即探测；无实例时随应用启动触发」） ----

    /// <summary>守护触发的跨进程命名事件名（对应 macOS 的 com.clashbarx.proxyguard.trigger）。</summary>
    private const string GuardTriggerEventName = "ClashBarX.ProxyGuard.Trigger";

    /// <summary>卸载器通知退出的 CLI 参数与命名事件（源：UninstallRun 的 --exit）。</summary>
    private const string ExitArgument = "--exit";

    /// <summary>防双开互斥体名（Global\ 跨会话：提权实例与普通实例同样互斥，UAC 换位不双开）。</summary>
    private const string SingleInstanceMutexName = @"Global\ClashBarX.SingleInstance";

    /// <summary>已有实例激活事件名（二次启动 Set → 首实例带前显示主窗）。</summary>
    private const string ActivateEventName = "ClashBarX.ActivateInstance";

    /// <summary>开机自启命令携带的静默启动参数：只进托盘不弹主窗（源：LaunchAtLoginService 的 Run 键命令）。</summary>
    private const string MinimizedArgument = "--minimized";

    /// <summary>本次启动是否静默（--minimized / 自启）：主窗延迟到托盘打开。</summary>
    private bool _startMinimized;
    private const string ExitEventName = "ClashBarX.Exit";

    private void SetupProxyGuard()
    {
        AppSettings settings = _settingsStore.Load();
        _guardIntervalSeconds = Math.Max(ProxyGuardService.MinimumIntervalSeconds, settings.ProxyGuardIntervalSeconds);

        _proxyGuard = new ProxyGuardService(
            _apiClient!,
            ProbeViaCoreProxyAsync,
            () => _guardIntervalSeconds,
            // 源：guard isRuntimeRunning, !isRemoteTarget（远程目标不做本机守护探测）
            canProbe: () => _processManager?.IsRunning == true
                && _remoteStore?.IsRemoteTarget != true
                && _poller?.Status == ApiHealth.Healthy);
        // Logged 与 ProbeCompleted 来自后台线程，统一编组到 UI
        _proxyGuard.Logged += (level, message) =>
            PostUi(() => _mainWindow?.AppendLog($"[guard] {message}"));
        _proxyGuard.ProbeCompleted += state =>
            PostUi(() => _guardSettings?.ApplyProbeState(state));
        // 恢复结果托盘通知（源：ProxyGuardNotifier——H.NotifyIcon 无气泡 API，沿用 tooltip 闪现
        // 通道，挂机回来可见；守护关闭时事件不来，行为与现状一致）
        _proxyGuard.RecoveryCompleted += notice => PostUi(
            new Action(() => ShowGuardRecoveryNotification(notice)));

        _guardSettings = new ProxyGuardSettingsViewModel(CheckGuardNowAsync, () => _processManager?.IsRunning == true);
        _guardSettings.Restore(settings.ProxyGuardEnabled, _guardIntervalSeconds);
        _guardSettings.GuardToggled += OnGuardToggled;
        _guardSettings.IntervalChanged += seconds =>
        {
            _guardIntervalSeconds = seconds;
            SaveCurrentSettings();
        };
        _mainWindow!.SetGuardSettings(_guardSettings);

        if (settings.ProxyGuardEnabled)
        {
            // 仅按持久化开关启动（CLI 触发不越过用户开关——源：startProxyGuardIfNeeded 的
            // guard proxyGuardEnabled 语义）；开启态下 CLI 触发首启先探一次
            _proxyGuard.Start(probeImmediately: _cliProxyGuardTrigger);
        }

        StartGuardTriggerListener();
        StartExitListener();
    }

    /// <summary>
    /// 恢复结果托盘通知（源：proxyGuardDidRecover / 通知器的对等——沿用 tooltip 闪现通道）：
    /// 成功带中断分钟数与切换去向（无切换为链路自愈），重试用尽提示手动处理。
    /// </summary>
    private void ShowGuardRecoveryNotification(ProxyGuardRecoveryNotice notice)
    {
        string message = notice.Succeeded
            ? notice.SwitchTarget is { } target
                ? ClashBarX.Core.L10n.CoreL10n.T("guard.notify.recovered_switched", notice.OutageMinutes, target)
                : ClashBarX.Core.L10n.CoreL10n.T("guard.notify.recovered_plain", notice.OutageMinutes)
            : ClashBarX.Core.L10n.CoreL10n.T("guard.notify.exhausted", notice.RetryRounds);
        _tray?.ShowTransientMessage(message);
    }

    /// <summary>通知运行中的实例退出（--exit CLI；无实例时静默）。</summary>
    private static void TryNotifyExitToRunningInstance()
    {
        if (EventWaitHandle.TryOpenExisting(ExitEventName, out EventWaitHandle? existing))
        {
            try
            {
                existing.Set();
            }
            finally
            {
                existing.Dispose();
            }
        }
    }

    /// <summary>监听卸载器的退出通知事件。</summary>
    private void StartExitListener()
    {
        var exitEvent = new EventWaitHandle(false, EventResetMode.AutoReset, ExitEventName);
        _ = Task.Run(() =>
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

                PostUi(Shutdown);
            }
        });
    }

    /// <summary>
    /// 防双开锁获取：统一用 WaitOne(0) 落实所有权——新建互斥体（createdNew）初始无主，
    /// 不显式获取则后来者 WaitOne 白捡所有权、双双当首实例（首版冒烟实测踩过）；
    /// 活实例持有 → false；崩溃残留（abandoned）→ 异常抛出时所有权已落到本进程，按首实例处理。
    /// </summary>
    private bool TryAcquireSingleInstanceLock()
    {
        _singleInstanceMutex = new Mutex(initiallyOwned: false, SingleInstanceMutexName, out _);
        try
        {
            // 0 超时探测：新建无主 / 前实例正常退出释放 → true（获得所有权）；
            // 活实例持有 → false；前实例异常终止未释放 → 抛 abandoned
            return _singleInstanceMutex.WaitOne(TimeSpan.Zero);
        }
        catch (AbandonedMutexException)
        {
            // 崩溃残留：所有权已归本进程，当首实例启动
            return true;
        }
    }

    /// <summary>通知已有实例带前显示主窗（无实例时静默——事件为内核对象，实例退出即销毁）。</summary>
    private static void ActivateRunningInstance()
    {
        if (EventWaitHandle.TryOpenExisting(ActivateEventName, out EventWaitHandle? existing))
        {
            try
            {
                existing.Set();
            }
            finally
            {
                existing.Dispose();
            }
        }
    }

    /// <summary>监听二次启动的激活事件：唤出主窗（--minimized 托盘隐藏态同样适用，复用托盘「显示主窗」链路）。</summary>
    private void StartActivateInstanceListener()
    {
        var activateEvent = new EventWaitHandle(false, EventResetMode.AutoReset, ActivateEventName);
        _activateInstanceEvent = activateEvent;
        _ = Task.Run(() =>
        {
            while (true)
            {
                bool signaled;
                try
                {
                    signaled = activateEvent.WaitOne();
                }
                catch (ObjectDisposedException)
                {
                    return;
                }

                if (!signaled)
                {
                    return;
                }

                PostUi(() =>
                {
                    _mainWindow?.AppendLog(L("log.app.single_instance_activated"));
                    ShowMainWindow();
                });
            }
        });
    }

    /// <summary>探测：经内核混合端口对 204 URL 发 HEAD（源：probeConnectivity 的 127.0.0.1:{mixedPort} 口径）。</summary>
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
            return false;   // 探测失败视为不可用（源：非 2xx / 超时 / 错误均失败）
        }
    }

    private async Task CheckGuardNowAsync()
    {
        if (_proxyGuard is null)
        {
            return;
        }

        // 立即检查时守护可能未运行（开关关）：临时启动一次探测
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

    /// <summary>合并当前守护与覆写设置后落盘（系统代理开关等其他字段保持已存值）。</summary>
    private void SaveCurrentSettings()
    {
        AppSettings saved = _settingsStore.Load();
        _settingsStore.Save(saved with
        {
            ProxyGuardEnabled = _guardSettings?.IsGuardEnabled ?? saved.ProxyGuardEnabled,
            ProxyGuardIntervalSeconds = _guardIntervalSeconds,
            RuleOverrideEnabled = _ruleOverridePage?.IsEnabled ?? saved.RuleOverrideEnabled,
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
            TunEnabled = _tunSection?.IsTunEnabled ?? saved.TunEnabled,
            TunStack = string.IsNullOrWhiteSpace(_tunSection?.SelectedStack) ? saved.TunStack : _tunSection!.SelectedStack!,
            SsidStrategyEnabled = _ssidStrategy?.IsEnabled ?? saved.SsidStrategyEnabled,
            CorpProxyEnabled = _corpProxy?.IsEnabled ?? saved.CorpProxyEnabled,
            CorpProxyHost = _corpProxy?.Host ?? saved.CorpProxyHost,
            CorpProxyPort = _corpProxy?.Port ?? saved.CorpProxyPort,
            CorpProxyUsername = _corpProxy?.Username ?? saved.CorpProxyUsername,
            CorpProxyPassword = _corpProxy?.Password ?? saved.CorpProxyPassword,
        });
    }

    /// <summary>
    /// 通知运行中的其他实例立即探测（源：DistributedNotificationCenter 触发分支）。
    /// 返回是否成功通知到既有实例——事件为内核对象，实例退出即销毁，存在即视为活着。
    /// </summary>
    private bool TryTriggerRunningGuardInstance()
    {
        if (EventWaitHandle.TryOpenExisting(GuardTriggerEventName, out EventWaitHandle? existing))
        {
            try
            {
                return existing.Set();
            }
            finally
            {
                existing.Dispose();
            }
        }

        return false;
    }

    /// <summary>监听命名事件：CLI 或其他实例触发时立即探测。</summary>
    private void StartGuardTriggerListener()
    {
        _guardTriggerEvent = new EventWaitHandle(false, EventResetMode.AutoReset, GuardTriggerEventName);
        _ = Task.Run(async () =>
        {
            while (true)
            {
                bool signaled;
                try
                {
                    signaled = _guardTriggerEvent.WaitOne();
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
                    await guard.ProbeNowAsync().ConfigureAwait(false);
                }
            }
        });
    }

    // ---- 订阅管理（M2-3） ----

    /// <summary>模态反馈（源：runModalAlert 的 Windows 对应物；UI 线程调用）。</summary>
    private void ShowMessage(string title, string message, bool isError) => System.Windows.MessageBox.Show(
        _mainWindow,
        message,
        title,
        System.Windows.MessageBoxButton.OK,
        isError ? System.Windows.MessageBoxImage.Warning : System.Windows.MessageBoxImage.Information);

    private void RefreshConfigList()
    {
        if (_subscriptions == null || _mainWindow == null)
        {
            return;
        }

        IReadOnlyList<string> files = _subscriptions.ListConfigFiles();
        string? selected = _subscriptions.GetSelectedFileName();

        // 个性化徽标 = merge-overrides 覆写文件存在性（源：hasSubscriptionMergeOverride）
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

        _mainWindow.SetConfigFiles(files, selected, personalized);
    }

    /// <summary>内核是否已放置（no-core 策略：%APPDATA%\ClashBarX\core\mihomo.exe）。</summary>
    private bool IsCoreBinaryPresent() => _processManager?.IsBinaryPresent == true;

    private async void OnSubscriptionImportRequested(string urlText)
    {
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;   // 源：远程目标配置管理只读（UI 已禁用，此处兜底）
        }

        if (!Uri.TryCreate(urlText, UriKind.Absolute, out Uri? url))
        {
            string invalidUrl = L("log.subscription.invalid_url");
            _mainWindow?.AppendLog(invalidUrl);
            ShowMessage(L("guide.import_failed.title"), invalidUrl, isError: true);
            return;
        }

        // 首次导入（此前没有任何配置文件）给引导性反馈（源：app.config.remote_import.alert.success）
        int configCountBeforeImport = _subscriptions!.ListConfigFiles().Count;
        bool corePresent = IsCoreBinaryPresent();
        _mainWindow?.SetImportBusy(true);
        try
        {
            // UA 携带 clash.meta/当前内核版本（源：remoteSubscriptionUserAgent）
            string version = _poller?.Version is string current && current.Length > 0
                ? current
                : DefaultMihomoVersionForUserAgent;
            SubscriptionInfo info = await _subscriptions.AddAsync(url, $"clash.meta/{version}");

            _subscriptions.Select(info.FileName);
            _mainWindow?.AppendLog(L("log.subscription.imported", info.FileName));
            RefreshConfigList();
            if (FirstRunGuidePolicy.ShouldAnnounceImportSuccess(configCountBeforeImport, corePresent))
            {
                ShowMessage(
                    L("guide.import_success.title"),
                    L("guide.import_success.message", info.FileName),
                    isError: false);
            }

            await ApplySelectedConfigAsync();
        }
        catch (Exception error)
        {
            string message = L("log.subscription.import_failed", error.Message);
            _mainWindow?.AppendLog(message);
            ShowMessage(L("guide.import_failed.title"), message, isError: true);   // 失败原因只进日志页用户看不到
        }
        finally
        {
            _mainWindow?.SetImportBusy(false);
        }
    }

    /// <summary>导入本地配置文件（源：订阅「导入本地文件」——拷贝进 configs 目录并启用）。</summary>
    private async void OnLocalImportRequested(string sourcePath)
    {
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;   // 远程目标配置管理只读（UI 已禁用，此处兜底）
        }

        int configCountBeforeImport = _subscriptions?.ListConfigFiles().Count ?? 0;
        bool corePresent = IsCoreBinaryPresent();
        try
        {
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
            _mainWindow?.AppendLog(L("log.subscription.local_imported", fileName));
            RefreshConfigList();
            if (FirstRunGuidePolicy.ShouldAnnounceImportSuccess(configCountBeforeImport, corePresent))
            {
                ShowMessage(
                    L("guide.import_success.title"),
                    L("guide.import_success.message", fileName),
                    isError: false);
            }

            await ApplySelectedConfigAsync();
        }
        catch (Exception error)
        {
            string message = L("log.subscription.local_import_failed", error.Message);
            _mainWindow?.AppendLog(message);
            ShowMessage(L("guide.import_failed.title"), message, isError: true);
        }
    }

    private async void OnConfigActivateRequested(string fileName)
    {
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;   // 远程目标配置只读
        }

        try
        {
            _subscriptions!.Select(fileName);
            _mainWindow?.AppendLog(L("log.config.switched", fileName));
            RefreshConfigList();
            await ApplySelectedConfigAsync();
            // 热重载用旧凭据完成；新配置的 secret 可能不同，重载后刷新本机凭据
            (string controller, string? secret) = ResolveActiveController();
            _apiClient?.UpdateCredentials(controller, secret);
        }
        catch (Exception error)
        {
            _mainWindow?.AppendLog(L("log.config.switch_failed", error.Message));
        }
    }

    private void OnConfigRemoveRequested(string fileName)
    {
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;   // 远程目标配置只读
        }

        try
        {
            _subscriptions!.Remove(fileName);
            _mainWindow?.AppendLog(L("log.config.removed", fileName));
            RefreshConfigList();
            if (_subscriptions.GetSelectedConfigPath() == null)
            {
               RunFireAndForget(() => ApplySelectedConfigAsync(), "ApplySelectedConfigAsync");   // 删除的是当前配置 → 回默认配置热重载
            }
        }
        catch (Exception error)
        {
            _mainWindow?.AppendLog(L("log.config.remove_failed", error.Message));
        }
    }

    // ---- 订阅更新 / 复制代理命令 / 配置监控（M4-3d 功能核对补齐） ----

    /// <summary>更新单个远程订阅（源：订阅行刷新——重下载覆盖；选中配置则热重载）。</summary>
    private async void OnSubscriptionRefreshRequested(string fileName)
    {
        SubscriptionInfo? info = _subscriptions!.List().FirstOrDefault(item => item.FileName == fileName);
        if (info is null)
        {
            _mainWindow?.AppendLog(L("log.subscription.not_found", fileName));
            return;
        }

        await RefreshSubscriptionCoreAsync(info);
    }

    private async void OnSubscriptionRefreshAllRequested()
    {
        foreach (SubscriptionInfo info in _subscriptions!.List().ToList())
        {
            await RefreshSubscriptionCoreAsync(info);
        }
    }

    private async Task RefreshSubscriptionCoreAsync(SubscriptionInfo info)
    {
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;   // 远程目标订阅更新只读
        }

        try
        {
            string version = _poller?.Version is { Length: > 0 } current
                ? current
                : DefaultMihomoVersionForUserAgent;
            await _subscriptions!.AddAsync(new Uri(info.Url), $"clash.meta/{version}");
            _mainWindow?.AppendLog(L("log.subscription.updated", info.FileName));

            // 更新的是当前选中配置 → 热重载生效（源：更新后配置即时生效语义）
            if (_subscriptions.GetSelectedFileName() == info.FileName)
            {
                await ApplySelectedConfigAsync();
            }
        }
        catch (Exception error)
        {
            _mainWindow?.AppendLog(L("log.subscription.update_failed", info.FileName, error.Message));
        }
    }

    /// <summary>
    /// 复制终端代理命令（源：copyLocalProxyCommand）。shell 决定格式：
    /// bash=export（代理页按钮）、cmd=set、powershell=$env:（托盘二级菜单）。
    /// </summary>
    private async Task OnCopyProxyCommandRequestedAsync(string shell)
    {
        try
        {
            ConfigSnapshot config = await _apiClient!.RequestAsync<ConfigSnapshot>(MihomoEndpoint.GetConfigs());
            int mixedPort = config.MixedPort ?? 0;
            if (mixedPort <= 0)
            {
                _mainWindow?.AppendLog(L("log.proxy.no_mixed_port_for_command"));
                return;
            }

            string endpoint = $"http://127.0.0.1:{mixedPort}";
            string command = BuildProxyCommand(shell, endpoint);
            await Dispatcher.BeginInvoke(() =>
            {
                try
                {
                    Clipboard.SetText(command);
                    _tray?.ShowTransientMessage(L("log.tray.command_copied"));
                }
                catch (System.Runtime.InteropServices.COMException)
                {
                    // 剪贴板被占用时静默
                }
            });
            _mainWindow?.AppendLog(L("log.proxy.command_copied"));
        }
        catch (Exception error)
        {
            _mainWindow?.AppendLog(L("log.proxy.copy_failed", error.Message));
        }
    }

    /// <summary>按 shell 生成代理命令（bash=export / cmd=set / powershell=$env:）。</summary>
    private static string BuildProxyCommand(string shell, string endpoint) => shell switch
    {
        "cmd" => $"set http_proxy={endpoint} && set https_proxy={endpoint} && set all_proxy={endpoint}",
        "powershell" => $"$env:http_proxy=\"{endpoint}\"; $env:https_proxy=\"{endpoint}\"; $env:all_proxy=\"{endpoint}\"",
        _ => $"export http_proxy={endpoint} https_proxy={endpoint} all_proxy={endpoint}",
    };

    /// <summary>
    /// 配置目录监控（源：AppViewModel+ConfigMonitoring——目录变化 350ms 防抖后，
    /// 若涉及当前选中配置且内核在跑则热重载）。
    /// </summary>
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
        // 事件当信号、签名做判定（源：macOS 配置目录监视自愈的 Windows 同构）：原子保存的
        // 临时文件、rename 覆盖、先删后建等各形态事件路径不等于目标文件，按路径放行会漏检
        // （编辑器原子保存 = 写临时文件 + rename 覆盖，rename 事件未订阅时目标无任何事件），
        // 故订阅全部相关事件，事件只负责触发防抖，防抖到期后按选中配置签名判定。
        watcher.Changed += OnConfigEvent;
        watcher.Created += OnConfigEvent;
        watcher.Renamed += OnConfigEvent;
        watcher.Deleted += OnConfigEvent;
        watcher.Error += OnConfigWatcherError;
        _configWatcher = watcher;

        // 根目录手工 config.yaml 同样监控（NotifyFilter 补 FileName：rename 事件依赖该通知位）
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

    /// <summary>任何监视事件只负责触发防抖（不记路径、不做放行判定）。</summary>
    private void OnConfigEvent(object sender, FileSystemEventArgs e)
    {
        lock (_configDebounceGate)
        {
            _configDebounceTimer?.Dispose();
            _configDebounceTimer = new System.Threading.Timer(
                _ => PostUiAsync(() => ApplyPendingConfigChangeAsync()),
                null,
                TimeSpan.FromMilliseconds(350),
                Timeout.InfiniteTimeSpan);
        }
    }

    /// <summary>监视器异常（事件缓冲区溢出等）记日志；溢出漏掉的事件由后续事件重新触发判定自愈。</summary>
    private void OnConfigWatcherError(object sender, ErrorEventArgs e) =>
        PostUi(() =>
            _mainWindow?.AppendLog(L("log.config.watcher_error", e.GetException().Message)));

    private async Task ApplyPendingConfigChangeAsync()
    {
        // 源：AppViewModel+ConfigMonitoring 的 guard !isRemoteTarget
        if (_processManager?.IsRunning != true || _remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        // 签名判定：选中配置与基线比对（防抖窗口内保存可能已完成，也可能只完成一半——
        // 半截写入的中间签名被消费后，写完的最终签名会再次放行，最终收敛到完整内容）
        string selectedPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
        if (!_configReloadGate.TryConsumeChange(selectedPath))
        {
            return;
        }

        _mainWindow?.AppendLog(L("log.config.hot_reloaded", Path.GetFileName(selectedPath)));
        await ApplySelectedConfigAsync();
    }

    // ---- 首次使用引导（装内核 → 导订阅 → 启动；判定见 FirstRunGuidePolicy） ----

    /// <summary>无内核引导对话框是否已打开（防重入：启动/导入/托盘多条链路可能同时触发）。</summary>
    private bool _coreSetupGuideOpen;

    /// <summary>
    /// 无内核安装引导（源：presentInitialNoCoreSetupGuideIfNeeded + app.core.error.binary_not_found）：
    /// 手动触发每次都弹；启动触发仅首次（持久化标记，对齐 macOS 的 guide.shown）。须在 UI 线程调用。
    /// </summary>
    private void ShowCoreSetupGuide(CoreSetupGuideTrigger trigger)
    {
        if (_mainWindow == null || _coreSetupGuideOpen)
        {
            return;
        }

        AppSettings settings = _settingsStore.Load();
        if (!FirstRunGuidePolicy.ShouldShowCoreSetupGuide(trigger, settings.CoreSetupGuideShown))
        {
            return;
        }

        _coreSetupGuideOpen = true;
        try
        {
            new CoreSetupGuideWindow(ClashBarXPaths.CoreDirectory(), _mainWindow).ShowDialog();
        }
        finally
        {
            _coreSetupGuideOpen = false;
        }

        if (!settings.CoreSetupGuideShown)
        {
            // 弹过即记（无论用户是否去打开目录）：下次启动不再自动弹
            _settingsStore.Save(settings with { CoreSetupGuideShown = true });
        }
    }

    // ---- 关于对话框（应用菜单「关于 ClashBarX」的落点） ----

    /// <summary>关于对话框是否已打开（防重入：菜单可反复触发）。</summary>
    private bool _aboutDialogOpen;

    /// <summary>
    /// 弹出关于对话框：应用版本、内核版本（仅运行时显示，停止后不展示旧版本号）、生效配置、
    /// 数据目录与发布页入口。须在 UI 线程调用。
    /// </summary>
    private void ShowAboutDialog()
    {
        if (_mainWindow == null || _aboutDialogOpen)
        {
            return;
        }

        _aboutDialogOpen = true;
        try
        {
            AboutInfo info = AboutInfo.Create(
                CurrentAppVersionText(),
                _lastKnownCoreVersion,
                kernelRunning: _processManager?.IsRunning == true,
                _subscriptions?.GetSelectedFileName(),
                ClashBarXPaths.AppDataRoot(),
                ClashBarX.Core.L10n.CoreL10n.Language);
            new AboutWindow(info, _mainWindow).ShowDialog();
        }
        finally
        {
            _aboutDialogOpen = false;
        }
    }

    /// <summary>是否存在可启动的运行配置（选中配置或根目录手工 config.yaml）。</summary>
    private bool HasRunnableConfig() => FirstRunGuidePolicy.HasRunnableConfig(
        _subscriptions?.GetSelectedConfigPath(), ClashBarXPaths.DefaultConfigPath());

    /// <summary>
    /// 没有可启动的运行配置：提示先导入订阅，可一键前往网络页订阅区
    /// （源：log.start.no_config + reportCoreStartFailure 的启动失败告警）。
    /// </summary>
    private void ShowNoConfigPrompt()
    {
        _mainWindow?.AppendLog(L("log.start.no_config"));
        System.Windows.MessageBoxResult choice = System.Windows.MessageBox.Show(
            _mainWindow,
            L("guide.no_config.message"),
            L("guide.no_config.title"),
            System.Windows.MessageBoxButton.YesNo,
            System.Windows.MessageBoxImage.Information);
        if (choice == System.Windows.MessageBoxResult.Yes)
        {
            _mainWindow?.FocusSubscriptionUrlBox();
        }
    }

    // ---- 手动内核生命周期（源：MenuBarHeaderView 的启动/停止/重启动作） ----

    private async Task StartCoreManualAsync()
    {
        if (_processManager?.IsRunning == true)
        {
            _mainWindow?.AppendLog(L("log.core.already_running"));
            return;
        }

        // 首次使用引导链 ①：内核未安装 → 弹安装引导（此前只往日志页写一行，点「启动内核」毫无反馈）
        if (!IsCoreBinaryPresent())
        {
            _mainWindow?.AppendLog(L("log.core.binary_missing", ClashBarXPaths.CoreDirectory()));
            NoteLaunchRestoreCoreFailure();   // 源：reportCoreStartFailure 覆盖手动触发（开关开才记，幂等）
            ShowCoreSetupGuide(CoreSetupGuideTrigger.Manual);
            return;
        }

        // 首次使用引导链 ②：还没有可启动的配置（还没导入订阅）→ 引导去导入
        if (!HasRunnableConfig())
        {
            NoteLaunchRestoreCoreFailure();   // 同上：内核就绪无望，挂起意图记账
            ShowNoConfigPrompt();
            return;
        }

        string configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
        try
        {
            (string launchPath, string? workingDirectory) = ResolveCoreLaunchConfig(configPath);
            await _processManager!.StartAsync(launchPath, workingDirectory, DefaultController);
            _mainWindow?.AppendLog(L("log.core.started"));
            // 内核已按该配置内容启动：刷新监视基线（签名判定不再放行同一签名）
            _configReloadGate.UpdateBaseline(configPath);
        }
        catch (MihomoBinaryResolutionException)
        {
            _mainWindow?.AppendLog(L("log.core.binary_missing", ClashBarXPaths.CoreDirectory()));
            NoteLaunchRestoreCoreFailure();   // 同上：内核就绪无望，挂起意图记账
        }
        catch (Exception error)
        {
            _mainWindow?.AppendLog(L("log.core.start_failed", error.Message));
            NoteLaunchRestoreCoreFailure();   // 源：reportCoreStartFailure 覆盖手动触发（开关开才记，幂等）
        }
        finally
        {
            PostUi(RefreshPresentationState);
        }
    }

    private async Task StopCoreManualAsync()
    {
        if (_processManager?.IsRunning != true)
        {
            _mainWindow?.AppendLog(L("log.core.not_running"));
            return;
        }

        try
        {
            await _processManager.StopAsync();
            _mainWindow?.AppendLog(L("log.core.stopped"));
        }
        catch (Exception error)
        {
            _mainWindow?.AppendLog(L("log.core.stop_failed", error.Message));
        }
        finally
        {
            PostUi(RefreshPresentationState);
        }
    }

    private async Task RestartCoreManualAsync()
    {
        if (!IsCoreBinaryPresent())
        {
            _mainWindow?.AppendLog(L("log.core.restart_binary_missing", ClashBarXPaths.CoreDirectory()));
            ShowCoreSetupGuide(CoreSetupGuideTrigger.Manual);
            return;
        }

        if (!HasRunnableConfig())
        {
            ShowNoConfigPrompt();
            return;
        }

        string configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
        try
        {
            (string launchPath, string? workingDirectory) = ResolveCoreLaunchConfig(configPath);
            await _processManager!.RestartAsync(launchPath, workingDirectory, DefaultController);
            _mainWindow?.AppendLog(L("log.core.restarted"));
            // 内核已按该配置内容重启：刷新监视基线（签名判定不再放行同一签名）
            _configReloadGate.UpdateBaseline(configPath);
        }
        catch (MihomoBinaryResolutionException)
        {
            _mainWindow?.AppendLog(L("log.core.restart_binary_missing", ClashBarXPaths.CoreDirectory()));
        }
        catch (Exception error)
        {
            _mainWindow?.AppendLog(L("log.core.restart_failed", error.Message));
        }
        finally
        {
            PostUi(RefreshPresentationState);
        }
    }

    /// <summary>
    /// 应用订阅选中配置（或默认配置）：内核运行中优先 PUT /configs 热重载
    /// （源：submitCoreLaunchConfig——覆写时推 payload 全文、否则推 path；连接不断、
    /// 进程不重启）；未运行时启动；热重载失败记错误日志（内核继续用旧配置，源语义）。
    /// </summary>
    // ---- 内网前置代理（Issue #2，源：macOS AppViewModel+CorpProxy） ----

    /// <summary>区块 VM 装配：恢复设置、字段变化持久化、提交语义热重载（源：onSubmit/onChange）。</summary>
    private void SetupCorpProxy()
    {
        // 须在给 _corpProxy 赋值前读：CurrentCorpProxySettings 对非空 VM 优先返回，
        // 赋值后调用会把刚 new 出的空 VM 当作现状——持久化设置被静默重置（真机实证）。
        CorpProxySettings restored = CurrentCorpProxySettings();
        _corpProxy = new CorpProxySectionViewModel();
        _corpProxy.Restore(restored);
        _corpProxy.Changed += SaveCurrentSettings;
        _corpProxy.Committed += () => RunFireAndForget(() => ReloadForCorpProxyChangeAsync(), "ReloadForCorpProxyChangeAsync");
        _mainWindow!.SetCorpProxySection(_corpProxy);
    }

    /// <summary>当前前置代理设置（VM 未装配时回退设置文件）。</summary>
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

    /// <summary>
    /// 配置组装链末段注入（源：applyCorpProxyToLaunch）：启用且有效时读组装产物、注入三处、
    /// 写 state/corp/runtime-<名> 并改用该路径；注入失败降级原配置不阻塞启动（家用误开有错误日志可查）。
    /// </summary>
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
            _mainWindow?.AppendLog(L("log.corpproxy.unreadable"));
            return (launchPath, workingDirectory);
        }

        try
        {
            string? injected = CorpProxyInjector.Inject(raw, settings);
            if (injected is null)
            {
                return (launchPath, workingDirectory);   // 无注入对象：沿用原配置
            }

            string directory = ClashBarXPaths.CorpProxyDirectory();
            Directory.CreateDirectory(directory);
            string target = Path.Combine(directory, "runtime-" + Path.GetFileName(launchPath));
            string temporary = target + ".tmp";
            File.WriteAllText(temporary, injected, new System.Text.UTF8Encoding(false));
            File.Move(temporary, target, overwrite: true);
            _mainWindow?.AppendLog(L("log.corpproxy.applied", settings.TrimmedHost, settings.Port));
            return (target, workingDirectory);
        }
        catch (Exception error)
        {
            _mainWindow?.AppendLog(L("log.corpproxy.failed", error.Message));
            return (launchPath, workingDirectory);
        }
    }

    /// <summary>
    /// 组装链末段 TUN 策略对齐：订阅自带 tun.enable: true 时内核冷启动即抢全局路由，节点未就绪
    /// 即断网（真机实锤：TUN 形态订阅 + provider 拉取失败 = 流量黑洞）。TUN 的运行态由 App 的
    /// 启动恢复链（RestoreTunAtStartupAsync PATCH）统一管理，此处一律先置 false。与 corp 的
    /// 静默降级刻意不同：解析失败抛错阻断（降级沿用原配置等于 TUN 生效，比不起内核更糟）。
    /// </summary>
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
            return (launchPath, workingDirectory);   // 无 tun 或已禁用：沿用原配置
        }

        string directory = ClashBarXPaths.TunPolicyDirectory();
        Directory.CreateDirectory(directory);
        // 上游产物（corp / merged / override）已带 runtime- 前缀，去重再拼避免 runtime-runtime- 叠名
        string fileName = Path.GetFileName(launchPath);
        if (fileName.StartsWith("runtime-", StringComparison.OrdinalIgnoreCase))
        {
            fileName = fileName["runtime-".Length..];
        }

        string target = Path.Combine(directory, "runtime-" + fileName);
        string temporary = target + ".tmp";
        File.WriteAllText(temporary, aligned, new System.Text.UTF8Encoding(false));
        File.Move(temporary, target, overwrite: true);
        _mainWindow?.AppendLog(L("log.tunpolicy.applied"));
        return (target, workingDirectory);
    }

    /// <summary>设置变更后让内核立即重载（组装链会重新注入）；内核未跑或远程目标时静默（源：reloadForCorpProxyChange）。</summary>
    private async Task ReloadForCorpProxyChangeAsync()
    {
        if (_processManager?.IsRunning != true || _remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        try
        {
            await ApplySelectedConfigAsync();
        }
        catch (Exception error)
        {
            _mainWindow?.AppendLog(L("log.corpproxy.reload_failed", error.Message));
        }
    }

    /// <summary>热重载成功文案按产物目录归因：tun / merged / runtime / corp 各段产物用对应 key
    /// （tun 是组装链末段，其产物叠加了全链效果，故排最前匹配）。</summary>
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

    private async Task ApplySelectedConfigAsync()
    {
        string configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
        try
        {
            (string launchPath, string? workingDirectory) = ResolveCoreLaunchConfig(configPath);
            if (_processManager is { IsRunning: true })
            {
                // 生成版配置（合并 / 覆写 / 前置代理注入）必须推 payload 全文，否则内核按原配置重载丢注入（源：isGenerated 统一判定）
                bool generated = !string.Equals(launchPath, configPath, StringComparison.OrdinalIgnoreCase);
                if (generated)
                {
                    string payload = await File.ReadAllTextAsync(launchPath);
                    await _apiClient!.RequestNoResponseAsync(
                        MihomoEndpoint.PutConfigs(force: false, path: launchPath, payload: payload));
                    // 成功文案按产物目录归因（链路各段产物各归其目录；此前只按 override/corp 两态二选一，
                    // merge 生效时会误报「前置代理注入配置」——真机 E2E 实证）
                    _mainWindow?.AppendLog(L(
                        HotReloadedProductKey(launchPath),
                        Path.GetFileName(launchPath)));
                }
                else
                {
                    await _apiClient!.RequestNoResponseAsync(
                        MihomoEndpoint.PutConfigs(force: false, path: launchPath, payload: null));
                    _mainWindow?.AppendLog(L("log.config.hot_reloaded_plain", Path.GetFileName(launchPath)));
                }

                // 内核已按当前选中配置内容生效：刷新监视基线（签名判定不再放行同一签名）
                _configReloadGate.UpdateBaseline(configPath);
                return;
            }

            await _processManager!.StartAsync(launchPath, workingDirectory, DefaultController);
            // 冷启动加载同刷基线（覆盖切换/订阅更新落盘/启动路径）
            _configReloadGate.UpdateBaseline(configPath);
        }
        catch (MihomoBinaryResolutionException)
        {
            // 刚导入/启用了配置但内核未安装：弹安装引导（此前静默吞掉，导入之后毫无后续）；无配置可启动时不打扰
            if (HasRunnableConfig())
            {
                ShowCoreSetupGuide(CoreSetupGuideTrigger.Manual);
            }
        }
        catch (Exception error)
        {
            _mainWindow?.AppendLog(L("log.core.restart_failed", error.Message));
        }
        finally
        {
            PostUi(RefreshPresentationState);
        }
    }

    private string _trayCoreStatus = ClashBarX.Core.L10n.CoreL10n.T("tray.core_status.stopped");
    private string _trayTraffic = string.Empty;

    /// <summary>最近一次已知的内核版本（内核停止后 API 不可查，缓存以保证状态栏版本号常显）。</summary>
    private string? _lastKnownCoreVersion;

    /// <summary>托盘 tooltip 状态化（内核状态 + 实时速率；源：状态栏双行速率语义的 Windows 对应物）。</summary>
    private void UpdateTrayToolTip() =>
        _tray?.SetToolTip(_trayTraffic.Length > 0
            ? $"ClashBarX · {_trayCoreStatus} · {_trayTraffic}"
            : $"ClashBarX · {_trayCoreStatus}");

    /// <summary>托盘状态图标与主窗状态行的统一刷新（源：macOS 菜单栏 run/sleep 状态语义）。</summary>
    private void RefreshPresentationState()
    {
        bool coreRunning = _processManager?.IsRunning == true;
        ApiHealth apiHealth = _poller?.Status ?? ApiHealth.Unknown;
        if (_poller?.Version is { Length: > 0 } version)
        {
            _lastKnownCoreVersion = version;
        }

        // 代理页空态：未运行时显示「启动内核后…」并清掉陈旧面板（源：stopCore 的 clearProxyPresentation）
        _proxyPage?.ApplyCoreRunning(coreRunning);
        if (!coreRunning)
        {
            _proxyProviders?.ClearProviders();
        }

        // TUN 开启时用 TUN 品牌图（源：StatusItemContentView 的 tunBrandStatusIconImage 分支）
        _tray?.SetKind(coreRunning
            ? apiHealth == ApiHealth.Healthy
                ? _tunSection?.IsTunEnabled == true ? TrayIconKind.Tun : TrayIconKind.Running
                : TrayIconKind.Logo
            : TrayIconKind.Sleeping);
        // 托盘内核操作组互斥（定稿：与主窗互斥按钮同语义）
        _tray?.SetCoreMenuState(coreRunning);

        if (_mainWindow == null)
        {
            return;
        }

        // 头部状态点（绿=运行+API 正常 / 黄=运行但 API 未就绪 / 灰=未运行）与互斥内核按钮
        _mainWindow.SetCoreRunning(coreRunning);
        _mainWindow.SetCoreStatusDot(!coreRunning
            ? "#B0B7C0"
            : apiHealth == ApiHealth.Healthy ? "#34A853" : "#B45309");

        // 设置页关于卡内核块（版本 + 运行状态；源：kernel status 行）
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
            // 版本号始终展示（源：状态栏 stopped_with_version 语义）
            _trayCoreStatus = _lastKnownCoreVersion is { Length: > 0 } stoppedVersion
                ? L("tray.core_status.stopped_with_version", stoppedVersion)
                : L("tray.core_status.stopped");
            _mainWindow.SetCoreStatus(_trayCoreStatus);
            _mainWindow.SetStatusRate("—");
            _mainWindow.SetStatusMisc(
                ClashBarX.Core.L10n.CoreL10n.T("proxy.traffic.connections", 0));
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

        UpdateTrayToolTip();
    }

    private void ShowMainWindow()
    {
        if (_mainWindow == null)
        {
            return;
        }

        _mainWindow.Show();
        _mainWindow.WindowState = WindowState.Normal;
        _mainWindow.Activate();
    }

    private void ExitFromTray()
    {
        Shutdown();
    }

    // ---- IL3HFP：fire-and-forget 显式封装（异常捕获+日志，不静默吞；替代未 await CS4014 与丢弃式 _=） ----

    /// <summary>IL3HFP 返工：永不抛日志——catch 内日志自身可抛（AppendLog 满批直刷/关停重入），
    /// 再包一层确保异常绝不逃出 async void/async lambda；日志路径自身失败时兜底静默（仅此一處）。</summary>
    internal static void SafeLogCore(Action<string> log, string message)
    {
        try
        {
            log(message);
        }
        catch
        {
            // 日志自身失败兜底：绝不逃逸（不压制编译警告，仅运行时兜底）
        }
    }

    private void SafeLog(string message) => SafeLogCore(m => _mainWindow?.AppendLog(m), message);

    /// <summary>UI 编组 fire-and-forget 核心（可测）：关停期不投递；BeginInvoke 自身可抛亦捕获；
    /// 委托内异常经 SafeLogCore 记日志（永不抛）。返回 void 消除 CS4014。</summary>
    internal static void PostUiCore(System.Windows.Threading.Dispatcher dispatcher, Action<string> log, Action action)
    {
        if (dispatcher.HasShutdownStarted || dispatcher.HasShutdownFinished)
        {
            return;
        }

        try
        {
            dispatcher.BeginInvoke(() =>
            {
                try
                {
                    action();
                }
                catch (Exception error)
                {
                    SafeLogCore(log, $"[ui-post] {error.Message}");
                }
            });
        }
        catch (Exception error)
        {
            SafeLogCore(log, $"[ui-post-dispatch] {error.Message}");
        }
    }

    internal static void PostUiCore(System.Windows.Threading.Dispatcher dispatcher, Action<string> log,
        System.Windows.Threading.DispatcherPriority priority, Action action)
    {
        if (dispatcher.HasShutdownStarted || dispatcher.HasShutdownFinished)
        {
            return;
        }

        try
        {
            dispatcher.BeginInvoke(priority, new Action(() =>
            {
                try
                {
                    action();
                }
                catch (Exception error)
                {
                    SafeLogCore(log, $"[ui-post] {error.Message}");
                }
            }));
        }
        catch (Exception error)
        {
            SafeLogCore(log, $"[ui-post-dispatch] {error.Message}");
        }
    }

    /// <summary>UI 编组异步 fire-and-forget 核心（可测）：关停期不投递；委托内 await 异常经 SafeLogCore（永不抛）。</summary>
    internal static void PostUiAsyncCore(System.Windows.Threading.Dispatcher dispatcher, Action<string> log, Func<Task> work)
    {
        if (dispatcher.HasShutdownStarted || dispatcher.HasShutdownFinished)
        {
            return;
        }

        try
        {
            dispatcher.BeginInvoke(async () =>
            {
                try
                {
                    await work();
                }
                catch (Exception error)
                {
                    SafeLogCore(log, $"[ui-post] {error.Message}");
                }
            });
        }
        catch (Exception error)
        {
            SafeLogCore(log, $"[ui-post-dispatch] {error.Message}");
        }
    }

    /// <summary>后台 fire-and-forget 核心（可测 async void）：内部全捕获；catch 经 PostUiCore（关停判+永不抛日志）
    /// 编组记日志，异常绝不逃出 async void。</summary>
    internal static async void RunFireAndForgetCore(Func<Task> work, string name,
        System.Windows.Threading.Dispatcher dispatcher, Action<string> log)
    {
        try
        {
            await work();
        }
        catch (Exception error)
        {
            PostUiCore(dispatcher, log, () => log($"[bg:{name}] {error.Message}"));
        }
    }

    /// <summary>UI 编组 fire-and-forget：BeginInvoke 不等待（避免阻塞调用线程/跨线程死锁），
    /// 委托内异常捕获并记日志；返回 void 消除 CS4014。技术理由：调用方多为同步事件/finally，不应等待 UI 动作。</summary>
    private void PostUi(Action action) => PostUiCore(Dispatcher, SafeLog, action);

    /// <summary>UI 编组 fire-and-forget（指定调度优先级，如 ApplicationIdle 延后弹窗）；异常捕获+日志同 PostUi。</summary>
    private void PostUi(System.Windows.Threading.DispatcherPriority priority, Action action) =>
        PostUiCore(Dispatcher, SafeLog, priority, action);

    /// <summary>UI 编组异步 fire-and-forget：委托内 await 并捕获异常记日志（异常不外泄）；
    /// 替代「BeginInvoke(() => _ = XxxAsync())」丢弃式掩盖。</summary>
    private void PostUiAsync(Func<Task> work) => PostUiAsyncCore(Dispatcher, SafeLog, work);

    /// <summary>后台 fire-and-forget：调用方为同步事件/setter/启动链无法 await；内部全捕获异常记日志，
    /// 不静默吞；替代丢弃式 _= XxxAsync()。work 在调用线程启动至首个 await（与原 _= 语义同）。</summary>
    private void RunFireAndForget(Func<Task> work, string name) => RunFireAndForgetCore(work, name, Dispatcher, SafeLog);
}
