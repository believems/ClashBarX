using ClashBarX.Core.Mihomo;
using ClashBarX.Core.L10n;
using ClashBarX.Core.Models;
using ClashBarX.Core.Proxies;

namespace ClashBarX.Core.ProxyGuard;

/// <summary>最近一次探测结果（源：ProxyGuardProbeOutcome——供设置页反馈行显示）。</summary>
public enum ProxyGuardProbeOutcome
{
    Reachable,
    Failed,
}

public sealed record ProxyGuardProbeState(ProxyGuardProbeOutcome Outcome, int ConsecutiveFailures);

/// <summary>
/// 恢复结果通知（源：proxyGuardDidRecover / proxyGuardRecoveryDidFail 的通知数据）：
/// 成功带中断分钟数与切换去向（无切换为 null），用尽带重试轮数——供 App 侧托盘通知。
/// </summary>
public sealed record ProxyGuardRecoveryNotice(
    bool Succeeded,
    int OutageMinutes,
    string? SwitchGroup,
    string? SwitchTarget,
    int RetryRounds);

/// <summary>
/// 自动代理守护（源：AppViewModel+ProxyGuard.swift 逐行对照）。
/// 周期性经当前混合端口探测外网连通性，连续 3 次失败后按「组内切换 → 订阅自愈」恢复：
/// 组内切换 = 对每个 Selector 组测速，当前节点不可用而组内有可用节点时切换到最快；
/// 全部组无可用节点时更新全部代理提供者（订阅自愈），3 秒后重测再切换。
/// 探测/延迟/组测速均注入可测；事件回调来自后台线程，UI 侧自行编组。
/// </summary>
public sealed class ProxyGuardService : IDisposable
{
    public const int FailureThreshold = 3;
    public const string DefaultProbeUrl = "https://www.gstatic.com/generate_204";
    public const int MinimumIntervalSeconds = 30;
    public const int DefaultHealthcheckTimeoutMilliseconds = 5000;

    /// <summary>CLI 触发参数（源：cliTriggerArgument = "--proxy-guard"）。</summary>
    public const string CliTriggerArgument = "--proxy-guard";

    /// <summary>拨号错误激增的滑动窗口 / 阈值 / 触发后冷却（源：ProxyGuardConstants）。</summary>
    public static readonly TimeSpan DialErrorWindow = TimeSpan.FromSeconds(60);
    public const int DialErrorThreshold = 8;
    public static readonly TimeSpan DialErrorTriggerCooldown = TimeSpan.FromSeconds(60);

    /// <summary>订阅自愈后等待节点就绪的轮询间隔与总时限（源：providerReadiness*）。</summary>
    public static readonly TimeSpan ProviderReadinessPollInterval = TimeSpan.FromSeconds(5);
    public static readonly TimeSpan ProviderReadinessTimeout = TimeSpan.FromSeconds(60);

    /// <summary>跨组候选里对子组链路单独测速的数量上限（节点走组测速结果，不占此额度）。</summary>
    public const int MaxSubGroupProbes = 6;

    /// <summary>恢复失败的快速重试上限轮数（用尽后回周期模式并发失败通知）。</summary>
    public const int MaxRecoveryRetryRounds = 5;

    private readonly IMihomoApiClient _client;
    private readonly Func<CancellationToken, Task<bool>> _probeAsync;
    private readonly Func<int> _intervalSecondsProvider;
    private readonly Func<bool> _canProbe;
    private readonly Func<TimeSpan, CancellationToken, Task> _delay;

    private readonly object _gate = new();
    /// <summary>探测串行化门（源：Swift 的 MainActor——立即检查与循环探测不并发）。</summary>
    private readonly SemaphoreSlim _probeGate = new(1, 1);
    private CancellationTokenSource? _loopCancellation;
    private Task? _loopTask;
    private int _consecutiveFailures;
    private bool _recoveryInFlight;
    private DateTimeOffset? _firstFailureAt;
    private bool _recoveryRetryPending;
    private int _recoveryRetryCount;
    private List<DateTimeOffset> _dialErrorTimestamps = new();
    private DateTimeOffset? _lastDialErrorTriggerAt;

    public ProxyGuardService(
        IMihomoApiClient client,
        Func<CancellationToken, Task<bool>> probeAsync,
        Func<int> intervalSecondsProvider,
        Func<bool> canProbe,
        Func<TimeSpan, CancellationToken, Task>? delay = null)
    {
        _client = client;
        _probeAsync = probeAsync;
        _intervalSecondsProvider = intervalSecondsProvider;
        _canProbe = canProbe;
        _delay = delay ?? DefaultDelay;
    }

    /// <summary>探测结束（含恢复流程的复测）；UI 反馈行与计数展示用。</summary>
    public event Action<ProxyGuardProbeState>? ProbeCompleted;

    /// <summary>守护日志（level: info/warning/error；源：appendLog 系列）。</summary>
    public event Action<string, string>? Logged;

    /// <summary>恢复结果（成功或快速重试用尽）——App 侧托盘通知用。</summary>
    public event Action<ProxyGuardRecoveryNotice>? RecoveryCompleted;

    public bool IsRunning => _loopTask is { IsCompleted: false };

    public bool IsProbing { get; private set; }

    /// <summary>失败计数快照（设置页反馈行）。</summary>
    public int ConsecutiveFailures
    {
        get
        {
            lock (_gate)
            {
                return _consecutiveFailures;
            }
        }
    }

    /// <summary>
    /// 启动守护循环（幂等；源：startProxyGuardIfNeeded）。<paramref name="probeImmediately"/>
    /// 为 CLI 触发的首启语义：先立即探一次再进入周期循环。
    /// </summary>
    public void Start(bool probeImmediately = false)
    {
        lock (_gate)
        {
            if (IsRunning)
            {
                return;
            }

            ResetFailureState();
            _loopCancellation = new CancellationTokenSource();
            CancellationToken token = _loopCancellation.Token;
            _loopTask = Task.Run(() => GuardLoopAsync(probeImmediately, token), token);
        }

        Logged?.Invoke("info", CoreL10n.T("log.guard.started"));
    }

    public void Stop()
    {
        lock (_gate)
        {
            if (_loopCancellation is null)
            {
                return;
            }

            _loopCancellation.Cancel();
            _loopCancellation.Dispose();
            _loopCancellation = null;
            _loopTask = null;
            ResetFailureState();
        }
    }

    /// <summary>外部触发的立即探测（「立即检查」按钮与 CLI 命名事件；源：分布式通知分支）。</summary>
    public async Task<ProxyGuardProbeState> ProbeNowAsync(CancellationToken cancellationToken = default)
    {
        if (!IsRunning)
        {
            return new ProxyGuardProbeState(ProxyGuardProbeOutcome.Failed, ConsecutiveFailures);
        }

        return await ProbeCoreAsync(cancellationToken).ConfigureAwait(false);
    }

    /// <summary>
    /// 内核日志行入口（源：noteProxyGuardKernelDialError）：守护开启时统计「TCP 走代理的拨号
    /// 失败」，60 秒窗口内 ≥ 8 条立即探测一次（只触发探测、以探测结果为准，防误判）；
    /// 触发后 60 秒冷却。来自 WS 日志流回调线程，状态在锁内读写、探测经信号量与循环串行。
    /// </summary>
    public void NoteKernelLogLine(string level, string message)
    {
        CancellationToken token;
        lock (_gate)
        {
            if (_loopCancellation is null || _recoveryInFlight
                || !ProxyGuardKernelDialErrorDetector.IsError(level, message))
            {
                return;
            }

            DateTimeOffset now = DateTimeOffset.Now;
            _dialErrorTimestamps = new List<DateTimeOffset>(
                ProxyGuardDialErrorWindow.Trimmed(_dialErrorTimestamps, now, DialErrorWindow))
            {
                now,
            };

            if (!ProxyGuardDialErrorWindow.ReachedThreshold(_dialErrorTimestamps, DialErrorThreshold))
            {
                return;
            }

            if (_lastDialErrorTriggerAt is { } last && now - last < DialErrorTriggerCooldown)
            {
                return;
            }

            _lastDialErrorTriggerAt = now;
            _dialErrorTimestamps = new List<DateTimeOffset>();
            token = _loopCancellation.Token;
        }

        Logged?.Invoke("info", CoreL10n.T("log.guard.dial_error_triggered"));
        // 立即探测一次（fire-and-forget：探测内部全吞异常并经信号量与循环串行）
        _ = Task.Run(async () =>
        {
            try
            {
                await ProbeCoreAsync(token).ConfigureAwait(false);
            }
            catch (OperationCanceledException)
            {
                // 停止守护时取消：正常
            }
        });
    }

    private async Task GuardLoopAsync(bool probeImmediately, CancellationToken token)
    {
        if (probeImmediately)
        {
            await ProbeCoreAsync(token).ConfigureAwait(false);
            if (token.IsCancellationRequested)
            {
                return;
            }
        }

        while (!token.IsCancellationRequested)
        {
            // 下一跳延迟（源：nextProxyGuardDelay——失败后 10/20 秒快速确认、恢复重试 60 秒优先、
            // 健康时用户周期下限 30s 每轮重读）
            TimeSpan delay = NextDelay();
            try
            {
                await _delay(delay, token).ConfigureAwait(false);
            }
            catch (OperationCanceledException)
            {
                return;
            }

            if (token.IsCancellationRequested)
            {
                return;
            }

            try
            {
                // 恢复失败后的快速重试跳过探测确认，直接再跑一轮恢复（源：循环的 pending 分支）
                if (TakeRecoveryRetryPending())
                {
                    await RecoverAsync(token).ConfigureAwait(false);
                }
                else
                {
                    await ProbeCoreAsync(token).ConfigureAwait(false);
                }
            }
            catch (OperationCanceledException)
            {
                return;
            }
            catch (Exception error)
            {
                // 兜底：探测内部的恢复流程异常已吞，此处防御性保证循环永不 Faulted
                Logged?.Invoke("error", CoreL10n.T("log.guard.loop_error", error.Message));
            }
        }
    }

    /// <summary>下一跳延迟（源：ProxyGuardScheduler.nextDelay）。</summary>
    private TimeSpan NextDelay()
    {
        int failures;
        bool retryPending;
        int interval;
        lock (_gate)
        {
            failures = _consecutiveFailures;
            retryPending = _recoveryRetryPending;
        }

        interval = _intervalSecondsProvider();
        return ProxyGuardScheduler.NextDelay(failures, retryPending, interval);
    }

    /// <summary>取走恢复重试排程标记（消费语义：循环已按 pending 走恢复分支）。</summary>
    private bool TakeRecoveryRetryPending()
    {
        lock (_gate)
        {
            bool pending = _recoveryRetryPending;
            _recoveryRetryPending = false;
            return pending;
        }
    }

    /// <summary>复位失败与重试状态（成功恢复 / 重试用尽 / 停止时调用；源：resetProxyGuardFailureState）。</summary>
    private void ResetFailureState()
    {
        lock (_gate)
        {
            _consecutiveFailures = 0;
            _firstFailureAt = null;
            _recoveryRetryPending = false;
            _recoveryRetryCount = 0;
        }
    }

    /// <summary>
    /// 一次探测并推进失败计数（源：proxyGuardProbe——含恢复触发）。
    /// 经信号量串行（立即检查与循环探测不并发，对齐 Swift 的 MainActor）；
    /// 全流程吞除非取消异常——恢复流程恰运行在网络故障期，内核 API 超时不能杀死守护循环
    /// （源：Swift 恢复路径的 catch 容错语义）。
    /// </summary>
    private async Task<ProxyGuardProbeState> ProbeCoreAsync(CancellationToken token)
    {
        if (!_canProbe())
        {
            return new ProxyGuardProbeState(ProxyGuardProbeOutcome.Failed, ConsecutiveFailures);
        }

        await _probeGate.WaitAsync(token).ConfigureAwait(false);
        IsProbing = true;
        try
        {
            bool reachable = await _probeAsync(token).ConfigureAwait(false);
            int failures;
            string? logLevel = null;
            string? logMessage = null;
            lock (_gate)
            {
                if (reachable)
                {
                    if (_consecutiveFailures > 0)
                    {
                        logLevel = "info";
                        logMessage = CoreL10n.T("log.guard.recovered");
                    }

                    _consecutiveFailures = 0;
                    _firstFailureAt = null;
                }
                else
                {
                    if (_consecutiveFailures == 0)
                    {
                        _firstFailureAt = DateTimeOffset.Now;   // 中断时长起点（源：proxyGuardFirstFailureAt）
                    }

                    _consecutiveFailures++;
                    logLevel = "warning";
                    logMessage = CoreL10n.T("log.guard.probe_failed", _consecutiveFailures, FailureThreshold);
                }

                failures = _consecutiveFailures;
            }

            // 日志回调在锁外触发（订阅方可能_dispatcher 编组，锁内触发外部回调是反模式）
            if (logMessage is not null)
            {
                Logged?.Invoke(logLevel!, logMessage);
            }

            var state = new ProxyGuardProbeState(
                reachable ? ProxyGuardProbeOutcome.Reachable : ProxyGuardProbeOutcome.Failed,
                reachable ? 0 : failures);
            ProbeCompleted?.Invoke(state);
            if (reachable)
            {
                return state;
            }

            if (failures >= FailureThreshold)
            {
                lock (_gate)
                {
                    _consecutiveFailures = 0;   // 恢复流程清零（源：98-101 行）
                }

                await RecoverAsync(token).ConfigureAwait(false);
            }

            return state;
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            // 恢复期间内核 API 超时/错误不杀死循环：记录后由下一周期重试
            Logged?.Invoke("error", CoreL10n.T("log.guard.probe_error", error.Message));
            return new ProxyGuardProbeState(ProxyGuardProbeOutcome.Failed, ConsecutiveFailures);
        }
        finally
        {
            IsProbing = false;
            _probeGate.Release();
        }
    }

    /// <summary>
    /// 恢复 v2（源：proxyGuardRecover）：组内/跨组切换 → 恒测连通（单次抖动场景免掉多余订阅更新）
    /// → 订阅自愈 → 等就绪（轮询 60 秒）→ 再切换 → 再测；失败排程 60 秒快速重试，连续
    /// 5 轮用尽后回周期模式并发失败通知。
    /// </summary>
    private async Task RecoverAsync(CancellationToken token)
    {
        lock (_gate)
        {
            if (_recoveryInFlight)
            {
                return;
            }

            _recoveryInFlight = true;
        }

        try
        {
            Logged?.Invoke("warning", CoreL10n.T("log.guard.recovery_started"));

            // 1) 跨组切换：当前选项坏、组内有活选项（节点或子组）就直接切；没切换但链路
            //    自己恢复（单次抖动）也直接收工（源：切换后不管有没有都测一次）
            (string Group, string Target)? firstSwitch =
                await RecoverBySwitchingWithinGroupsAsync(token).ConfigureAwait(false);
            if (await _probeAsync(token).ConfigureAwait(false))
            {
                await DidRecoverAsync(firstSwitch).ConfigureAwait(false);
                return;
            }

            if (token.IsCancellationRequested)
            {
                return;
            }

            // 2) 订阅自愈：更新全部提供者，轮询等任一 Selector 组出现可用节点再重测切换
            //    （固定 3 秒过早判定是 12-06 事件里假阴性的来源）
            await UpdateAllProxyProvidersAsync(token).ConfigureAwait(false);
            await WaitForProvidersToBecomeUsableAsync(token).ConfigureAwait(false);

            (string Group, string Target)? secondSwitch =
                await RecoverBySwitchingWithinGroupsAsync(token).ConfigureAwait(false);
            if (await _probeAsync(token).ConfigureAwait(false))
            {
                await DidRecoverAsync(secondSwitch).ConfigureAwait(false);
            }
            else
            {
                RecoveryDidFail();
            }
        }
        finally
        {
            lock (_gate)
            {
                _recoveryInFlight = false;
            }
        }
    }

    /// <summary>恢复成功收尾（源：proxyGuardDidRecover——复位 + recovered 日志 + 成功通知）。</summary>
    private async Task DidRecoverAsync((string Group, string Target)? switchTarget)
    {
        int outageMinutes = OutageMinutes();
        ResetFailureState();
        Logged?.Invoke("info", CoreL10n.T("log.guard.recovered"));
        RecoveryCompleted?.Invoke(new ProxyGuardRecoveryNotice(
            Succeeded: true,
            OutageMinutes: outageMinutes,
            SwitchGroup: switchTarget?.Group,
            SwitchTarget: switchTarget?.Target,
            RetryRounds: 0));
    }

    /// <summary>恢复失败排程（源：proxyGuardRecoveryDidFail——60 秒快速重试，5 轮用尽回周期 + 通知）。</summary>
    private void RecoveryDidFail()
    {
        int retryCount;
        lock (_gate)
        {
            _recoveryRetryCount++;
            retryCount = _recoveryRetryCount;
            if (retryCount < MaxRecoveryRetryRounds)
            {
                _recoveryRetryPending = true;
            }
        }

        if (retryCount < MaxRecoveryRetryRounds)
        {
            Logged?.Invoke("error", CoreL10n.T(
                "log.guard.recovery_retry_scheduled", ProxyGuardScheduler.RecoveryRetryDelaySeconds));
            return;
        }

        ResetFailureState();
        Logged?.Invoke("error", CoreL10n.T("log.guard.recovery_failed", MaxRecoveryRetryRounds));
        RecoveryCompleted?.Invoke(new ProxyGuardRecoveryNotice(
            Succeeded: false,
            OutageMinutes: 0,
            SwitchGroup: null,
            SwitchTarget: null,
            RetryRounds: MaxRecoveryRetryRounds));
    }

    /// <summary>中断分钟数（恢复成功时刻 − 首次失败时刻，下限 1；源：outageMinutes）。</summary>
    private int OutageMinutes()
    {
        lock (_gate)
        {
            if (_firstFailureAt is not { } first)
            {
                return 0;
            }

            return Math.Max(1, (int)(DateTimeOffset.Now - first).TotalMinutes);
        }
    }

    /// <summary>
    /// 对每个 Selector 组：当前选项不可用而组内有可用选项（节点或子组）时切换到最快的一个
    /// （源：recoverBySwitchingWithinGroups v2）。节点候选用组测速结果（订阅 provider 节点走
    /// /proxies/{name}/delay 会 404）；子组候选（不在结果里）单独测当前链路、数量封顶。
    /// 返回最后一次切换；无切换返回 null。
    /// </summary>
    private async Task<(string Group, string Target)?> RecoverBySwitchingWithinGroupsAsync(CancellationToken token)
    {
        (string Group, string Target)? lastSwitch = null;

        ProxyGroupsResponse response = await _client
            .RequestAsync<ProxyGroupsResponse>(MihomoEndpoint.Proxies(), token)
            .ConfigureAwait(false);

        // 仅按 type 过滤（源：Swift 的 type.contains("selector")——不预筛成员，空组交给测速容错）
        IEnumerable<ProxyGroup> selectorGroups = response.Proxies.Values
            .Where(proxy => (proxy.Type ?? string.Empty).ToLowerInvariant().Contains("selector"));

        foreach (ProxyGroup group in selectorGroups)
        {
            string? current = group.Now;
            if (string.IsNullOrEmpty(current))
            {
                continue;
            }

            GroupDelayMeasurement? results = await MeasureGroupDelaysAsync(group, token).ConfigureAwait(false);
            if (results is null)
            {
                continue;
            }

            // 当前选项可用则不动：节点看组测速结果；不在结果里的（子组）单独测链路
            if (await ProxyGuardRecoveryPlanner.IsOptionUsableAsync(
                    current, results.Values, name => MeasureProxyDelayAsync(group, name, token))
                    .ConfigureAwait(false))
            {
                continue;
            }

            ProxyGuardRecoveryPlanner.OptionCandidate? best = await ProxyGuardRecoveryPlanner.BestUsableOptionAsync(
                group.All,
                current,
                results.Values,
                MaxSubGroupProbes,
                name => MeasureProxyDelayAsync(group, name, token)).ConfigureAwait(false);
            if (best is null)
            {
                continue;
            }

            await _client.RequestNoResponseAsync(
                MihomoEndpoint.SwitchProxy(group.Name, best.Name), token).ConfigureAwait(false);
            Logged?.Invoke("info", CoreL10n.T("log.guard.switched_node", group.Name, best.Name, best.DelayMilliseconds));
            lastSwitch = (group.Name, best.Name);
        }

        return lastSwitch;
    }

    /// <summary>单选项（子组）链路测速（源：measureProxyDelay——失败/超时返回 null）。</summary>
    private async Task<int?> MeasureProxyDelayAsync(ProxyGroup group, string name, CancellationToken token)
    {
        string testUrl = group.TestUrl ?? DefaultProbeUrl;
        int timeout = group.Timeout is int value and > 0 ? value : DefaultHealthcheckTimeoutMilliseconds;
        try
        {
            DelayMeasurement measurement = await _client.RequestAsync<DelayMeasurement>(
                MihomoEndpoint.ProxyDelay(name, testUrl, timeout), token).ConfigureAwait(false);
            return measurement.Value;
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            return null;
        }
    }

    /// <summary>
    /// 订阅自愈后轮询等待任一 Selector 组出现可用节点（最多 60 秒；源：waitForProxyProvidersToBecomeUsable）：
    /// 更新刚落地、节点未就绪时过早判定恢复失败，是 12-06 凌晨断网事件里假阴性的来源。
    /// 轮数与墙钟双上限（60/5 = 12 轮）——零延迟注入的测试驱动下墙钟不走，靠轮数封顶退出。
    /// </summary>
    private async Task WaitForProvidersToBecomeUsableAsync(CancellationToken token)
    {
        DateTimeOffset deadline = DateTimeOffset.Now + ProviderReadinessTimeout;
        int maxPolls = (int)Math.Ceiling(ProviderReadinessTimeout / ProviderReadinessPollInterval);
        for (int poll = 0; poll < maxPolls && DateTimeOffset.Now < deadline; poll++)
        {
            try
            {
                await _delay(ProviderReadinessPollInterval, token).ConfigureAwait(false);
            }
            catch (OperationCanceledException)
            {
                return;
            }

            if (token.IsCancellationRequested)
            {
                return;
            }

            try
            {
                ProxyGroupsResponse response = await _client
                    .RequestAsync<ProxyGroupsResponse>(MihomoEndpoint.Proxies(), token)
                    .ConfigureAwait(false);
                ProxyGroup? group = response.Proxies.Values
                    .FirstOrDefault(proxy => (proxy.Type ?? string.Empty).ToLowerInvariant().Contains("selector"));
                if (group is null)
                {
                    continue;
                }

                GroupDelayMeasurement? results = await MeasureGroupDelaysAsync(group, token).ConfigureAwait(false);
                if (results is not null && results.Values.Values.Any(delay => delay > 0))
                {
                    return;
                }
            }
            catch (Exception error) when (error is not OperationCanceledException)
            {
                // 轮询期拉取失败继续等（源：measureGroupDelays 的 catch 容错）
                Logged?.Invoke("warning", CoreL10n.T("log.guard.providers_fetch_failed", error.Message));
            }
        }
    }

    /// <summary>组测速（源：measureGroupDelays——直接请求内核，不经 UI 延迟状态）。</summary>
    private async Task<GroupDelayMeasurement?> MeasureGroupDelaysAsync(ProxyGroup group, CancellationToken token)
    {
        string testUrl = group.TestUrl ?? DefaultProbeUrl;
        int timeout = group.Timeout is int value and > 0 ? value : DefaultHealthcheckTimeoutMilliseconds;
        try
        {
            return await _client.RequestAsync<GroupDelayMeasurement>(
                MihomoEndpoint.GroupDelay(group.Name, testUrl, timeout), token).ConfigureAwait(false);
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            return null;   // 组测速失败跳过该组（源：catch { return nil }）
        }
    }

    /// <summary>更新全部代理提供者（订阅自愈；源：updateAllProxyProvidersForRecovery）。</summary>
    private async Task UpdateAllProxyProvidersAsync(CancellationToken token)
    {
        ProviderSummary? providers;
        try
        {
            providers = await _client.RequestAsync<ProviderSummary>(
                MihomoEndpoint.ProxyProviders(), token).ConfigureAwait(false);
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            Logged?.Invoke("warning", CoreL10n.T("log.guard.providers_fetch_failed", error.Message));
            return;
        }

        List<string> names = providers.Providers.Keys.OrderBy(name => name, StringComparer.Ordinal).ToList();
        if (names.Count == 0)
        {
            return;
        }

        Logged?.Invoke("info", CoreL10n.T("log.guard.self_heal_all", names.Count));
        foreach (string name in names)
        {
            try
            {
                await _client.RequestNoResponseAsync(
                    MihomoEndpoint.UpdateProxyProvider(name), token).ConfigureAwait(false);
            }
            catch (Exception error) when (error is not OperationCanceledException)
            {
                Logged?.Invoke("warning", CoreL10n.T("log.guard.self_heal_failed", name, error.Message));
            }
        }
    }

    private static Task DefaultDelay(TimeSpan delay, CancellationToken token) => Task.Delay(delay, token);

    public void Dispose()
    {
        Stop();
        _probeGate.Dispose();
    }
}
