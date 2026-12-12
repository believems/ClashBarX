using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Threading;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Threading;
using ClashBarX.Avalonia.Interop;
using ClashBarX.Avalonia.Persistence;
using ClashBarX.Avalonia.Services;
using ClashBarX.Avalonia.ViewModels;
using ClashBarX.Core.Config;
using ClashBarX.Core.CorpProxy;
using ClashBarX.Core.L10n;
using ClashBarX.Core.Maintenance;
using ClashBarX.Core.Models;
using ClashBarX.Core.Mihomo;
using ClashBarX.Core.Overrides;
using ClashBarX.Core.ProxyGuard;
using ClashBarX.Core.Remote;
using ClashBarX.Core.Runtime;
using ClashBarX.Core.ServiceChecks;
using ClashBarX.Core.Ssid;
using ClashBarX.Core.Subscriptions;
using ClashBarX.Core.SystemProxy;
using ClashBarX.Core.Tun;
using ClashBarX.Core.Updates;
using ClashBarX.Core.WebUI;

namespace ClashBarX.Avalonia;

/// <summary>
/// 应用装配根（源：WPF App.xaml.cs 3636 行的批3a 作用域平移——设置/网络两页与全壳服务链）。
/// 启动序列对齐 WPF：进程/订阅/合并服务就绪 → 主窗与托盘 → 启动恢复求值 → 自动拉内核 →
/// API 轮询 → 系统代理/SSID/服务连通性/守护/设置各装配 → 配置目录监视。代理/规则/连接/日志
/// 四页与 WS 流归子批 3b/3c。Dispatcher.BeginInvoke 一律改 Dispatcher.UIThread.Post。
/// </summary>
internal sealed class AppHost : IDisposable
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
    private SystemProxyLaunchRestoreMachine _launchRestore = new();
    private RegistryWatcher? _proxyWatcher;
    private TrayIconNative? _tray;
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
    private ProxyGuardService? _proxyGuard;
    private ProxyGuardSettingsViewModel? _guardSettings;
    private volatile int _guardIntervalSeconds = 300;
    private string _trayCoreStatus = CoreL10n.T("tray.core_status.stopped");
    private string _trayTraffic = string.Empty;
    private string? _lastKnownCoreVersion;
    private bool _disposed;

    public AppHost(MainWindow mainWindow)
    {
        _mainWindow = mainWindow;
    }

    /// <summary>装配入口（App.OnFrameworkInitializationCompleted 调用；同步段内不弹窗）。</summary>
    public void Initialize()
    {
        bool startMinimized = Environment.GetCommandLineArgs()
            .Contains(MinimizedArgument, StringComparer.OrdinalIgnoreCase);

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

        // 订阅合并管道服务：须在 StartCoreAtStartupAsync 之前就绪——组装链链首要用
        _mergeService = new SubscriptionMergeService(
            ClashBarXPaths.MergeOverridesDirectory(), ClashBarXPaths.MergedRuntimeDirectory());
        // 规则覆写服务（页 UI 归 3b，组装链先就位——共享 settings.json 的 RuleOverrideEnabled 恒语义正确）
        _ruleOverride = new RuleOverrideService(ClashBarXPaths.OverridesDirectory(), ClashBarXPaths.RuntimeConfigDirectory());

        WireMainWindowEvents();

        // 启动即显示主窗（可见反馈）；静默形态只进托盘（--minimized 显式静默或默认静默开关开）
        if (StartupWindowPolicy.ShouldShowMainWindow(startMinimized, _settingsStore.Load().SilentStartupEnabled))
        {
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

        EvaluateLaunchRestoreAtStartup();
        _ = StartCoreAtStartupAsync();
        StartApiPolling();
        SetupSystemProxy();
        SetupCorpProxy();
        SetupSsidStrategy();
        SetupServiceChecks();
        SetupProxyGuard();
        SetupSettingsPage();
        SetupConfigMonitoring();
    }

    private void WireMainWindowEvents()
    {
        _mainWindow.SubscriptionImportRequested += OnSubscriptionImportRequested;
        _mainWindow.LocalImportRequested += OnLocalImportRequested;
        _mainWindow.ConfigActivateRequested += OnConfigActivateRequested;
        _mainWindow.ConfigRemoveRequested += OnConfigRemoveRequested;
        _mainWindow.CoreStartRequested += () => _ = StartCoreManualAsync();
        _mainWindow.CoreStopRequested += () => _ = StopCoreManualAsync();
        _mainWindow.CoreRestartRequested += () => _ = RestartCoreManualAsync();
        _mainWindow.SubscriptionRefreshRequested += OnSubscriptionRefreshRequested;
        _mainWindow.SubscriptionRefreshAllRequested += OnSubscriptionRefreshAllRequested;
        // 订阅个性化编辑窗归子批 3c：入口先落日志指路
        _mainWindow.ConfigPersonalizeRequested += name => Dispatcher.UIThread.Post(() =>
            AppendLog($"[merge] 个性化编辑窗归子批 3c 迁移（{name}）"));
        _mainWindow.MachineTargetSwitchRequested += machineId => _ = SwitchMachineTargetAsync(machineId);
        _mainWindow.ManageMachinesRequested += () => Dispatcher.UIThread.Post(() =>
            AppendLog("[remote] 机器管理窗归子批 3c 迁移；当前可用：头部目标下拉切换"));
        _mainWindow.OpenWebUIRequested += OpenControllerWebUI;
        _mainWindow.AppAboutRequested += () => Dispatcher.UIThread.Post(() =>
            AppendLog("[about] 关于对话框归子批 3c 迁移"));
        _mainWindow.AppCheckUpdateRequested += () => Dispatcher.UIThread.Post(() =>
        {
            _mainWindow.SelectSettingsTabAtMaintenance();
            _settingsPage?.CheckUpdateCommand.Execute(null);
        });
        _mainWindow.StatusStripReleaseOpenRequested += OpenReleasePageUrl;
    }

    // ---- 托盘（批2 裸 Shell_NotifyIcon 链 + 系统代理菜单项；完整托盘对齐归 3c） ----

    public void SetupTray()
    {
        try
        {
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
                runSelfTest: RunSelfTest,
                exitApp: () => Dispatcher.UIThread.Post(_mainWindow.RequestExit, DispatcherPriority.Normal));
            menu.SystemProxyToggled += enable => Dispatcher.UIThread.Post(() => _ = OnSystemProxyToggled(enable));
            menu.SetSystemProxyChecked(_systemProxy?.RefreshState().Enabled ?? false);

            _tray.LeftClick += _mainWindow.ShowAndActivate;
            _tray.ShowRequested += _mainWindow.ShowAndActivate;
            _tray.RightClick += (x, y) => menu.ShowAt(x, y);
        }
        catch (Exception ex)
        {
            FatalLog.Report("SetupTray", ex);
        }
    }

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

    private void ShowTransientMessage(string message) =>
        _tray?.ShowBalloon("ClashBarX", message);

    // ---- L10n 与版本 ----

    private static string L(string key, params object?[] args) => CoreL10n.T(key, args);

    private static string CurrentAppVersionText() =>
        typeof(AppHost).Assembly.GetName().Version?.ToString(3) is { Length: > 0 } version ? version : "0.0.1";

    private void AppendLog(string line) => _mainWindow.AppendLog(line);

    // ---- API 轮询与启动链 ----

    /// <summary>当前控制器地址与密钥（远程目标用机器值；本机用默认 127.0.0.1:9090 + 生效配置的 secret）。</summary>
    private (string Controller, string? Secret) ResolveActiveController() =>
        _remoteStore?.ActiveMachine is { } machine
            ? (machine.ControllerAddress, machine.Secret)
            : (DefaultController, LocalConfigSecret());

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
            // 无内核引导窗归子批 3c：先日志指路（首次标记照常落盘，防 3c 上线后旧用户被弹）
            MarkCoreSetupGuideShownIfFirst();
            return;
        }

        if (!HasRunnableConfig())
        {
            AppendLog(L("log.start.no_config_hint"));
            NoteLaunchRestoreCoreFailure();
            return;
        }

        try
        {
            string configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
            (string launchPath, string? workingDirectory) = ResolveCoreLaunchConfig(configPath);
            CoreLifecycleStatus status = await _processManager!.StartAsync(launchPath, workingDirectory, DefaultController);
            _ = status;
            _configReloadGate.UpdateBaseline(configPath);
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
        }
        finally
        {
            Dispatcher.UIThread.Post(RefreshPresentationState);
        }
    }

    private void MarkCoreSetupGuideShownIfFirst()
    {
        AppSettings saved = _settingsStore.Load();
        if (!saved.CoreSetupGuideShown)
        {
            _settingsStore.Save(saved with { CoreSetupGuideShown = true });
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
            intervalProvider: () => _mainWindow.IsVisible ? ForegroundPollInterval : BackgroundPollInterval);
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
            }
        };
        _poller.VersionChanged += _ => Dispatcher.UIThread.Post(RefreshPresentationState);
        _poller.ErrorLogged += message => Dispatcher.UIThread.Post(() => AppendLog($"[api] {message}"));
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
            ConfigSnapshot snapshot = await _apiClient!.RequestAsync<ConfigSnapshot>(MihomoEndpoint.GetConfigs());
            _coreSettingsLoaded = true;
            await Dispatcher.UIThread.InvokeAsync(() =>
            {
                _settingsPage?.CoreSettings.ApplySnapshot(
                    snapshot.AllowLan, snapshot.Ipv6, snapshot.TcpConcurrent, snapshot.LogLevel,
                    snapshot.MixedPort, snapshot.Port, snapshot.SocksPort, snapshot.RedirPort, snapshot.TproxyPort);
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

    // ---- 系统代理（意图/守护语义与启动恢复链） ----

    private void SetupSystemProxy()
    {
        var controller = new WindowsSystemProxyController();
        _systemProxy = new SystemProxyService(controller);
        _systemProxy.Logged += message => Dispatcher.UIThread.Post(() => AppendLog(message));
        _systemProxy.EnabledChanged += enabled => Dispatcher.UIThread.Post(() =>
            _systemProxySection?.SetEnabled(enabled));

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
        _systemProxySection.ToggleRequested += enable =>
        {
            if (enable)
            {
                _ = EnableSystemProxyFromCoreConfigAsync(reason: "user toggle");
            }
            else
            {
                _systemProxy?.Disable();
                _settingsStore.Save(_settingsStore.Load() with { SystemProxyEnabled = false });
            }
        };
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
        foreach (SystemProxyLaunchRestoreAction action in _launchRestore.EvaluateAtLaunch(
                     saved.AutoEnableSystemProxyOnLaunch, saved.SystemProxyEnabled))
        {
            if (action == SystemProxyLaunchRestoreAction.LogArmed)
            {
                Dispatcher.UIThread.Post(() => AppendLog(L("log.system_proxy.auto_enable_armed")));
            }
        }
    }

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
        IReadOnlyList<string> bypass =
            _systemProxySection?.NormalizedExceptions() ?? SystemProxySectionViewModel.DefaultBypassList.ToList();

        AppSettings saved = _settingsStore.Load();
        _settingsStore.Save(saved with { SystemProxyBypassList = bypass });

        if (_systemProxy?.ExpectedTarget is { } expected)
        {
            try
            {
                _systemProxy.Enable(new SystemProxyTarget(expected.Host, expected.Port, bypass));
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

        await Task.CompletedTask;
    }

    private Task OnSystemProxyToggled(bool enable)
    {
        if (enable)
        {
            return EnableSystemProxyFromCoreConfigAsync(reason: "user toggle");
        }

        _systemProxy?.Disable();
        _settingsStore.Save(_settingsStore.Load() with { SystemProxyEnabled = false });
        return Task.CompletedTask;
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
            _systemProxy?.Enable(new SystemProxyTarget(proxyHost, mixedPort, bypass));
            _settingsStore.Save(_settingsStore.Load() with { SystemProxyEnabled = true });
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
            _proxyGuard.Start();
        }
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
                // 值名 ClashBarX.Avalonia（与 WPF 轨互不抢自启项）；写后复核失败抛错
                // 由 VM 回滚开关并置行内错误提示（源：WPF LaunchAtLoginService.Apply 语义）
                AutostartService.Apply(enabled, Environment.ProcessPath!);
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
                AppendLog(L("log.settings.patch_failed", key, error.Message));
            }
        };
        _settingsPage.CoreSettings.RestoreCloseConnections(saved.CloseConnectionsOnSwitch);
        _settingsPage.CoreSettings.CloseConnectionsChanged += _ => SaveCurrentSettings();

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
        // 标题栏主题钮：按实际变体取反 → 经设置 VM 落显式档（AppearanceChanged 链自动应用+持久化，
        // 「跟随系统」档点击后转为显式 Light/Dark——与 WPF 设置页行为一致）
        _mainWindow.ThemeToggleRequested += () =>
        {
            var current = Application.Current?.ActualThemeVariant;
            _settingsPage.AppearanceMode = current == global::Avalonia.Styling.ThemeVariant.Dark
                ? AppAppearanceMode.Light
                : AppAppearanceMode.Dark;
        };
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
        _ = CheckUpdateAtStartupAsync();
        _settingsPage.TrafficOverviewChanged += _ => SaveCurrentSettings();
        _settingsPage.Restore(appearance, language, saved.LaunchAtLogin, saved.ShowTrafficOverview, saved.SilentStartupEnabled, saved.AutoEnableSystemProxyOnLaunch);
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

        _mainWindow.SetConfigFiles(files, selected, personalized);
        _mainWindow.SetConfigName(selected);
    }

    private async void OnSubscriptionImportRequested(string urlText)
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

        int configCountBeforeImport = _subscriptions!.ListConfigFiles().Count;
        bool corePresent = IsCoreBinaryPresent();
        _mainWindow.SetImportBusy(true);
        try
        {
            string version = _poller?.Version is string current && current.Length > 0
                ? current
                : DefaultMihomoVersionForUserAgent;
            SubscriptionInfo info = await _subscriptions.AddAsync(url, $"clash.meta/{version}");

            _subscriptions.Select(info.FileName);
            AppendLog(L("log.subscription.imported", info.FileName));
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

    private async void OnConfigActivateRequested(string fileName)
    {
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        try
        {
            _subscriptions!.Select(fileName);
            AppendLog(L("log.config.switched", fileName));
            RefreshConfigList();
            await ApplySelectedConfigAsync();
            // 热重载用旧凭据完成；新配置的 secret 可能不同，重载后刷新本机凭据
            (string controller, string? secret) = ResolveActiveController();
            _apiClient?.UpdateCredentials(controller, secret);
        }
        catch (Exception error)
        {
            AppendLog(L("log.config.switch_failed", error.Message));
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
        SubscriptionInfo? info = _subscriptions!.List().FirstOrDefault(item => item.FileName == fileName);
        if (info is null)
        {
            AppendLog(L("log.subscription.not_found", fileName));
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
            return;
        }

        try
        {
            string version = _poller?.Version is { Length: > 0 } current
                ? current
                : DefaultMihomoVersionForUserAgent;
            await _subscriptions!.AddAsync(new Uri(info.Url), $"clash.meta/{version}");
            AppendLog(L("log.subscription.updated", info.FileName));

            if (_subscriptions.GetSelectedFileName() == info.FileName)
            {
                await ApplySelectedConfigAsync();
            }
        }
        catch (Exception error)
        {
            AppendLog(L("log.subscription.update_failed", info.FileName, error.Message));
        }
    }

    private static async Task ShowMessageAsync(string title, string message)
    {
        _ = title;
        if (Application.Current?.ApplicationLifetime
            is IClassicDesktopStyleApplicationLifetime { MainWindow: { } owner })
        {
            await Dispatcher.UIThread.InvokeAsync(() => MessageDialog.ShowAsync(owner, message, MessageDialogButtons.Ok));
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

    private async Task ApplySelectedConfigAsync()
    {
        string configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
        try
        {
            (string launchPath, string? workingDirectory) = ResolveCoreLaunchConfig(configPath);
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

            await _processManager!.StartAsync(launchPath, workingDirectory, DefaultController);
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
        if (_processManager?.IsRunning == true)
        {
            AppendLog(L("log.core.already_running"));
            return;
        }

        if (!IsCoreBinaryPresent())
        {
            AppendLog(L("log.core.binary_missing", ClashBarXPaths.CoreDirectory()));
            NoteLaunchRestoreCoreFailure();
            MarkCoreSetupGuideShownIfFirst();
            return;
        }

        if (!HasRunnableConfig())
        {
            NoteLaunchRestoreCoreFailure();
            AppendLog(L("log.start.no_config"));
            return;
        }

        string configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
        try
        {
            (string launchPath, string? workingDirectory) = ResolveCoreLaunchConfig(configPath);
            await _processManager!.StartAsync(launchPath, workingDirectory, DefaultController);
            AppendLog(L("log.core.started"));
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
            await _processManager.StopAsync();
            AppendLog(L("log.core.stopped"));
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

    private async Task RestartCoreManualAsync()
    {
        if (!IsCoreBinaryPresent())
        {
            AppendLog(L("log.core.restart_binary_missing", ClashBarXPaths.CoreDirectory()));
            MarkCoreSetupGuideShownIfFirst();
            return;
        }

        if (!HasRunnableConfig())
        {
            AppendLog(L("log.start.no_config"));
            return;
        }

        string configPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
        try
        {
            (string launchPath, string? workingDirectory) = ResolveCoreLaunchConfig(configPath);
            await _processManager!.RestartAsync(launchPath, workingDirectory, DefaultController);
            AppendLog(L("log.core.restarted"));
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
        string localLabel = L("machine.local_label", DefaultController);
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
        }
    }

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
            _remoteStore.SelectTarget(machineId);
            (string controller, string? secret) = ResolveActiveController();
            _apiClient?.UpdateCredentials(controller, secret);

            _coreSettingsLoaded = false;
            if (machine is null)
            {
                AppendLog(L("log.remote.switched_local"));
                if (_processManager?.IsRunning != true)
                {
                    _ = StartCoreAtStartupAsync();
                }
            }
            else
            {
                AppendLog(L("log.remote.switched_remote", machine.Name, machine.DisplayAddress));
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
        lock (_configDebounceGate)
        {
            _configDebounceTimer?.Dispose();
            _configDebounceTimer = new System.Threading.Timer(
                _ => Dispatcher.UIThread.Post(() => _ = ApplyPendingConfigChangeAsync()),
                null,
                TimeSpan.FromMilliseconds(350),
                Timeout.InfiniteTimeSpan);
        }
    }

    private void OnConfigWatcherError(object sender, ErrorEventArgs e) =>
        Dispatcher.UIThread.Post(() =>
            AppendLog(L("log.config.watcher_error", e.GetException().Message)));

    private async Task ApplyPendingConfigChangeAsync()
    {
        if (_processManager?.IsRunning != true || _remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        string selectedPath = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
        if (!_configReloadGate.TryConsumeChange(selectedPath))
        {
            return;
        }

        AppendLog(L("log.config.hot_reloaded", Path.GetFileName(selectedPath)));
        await ApplySelectedConfigAsync();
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

    // ---- 托盘状态与呈现刷新 ----

    /// <summary>主窗状态行的统一刷新（源：macOS 菜单栏 run/sleep 状态语义；托盘图标态归 3c）。</summary>
    private void RefreshPresentationState()
    {
        bool coreRunning = _processManager?.IsRunning == true;
        ApiHealth apiHealth = _poller?.Status ?? ApiHealth.Unknown;
        if (_poller?.Version is { Length: > 0 } version)
        {
            _lastKnownCoreVersion = version;
        }

        _mainWindow.SetCoreRunning(coreRunning);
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
            _mainWindow.SetStatusRate("—");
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

    public void Dispose()
    {
        if (_disposed)
        {
            return;
        }

        _disposed = true;
        _ssidMonitor?.Dispose();
        _serviceCheckStore?.Dispose();
        _releaseService?.Dispose();
        _mihomoReleaseService?.Dispose();
        _configWatcher?.Dispose();
        _configRootWatcher?.Dispose();
        _configDebounceTimer?.Dispose();
        _proxyGuard?.Dispose();
        // WS 四流归子批 3b/3c（StreamCoordinator 在彼处接入，此处无流可停）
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
    }

}
