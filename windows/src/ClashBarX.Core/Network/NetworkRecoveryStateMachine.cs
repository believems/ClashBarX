namespace ClashBarX.Core.Network;

/// <summary>W3 三段式恢复宿主回调（App 层实现，测试用假宿主）。CanResume 封装
/// 「online && 恢复意图 && !远程 && !取消」；终态时由状态机调 ClearResumeIntent 清意图。</summary>
public interface INetworkRecoveryHost
{
    bool CanResume { get; }
    bool IsRuntimeRunning { get; }
    bool IsCoreActionProcessing { get; }
    bool ProviderRefreshFailed { get; }
    void ClearResumeIntent();
    void Log(string level, string messageKey);
    Task<bool> ProbeInternetAsync(CancellationToken cancellationToken);
    Task StartCoreAsync(CancellationToken cancellationToken);
    Task<bool> VerifyCoreConnectivityAsync(CancellationToken cancellationToken);
    /// <summary>③providers 刷新＋全组测速；被取代（世代/取消）返回 null。</summary>
    Task<RecoveredCoreRefresh?> RefreshRecoveredCoreAsync(bool refreshProviders, CancellationToken cancellationToken);
}

/// <summary>③阶段结果：全组超时／provider 刷新失败（驱动 failedBatches 计数）。</summary>
public sealed record RecoveredCoreRefresh(bool AllTimedOut, bool ProviderFailed);

/// <summary>三段式终态（对齐 Mac：recovered／partial_recovery／启动≥5 放弃／取消）。</summary>
public enum NetworkRecoveryOutcome
{
    Recovered,
    PartialRecovery,
    StartAttemptsExhausted,
    Cancelled,
}

/// <summary>
/// v1.4.0 W3 网络恢复三段式状态机（源：AppViewModel+NetworkMonitoring.swift
/// scheduleAutoStartForNetworkRecoveryIfNeeded／waitForInternetBeforeRecovery）：
/// ①直连探测（指数退避 1→30s）→②核内 DIRECT 验证（退避 1→30s）→③providers＋全组测速；
/// 3 批失败后直连复验再落 partial_recovery 终态；启动失败 ≥5 次清意图，永不无限重试。
/// 延迟走注入函数（测试 ManualDelayController 确定性放行）。
/// </summary>
public sealed class NetworkRecoveryStateMachine
{
    private readonly Func<TimeSpan, CancellationToken, Task> _delayAsync;

    /// <summary>延迟函数注入（测试 ManualDelayController.AsFunc()；默认 Task.Delay）。</summary>
    public NetworkRecoveryStateMachine(Func<TimeSpan, CancellationToken, Task>? delayAsync = null) =>
        _delayAsync = delayAsync ?? (static (delay, token) => Task.Delay(delay, token));

    public async Task<NetworkRecoveryOutcome> RunAsync(INetworkRecoveryHost host, CancellationToken cancellationToken)
    {
        int retrySeconds = 1;
        int startAttempts = 0;
        int failedBatches = 0;

        while (host.CanResume && !cancellationToken.IsCancellationRequested)
        {
            if (!await WaitForInternetBeforeRecoveryAsync(host, cancellationToken).ConfigureAwait(false))
            {
                return NetworkRecoveryOutcome.Cancelled;
            }

            if (!host.IsRuntimeRunning)
            {
                host.Log("info", "log.network.online_auto_start");
                await host.StartCoreAsync(cancellationToken).ConfigureAwait(false);
                if (!host.CanResume)
                {
                    return NetworkRecoveryOutcome.Cancelled;
                }
            }

            if (host.IsRuntimeRunning)
            {
                bool connected = await host.VerifyCoreConnectivityAsync(cancellationToken).ConfigureAwait(false);
                if (!host.CanResume)
                {
                    return NetworkRecoveryOutcome.Cancelled;
                }

                if (host.IsCoreActionProcessing)
                {
                    continue;
                }

                if (!connected)
                {
                    failedBatches = 0;
                    if (retrySeconds == 1)
                    {
                        host.Log("warning", "log.network.waiting_for_core");
                    }

                    await DelayAsync(TimeSpan.FromSeconds(retrySeconds), cancellationToken).ConfigureAwait(false);
                    retrySeconds = Math.Min(30, retrySeconds * 2);
                    continue;
                }

                bool refreshProviders = failedBatches == 0 || host.ProviderRefreshFailed;
                RecoveredCoreRefresh? refresh = await host
                    .RefreshRecoveredCoreAsync(refreshProviders, cancellationToken).ConfigureAwait(false);
                if (refresh is null)
                {
                    continue;   // 被取代
                }

                if (refresh.AllTimedOut || refresh.ProviderFailed)
                {
                    failedBatches += 1;
                    if (failedBatches < 3)
                    {
                        await DelayAsync(TimeSpan.FromSeconds(1 << failedBatches), cancellationToken).ConfigureAwait(false);
                        continue;
                    }

                    // 健康链路上坏订阅不得引发无限重启：直连复验再放行 partial_recovery
                    if (!await host.VerifyCoreConnectivityAsync(cancellationToken).ConfigureAwait(false))
                    {
                        failedBatches = 0;
                        continue;
                    }

                    if (!host.CanResume)
                    {
                        return NetworkRecoveryOutcome.Cancelled;
                    }

                    host.Log("warning", "log.network.partial_recovery");
                    host.ClearResumeIntent();
                    return NetworkRecoveryOutcome.PartialRecovery;
                }

                if (!host.CanResume)
                {
                    return NetworkRecoveryOutcome.Cancelled;
                }

                host.ClearResumeIntent();
                return NetworkRecoveryOutcome.Recovered;
            }

            // 启动失败独立计数（与等待路由的时间解耦）
            startAttempts += 1;
            if (startAttempts >= 5)
            {
                host.ClearResumeIntent();
                return NetworkRecoveryOutcome.StartAttemptsExhausted;
            }

            await DelayAsync(TimeSpan.FromSeconds(1 << startAttempts), cancellationToken).ConfigureAwait(false);
        }

        return NetworkRecoveryOutcome.Cancelled;
    }

    private async Task<bool> WaitForInternetBeforeRecoveryAsync(INetworkRecoveryHost host, CancellationToken cancellationToken)
    {
        int seconds = 1;
        while (host.CanResume && !cancellationToken.IsCancellationRequested)
        {
            if (await host.ProbeInternetAsync(cancellationToken).ConfigureAwait(false))
            {
                while (host.CanResume && host.IsCoreActionProcessing)
                {
                    await DelayAsync(TimeSpan.FromMilliseconds(250), cancellationToken).ConfigureAwait(false);
                }

                return host.CanResume;
            }

            if (!host.CanResume)
            {
                return false;
            }

            if (seconds == 1)
            {
                host.Log("warning", "log.network.waiting_for_internet");
            }

            await DelayAsync(TimeSpan.FromSeconds(seconds), cancellationToken).ConfigureAwait(false);
            seconds = Math.Min(30, seconds * 2);
        }

        return false;
    }

    private async Task DelayAsync(TimeSpan delay, CancellationToken cancellationToken)
    {
        try
        {
            await _delayAsync(delay, cancellationToken).ConfigureAwait(false);
        }
        catch (OperationCanceledException)
        {
            // 取消＝时间流逝被打断（源：try? await Task.sleep）；循环条件复检后落 Cancelled
        }
    }
}
