using System.Net.NetworkInformation;
using Avalonia.Threading;
using ClashBarX.Core.Mihomo;
using ClashBarX.Core.Models;
using ClashBarX.Core.Network;

namespace ClashBarX.Avalonia;

/// <summary>v1.4.0 W3 网络恢复三段式 App 层接线（源：AppViewModel+NetworkMonitoring.swift）。
/// NetworkChange 订阅（线程池事件→UI 编组）；断网→停核＋停轮询；恢复→三段式状态机；
/// 启动失败与全组测速超时挂恢复意图（startAttempts≥5 清意图，永不无限重试）。</summary>
internal sealed partial class AppHost
{
    private enum NetworkReachability
    {
        Unknown,
        Online,
        Offline,
    }

    private NetworkReachability _networkStatus = NetworkReachability.Unknown;
    private bool _shouldResumeCoreAfterNetworkRecovery;
    private bool _isCoreActionProcessing;
    private CancellationTokenSource? _networkAutoStopCts;
    private CancellationTokenSource? _networkAutoStartCts;
    private bool _networkRecoveryWired;

    /// <summary>装配网络恢复订阅（Initialize 调用一次）。</summary>
    private void SetupNetworkRecovery()
    {
        if (_networkRecoveryWired)
        {
            return;
        }

        _networkRecoveryWired = true;
        NetworkChange.NetworkAvailabilityChanged += OnNetworkAvailabilityChanged;
    }

    private void OnNetworkAvailabilityChanged(object? sender, NetworkAvailabilityEventArgs e) =>
        Dispatcher.UIThread.Post(() => HandleNetworkReachability(e.IsAvailable));

    private void HandleNetworkReachability(bool isAvailable)
    {
        NetworkReachability status = isAvailable ? NetworkReachability.Online : NetworkReachability.Offline;
        if (_networkStatus == status)
        {
            return;
        }

        _networkStatus = status;
        if (status == NetworkReachability.Offline)
        {
            ScheduleAutoStopForNetworkLoss();
        }
        else if (status == NetworkReachability.Online)
        {
            ScheduleAutoStartForNetworkRecovery();
        }
    }

    /// <summary>断网→停轮询＋停流＋停核（源：scheduleAutoStopForNetworkLossIfNeeded；远程不触发）。</summary>
    private void ScheduleAutoStopForNetworkLoss()
    {
        if (_remoteStore?.IsRemoteTarget == true)
        {
            return;
        }

        CancelNetworkAutoStart();
        CancelNetworkAutoStop();
        _networkAutoStopCts = new CancellationTokenSource();
        CancellationToken token = _networkAutoStopCts.Token;
        _shouldResumeCoreAfterNetworkRecovery = true;

        _ = Task.Run(async () =>
        {
            await Dispatcher.UIThread.InvokeAsync(() =>
            {
                _poller?.Stop();
                _streams?.CancelAll();
            });

            bool didLog = false;
            for (int i = 0; i < 120 && !token.IsCancellationRequested; i++)
            {
                bool proceed = await Dispatcher.UIThread.InvokeAsync(() =>
                    _networkStatus == NetworkReachability.Offline && _processManager?.IsRunning == true);
                if (!proceed)
                {
                    return;
                }

                if (_isCoreActionProcessing)
                {
                    try
                    {
                        await Task.Delay(250, token);
                    }
                    catch (OperationCanceledException)
                    {
                        return;
                    }

                    continue;
                }

                if (!didLog)
                {
                    didLog = true;
                    await Dispatcher.UIThread.InvokeAsync(() => AppendLog(L("log.network.offline_auto_stop")));
                }

                await Dispatcher.UIThread.InvokeAsync(async () =>
                {
                    try
                    {
                        if (_processManager?.IsRunning == true)
                        {
                            await _processManager.StopAsync();
                        }
                    }
                    catch (Exception error) when (error is not OperationCanceledException)
                    {
                        AppendLog(L("log.core.stop_failed", error.Message));
                    }
                });

                try
                {
                    await Task.Delay(250, token);
                }
                catch (OperationCanceledException)
                {
                    return;
                }
            }
        }, token);
    }

    /// <summary>恢复→三段式状态机（源：scheduleAutoStartForNetworkRecoveryIfNeeded；远程不触发）。</summary>
    private void ScheduleAutoStartForNetworkRecovery()
    {
        if (_remoteStore?.IsRemoteTarget == true || !_shouldResumeCoreAfterNetworkRecovery)
        {
            return;
        }

        CancelNetworkAutoStop();
        CancelNetworkAutoStart();
        _networkAutoStartCts = new CancellationTokenSource();
        CancellationToken token = _networkAutoStartCts.Token;
        var machine = new NetworkRecoveryStateMachine();
        var host = new NetworkRecoveryHostAdapter(this, token);

        _ = Task.Run(async () =>
        {
            NetworkRecoveryOutcome outcome = await machine.RunAsync(host, token);
            await Dispatcher.UIThread.InvokeAsync(() =>
            {
                if (outcome is NetworkRecoveryOutcome.Recovered or NetworkRecoveryOutcome.PartialRecovery)
                {
                    RefreshPresentationState();
                }
            });
        }, token);
    }

    /// <summary>W3-5/W6-4：全组测速超时→挂恢复意图并触发三段式。</summary>
    private void TriggerNetworkRecoveryFromLatencyTimeout()
    {
        if (_remoteStore?.IsRemoteTarget == true || _networkAutoStartCts is not null)
        {
            return;
        }

        _shouldResumeCoreAfterNetworkRecovery = true;
        _networkStatus = NetworkReachability.Online;
        ScheduleAutoStartForNetworkRecovery();
    }

    /// <summary>W3-4：启动失败→挂恢复意图排队三段式（startAttempts≥5 由状态机清意图）。</summary>
    private void QueueStartupFailureRecovery()
    {
        // 恢复机已在跑（其 StartCore 失败会再入此钩子）→不重复排队，重试由状态机 startAttempts 承担
        if (_remoteStore?.IsRemoteTarget == true || _networkAutoStartCts is not null)
        {
            return;
        }

        _shouldResumeCoreAfterNetworkRecovery = true;
        ScheduleAutoStartForNetworkRecovery();
    }

    private void CancelNetworkAutoStop()
    {
        _networkAutoStopCts?.Cancel();
        _networkAutoStopCts?.Dispose();
        _networkAutoStopCts = null;
    }

    private void CancelNetworkAutoStart()
    {
        _networkAutoStartCts?.Cancel();
        _networkAutoStartCts?.Dispose();
        _networkAutoStartCts = null;
    }

    private void DisposeNetworkRecovery()
    {
        if (_networkRecoveryWired)
        {
            NetworkChange.NetworkAvailabilityChanged -= OnNetworkAvailabilityChanged;
            _networkRecoveryWired = false;
        }

        CancelNetworkAutoStop();
        CancelNetworkAutoStart();
    }

    /// <summary>三段式宿主适配（App 动作映射；UI 触碰经 Dispatcher 编组）。</summary>
    private sealed class NetworkRecoveryHostAdapter : INetworkRecoveryHost
    {
        private readonly AppHost _host;
        private readonly CancellationToken _token;

        public NetworkRecoveryHostAdapter(AppHost host, CancellationToken token)
        {
            _host = host;
            _token = token;
        }

        public bool CanResume =>
            !_token.IsCancellationRequested
            && _host._networkStatus == NetworkReachability.Online
            && _host._shouldResumeCoreAfterNetworkRecovery
            && _host._remoteStore?.IsRemoteTarget != true;

        public bool IsRuntimeRunning => _host._processManager?.IsRunning == true;
        public bool IsCoreActionProcessing => _host._isCoreActionProcessing || _host._isSwitchingMachine;
        public bool ProviderRefreshFailed { get; private set; }

        public void ClearResumeIntent() => _host._shouldResumeCoreAfterNetworkRecovery = false;
        public void Log(string level, string messageKey) =>
            Dispatcher.UIThread.Post(() => _host.AppendLog(L(messageKey)));

        public Task<bool> ProbeInternetAsync(CancellationToken cancellationToken) =>
            NetworkRecoveryProbe.CanReachInternetAsync(null, cancellationToken);

        public async Task StartCoreAsync(CancellationToken cancellationToken) =>
            await Dispatcher.UIThread.InvokeAsync(() => _host.StartCoreAtStartupAsync());

        public async Task<bool> VerifyCoreConnectivityAsync(CancellationToken cancellationToken)
        {
            foreach (string endpoint in NetworkRecoveryProbe.Endpoints)
            {
                if (!CanResume || _host._apiClient is not { } client)
                {
                    return false;
                }

                try
                {
                    DelayMeasurement delay = await client
                        .RequestAsync<DelayMeasurement>(MihomoEndpoint.ProxyDelay("DIRECT", endpoint, 3000), cancellationToken)
                        .ConfigureAwait(false);
                    if (delay.Value is > 0)
                    {
                        return true;
                    }
                }
                catch (MihomoApiException error) when (error.StatusCode == 404)
                {
                    // 旧控制器无 delay 端点：回退直连探测
                    return await NetworkRecoveryProbe.CanReachInternetAsync(null, cancellationToken).ConfigureAwait(false);
                }
                catch (Exception error) when (error is not OperationCanceledException)
                {
                    // 换下一端点
                }
            }

            return false;
        }

        public async Task<RecoveredCoreRefresh?> RefreshRecoveredCoreAsync(bool refreshProviders, CancellationToken cancellationToken)
        {
            return await Dispatcher.UIThread.InvokeAsync(async () =>
            {
                if (!CanResume || _host._proxyBoard is null)
                {
                    return (RecoveredCoreRefresh?)null;
                }

                bool providerFailed = false;
                if (refreshProviders)
                {
                    _host.ResumePollingAndStreamsAfterRecovery();
                    try
                    {
                        await _host._proxyBoard.UpdateAllProvidersAsync(cancellationToken);
                    }
                    catch (Exception error) when (error is not OperationCanceledException)
                    {
                        providerFailed = true;
                    }

                    await _host.RefreshProxyBoardAsync();
                }

                bool allTimedOut = await _host.TestAllGroupsCoreAsync();
                ProviderRefreshFailed = providerFailed;
                return (RecoveredCoreRefresh?)new RecoveredCoreRefresh(allTimedOut, providerFailed);
            });
        }
    }

    /// <summary>恢复③：重启轮询与四流（不重建凭据／不清数据；本机恢复语义）。</summary>
    private void ResumePollingAndStreamsAfterRecovery()
    {
        if (_poller is null)
        {
            StartApiPolling();
        }
        else
        {
            _poller.Start();
        }

        StartTrafficStream();
        StartMemoryStream();
        StartConnectionsStream();
        StartLogsStream();
    }
}
