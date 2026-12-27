using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Threading;
using ClashBarX.Avalonia.Persistence;
using ClashBarX.Avalonia.ViewModels;
using ClashBarX.Core.Mihomo;
using ClashBarX.Core.Models;
using ClashBarX.Core.Proxies;
using ClashBarX.Core.Remote;

namespace ClashBarX.Avalonia;

/// <summary>v1.4.0 W4 远程模式补全 App 层（源：AppViewModel+RemoteMachine.swift／+RemoteCore.swift）。
/// StartupMode 双态（dashboard 纯远程不启本地核）；LocalSessionState 捕获/恢复；远程 reload/restart；
/// per-machine 设置缓存；远程只读换挡。</summary>
internal sealed partial class AppHost
{
    private readonly Dictionary<Guid, AppSettings> _machineSettingsCache = new();
    private readonly LocalSessionStore _localSessionStore = new();
    private AppSettings? _localSettingsBeforePreview;

    /// <summary>W4 A1：启动形态——dashboard 纯远程选远程目标（不启本地核，启动链远程 guard 兜底）。</summary>
    private void ApplyStartupModeAtLaunch()
    {
        if (_remoteStore is null || !string.Equals(_settingsStore.Load().StartupMode, "dashboard", StringComparison.Ordinal))
        {
            return;
        }

        if (_remoteStore.DashboardMachine is { } machine)
        {
            _remoteStore.SelectTarget(machine.Id);
            (string controller, string? secret) = ResolveActiveController();
            _apiClient?.UpdateCredentials(controller, secret);
        }

        ApplyRemoteReadonlyState();
    }

    /// <summary>W4 A1：机器菜单形态项切换（dashboard↔local；进 dashboard 前确认停本机）。</summary>
    private async Task OnStartupModeToggleRequestedAsync()
    {
        bool isDashboard = string.Equals(_settingsStore.Load().StartupMode, "dashboard", StringComparison.Ordinal);
        if (isDashboard)
        {
            await SetAppModeAsync(StartupMode.Local);
        }
        else
        {
            await SetAppModeAsync(StartupMode.Dashboard, ShowEnterDashboardConfirmAsync);
        }
    }

    /// <summary>W4：切换启动形态（local/dashboard）。dashboard 前捕获会话＋停本机（stop 失败阻断）；切回恢复。</summary>
    private async Task SetAppModeAsync(StartupMode mode, Func<Task<bool>>? confirmStop = null)
    {
        if (_remoteStore is null || _isSwitchingMachine)
        {
            return;
        }

        StartupMode current = string.Equals(_settingsStore.Load().StartupMode, "dashboard", StringComparison.Ordinal)
            ? StartupMode.Dashboard
            : StartupMode.Local;
        if (current == mode)
        {
            return;
        }

        if (mode == StartupMode.Dashboard)
        {
            if (confirmStop is not null && !await confirmStop())
            {
                return;
            }

            LocalSessionState state = CaptureLocalSession();
            if (!await StopLocalRuntimeForRemoteModeAsync(state))
            {
                return;   // stop 失败阻断切机
            }

            _localSessionStore.Save(state);
            _localSettingsBeforePreview = null;
            if (_remoteStore.DashboardMachine is { } machine)
            {
                _remoteStore.SelectTarget(machine.Id);
            }
        }
        else
        {
            _remoteStore.SelectTarget(null);
        }

        _settingsStore.Save(_settingsStore.Load() with
        {
            StartupMode = mode == StartupMode.Dashboard ? "dashboard" : "local",
        });

        (string controller, string? secret) = ResolveActiveController();
        _apiClient?.UpdateCredentials(controller, secret);
        ClearPresentationForTargetSwitch();
        _coreSettingsLoaded = false;

        if (mode == StartupMode.Local)
        {
            await ResumeLocalSessionAsync();
        }

        Dispatcher.UIThread.Post(() =>
        {
            RefreshMachineSelector();
            ApplyRemoteReadonlyState();
            RefreshPresentationState();
        });
    }

    /// <summary>W4：捕获本地会话六字段（源：captureLocalSession）。</summary>
    private LocalSessionState CaptureLocalSession()
    {
        var selections = new Dictionary<string, string>();
        if (_remoteStore?.IsRemoteTarget != true && _proxyPage is not null)
        {
            foreach (ProxyGroupViewModel group in _proxyPage.Groups)
            {
                if (string.Equals(group.GroupType, "selector", StringComparison.OrdinalIgnoreCase))
                {
                    selections[group.Name] = group.CurrentNode;
                }
            }
        }

        string? configName = null;
        try
        {
            string? path = _subscriptions?.GetSelectedConfigPath();
            configName = path is null ? null : Path.GetFileName(path);
        }
        catch (IOException)
        {
        }

        return new LocalSessionState(
            WasRunning: _processManager?.IsRunning == true,
            ConfigName: configName,
            Settings: _settingsStore.Load(),
            SystemProxyEnabled: _systemProxy?.RefreshState().Enabled == true,
            TunStack: _tunSection?.SelectedStack,
            Selections: selections);
    }

    /// <summary>W4：切纯远程前停本机运行时（释放 managed 系统代理＋停核；失败阻断，源：stopLocalRuntimeForRemoteMode）。</summary>
    private async Task<bool> StopLocalRuntimeForRemoteModeAsync(LocalSessionState state)
    {
        if (_systemProxy?.ExpectedTarget is not null)
        {
            try
            {
                _systemProxy.Disable();
                bool released = _systemProxy.LastSnapshot is { Enabled: false };
                if (!released)
                {
                    AppendLog(L("log.remote.local_stop_failed"));
                    return false;
                }
            }
            catch (Exception error) when (error is not OperationCanceledException)
            {
                AppendLog(L("log.system_proxy.toggle_failed", error.Message));
                return false;
            }
        }

        if (_processManager?.IsRunning == true)
        {
            try
            {
                await _processManager.StopAsync();
            }
            catch (Exception error) when (error is not OperationCanceledException)
            {
                AppendLog(L("log.core.stop_failed", error.Message));
                return false;
            }

            if (_processManager.IsRunning)
            {
                AppendLog(L("log.remote.local_stop_failed"));
                return false;
            }
        }

        return true;
    }

    /// <summary>W4：切回本地恢复会话（启动核→恢复开关→恢复节点选择，源：resumeLocalSession）。</summary>
    private async Task ResumeLocalSessionAsync()
    {
        LocalSessionState? state = _localSessionStore.Load();
        _localSessionStore.Clear();
        if (state is null)
        {
            return;
        }

        if (state.Settings is { } settings)
        {
            _settingsStore.Save(settings with { StartupMode = "local" });
        }

        if (!state.WasRunning)
        {
            return;
        }

        if (state.ConfigName is { } name)
        {
            string? current = _subscriptions?.GetSelectedConfigPath();
            if (current is null || !string.Equals(Path.GetFileName(current), name, StringComparison.Ordinal))
            {
                AppendLog(L("ui.remote.missing_config", name));
                return;
            }
        }

        await StartCoreAtStartupAsync();
        await RestoreLocalSwitchesAsync(state);
        await RestoreLocalSelectionsAsync(state);
    }

    private async Task RestoreLocalSwitchesAsync(LocalSessionState state)
    {
        if (state.SystemProxyEnabled)
        {
            await EnableSystemProxyFromCoreConfigAsync("resume-local-session");
        }
    }

    /// <summary>W4：恢复手选节点（源：restoreLocalSelectionsIfNeeded；selector 且节点存在且不同于当前才切）。</summary>
    private async Task RestoreLocalSelectionsAsync(LocalSessionState state)
    {
        if (state.Selections.Count == 0 || _proxyBoard is null || _apiClient is null)
        {
            return;
        }

        ProxyBoard board = await _proxyBoard.RefreshAsync();
        bool changed = false;
        foreach (ProxyGroup group in board.Groups)
        {
            if (!string.Equals(group.Type, "selector", StringComparison.OrdinalIgnoreCase))
            {
                continue;
            }

            if (state.Selections.TryGetValue(group.Name, out string? node)
                && group.All.Contains(node)
                && group.Now != node)
            {
                try
                {
                    await _apiClient.RequestNoResponseAsync(MihomoEndpoint.SwitchProxy(group.Name, node));
                    changed = true;
                }
                catch (Exception error) when (error is not OperationCanceledException)
                {
                    AppendLog(L("log.proxy.switch_failed", group.Name, node, error.Message));
                }
            }
        }

        if (changed)
        {
            await RefreshProxyBoardAsync();
        }
    }

    /// <summary>W4 §9-2：远程可编辑端口键白名单（ProxyPortKey 对齐 Mac）；其余本机设置键远程屏蔽。</summary>
    private static bool IsRemoteEditablePortKey(string key) =>
        key is "port" or "socks-port" or "mixed-port" or "redir-port" or "tproxy-port";

    /// <summary>W4 A9：per-machine 设置缓存挂起/恢复（切机时）。</summary>
    private void SuspendMachineSettingsCache(Guid? machineId)
    {
        if (machineId is { } id)
        {
            _machineSettingsCache[id] = _settingsStore.Load();
        }
        else
        {
            _localSettingsBeforePreview = _settingsStore.Load();
        }
    }

    private void ResumeMachineSettingsCache(Guid? machineId)
    {
        AppSettings? cached = machineId is { } id
            ? _machineSettingsCache.GetValueOrDefault(id)
            : _localSettingsBeforePreview;
        if (cached is not null)
        {
            _settingsStore.Save(cached with { StartupMode = _settingsStore.Load().StartupMode });
        }
    }

    /// <summary>W4 A12：远程内核操作（reload/restart）。restart 前确认；错误分类横幅。</summary>
    private enum RemoteCoreAction
    {
        Reload,
        Restart,
    }

    private async Task RequestRemoteCoreActionAsync(RemoteCoreAction action)
    {
        if (_remoteStore?.ActiveMachine is not { } machine || _processManager is null)
        {
            return;
        }

        if (_remoteStore.IsRemoteTarget != true)
        {
            return;
        }

        if (action == RemoteCoreAction.Restart)
        {
            bool confirmed = await ShowRemoteRestartConfirmAsync(machine.Name);
            if (!confirmed)
            {
                return;
            }
        }

        try
        {
            await PerformRemoteCoreActionAsync(action);
            _mainWindow.ShowInfoToast(L(action == RemoteCoreAction.Restart ? "ui.remote.reconnected" : "ui.remote.reloaded"));
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            string detail = error switch
            {
                MihomoApiException { StatusCode: 401 } => L("ui.dashboard.auth_failed"),
                MihomoApiException { StatusCode: 403 } => L("ui.dashboard.forbidden"),
                MihomoApiException { StatusCode: 404 or 405 } => L("ui.remote.unsupported"),
                MihomoApiException => L("ui.dashboard.invalid_response"),
                TimeoutException => L("ui.remote.timeout"),
                _ => error.Message,
            };
            AppendLog(L("ui.remote.failed", L(action == RemoteCoreAction.Restart ? "ui.remote.restart" : "ui.remote.reload")) + "：" + detail);
            _mainWindow.ShowInfoToast(detail, InfoBarSeverity.Error);
        }
    }

    private async Task PerformRemoteCoreActionAsync(RemoteCoreAction action)
    {
        if (_apiClient is not { } client)
        {
            return;
        }

        _isCoreActionProcessing = true;
        _poller?.Stop();
        try
        {
            if (action == RemoteCoreAction.Restart)
            {
                await client.RequestNoResponseAsync(MihomoEndpoint.Restart());
                await WaitForRemoteCoreAsync(client);
            }
            else
            {
                // 空路径＝让远程 mihomo 重读自身配置
                await client.RequestNoResponseAsync(MihomoEndpoint.PutConfigs(force: true, path: "", payload: null));
                await client.RequestAsync<ConfigSnapshot>(MihomoEndpoint.GetConfigs());
            }

            await RefreshProxyBoardAsync();
        }
        finally
        {
            _isCoreActionProcessing = false;
            if (_remoteStore?.IsRemoteTarget == true)
            {
                _poller?.Start();
            }
        }
    }

    /// <summary>W4：restart 后 25s 轮询 /version＋/configs，500-599/传输错误重试（源：waitForRemoteCore；只重试读）。</summary>
    private async Task WaitForRemoteCoreAsync(MihomoApiClient client)
    {
        await RemoteCoreReadiness.WaitForRemoteCoreAsync(async token =>
        {
            VersionInfo version = await client.RequestAsync<VersionInfo>(MihomoEndpoint.Version(), token);
            _ = await client.RequestAsync<ConfigSnapshot>(MihomoEndpoint.GetConfigs(), token);
            _lastKnownCoreVersion = version.Version;
        });
    }

    /// <summary>restart 确认弹窗（程序化模态窗，两按钮返回 bool）。</summary>
    private Task<bool> ShowRemoteRestartConfirmAsync(string machineName) =>
        ShowConfirmAsync(L("ui.remote.restart"), L("ui.remote.confirm_restart", machineName), L("ui.remote.restart_warning"), L("ui.remote.restart"));

    /// <summary>W4 A1：进纯远程模式前停本机核确认。</summary>
    private Task<bool> ShowEnterDashboardConfirmAsync() =>
        ShowConfirmAsync(L("ui.remote.restart"), L("ui.remote.enter_dashboard_confirm"), L("ui.remote.restart_warning"), L("ui.action.ok"));

    private async Task<bool> ShowConfirmAsync(string title, string message, string warning, string okText)
    {
        var tcs = new TaskCompletionSource<bool>();
        var ok = new Button { Content = okText, MinWidth = 80 };
        var cancel = new Button { Content = L("ui.action.cancel"), MinWidth = 80 };
        var panel = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            HorizontalAlignment = HorizontalAlignment.Right,
            Spacing = 8,
            Children = { cancel, ok },
        };
        var window = new Window
        {
            Title = title,
            Width = 420,
            Height = 160,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            Content = new StackPanel
            {
                Margin = new global::Avalonia.Thickness(16),
                Spacing = 12,
                Children =
                {
                    new TextBlock { Text = message, TextWrapping = global::Avalonia.Media.TextWrapping.Wrap },
                    new TextBlock { Text = warning, TextWrapping = global::Avalonia.Media.TextWrapping.Wrap },
                    panel,
                },
            },
        };
        ok.Click += (_, _) => { tcs.TrySetResult(true); window.Close(); };
        cancel.Click += (_, _) => { tcs.TrySetResult(false); window.Close(); };
        window.Closed += (_, _) => tcs.TrySetResult(false);
        await window.ShowDialog(_mainWindow);
        return await tcs.Task;
    }
}
