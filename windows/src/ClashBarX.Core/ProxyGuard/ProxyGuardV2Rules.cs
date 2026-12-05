namespace ClashBarX.Core.ProxyGuard;

/// <summary>
/// 内核日志里「TCP 走代理的拨号失败」识别（源：ProxyGuardKernelDialErrorDetector——纯逻辑，供测试）。
/// 直连的拨号失败不代表代理链路故障，DIRECT 出口的显示名随配置而异，两种形态都排除；
/// UDP 的 dial 失败不计（节点不支持 UDP 是常态噪音，12-06 事件里 358 条 warning 几乎全是它）。
/// </summary>
public static class ProxyGuardKernelDialErrorDetector
{
    public static bool IsError(string level, string message)
    {
        string lower = level.ToLowerInvariant();
        if (lower is not ("warning" or "error"))
        {
            return false;
        }

        if (!message.Contains("[TCP] dial", StringComparison.Ordinal)
            || !message.Contains("error:", StringComparison.Ordinal))
        {
            return false;
        }

        return !message.Contains("dial 直接连接", StringComparison.Ordinal)
            && !message.Contains("dial DIRECT", StringComparison.Ordinal);
    }
}

/// <summary>拨号错误滑动窗口（源：ProxyGuardDialErrorWindow——纯逻辑，供测试）。</summary>
public static class ProxyGuardDialErrorWindow
{
    public static IReadOnlyList<DateTimeOffset> Trimmed(IReadOnlyList<DateTimeOffset> timestamps, DateTimeOffset now, TimeSpan window)
    {
        var kept = new List<DateTimeOffset>(timestamps.Count);
        foreach (DateTimeOffset stamp in timestamps)
        {
            if (now - stamp <= window)
            {
                kept.Add(stamp);
            }
        }

        return kept;
    }

    public static bool ReachedThreshold(IReadOnlyList<DateTimeOffset> timestamps, int threshold) =>
        timestamps.Count >= threshold;
}

/// <summary>探测循环的下一跳延迟（源：ProxyGuardScheduler——纯逻辑，供测试）。</summary>
public static class ProxyGuardScheduler
{
    /// <summary>快速失败确认间隔（秒）：第 1/2 次失败后 10/20 秒复测。</summary>
    public static readonly int[] QuickConfirmDelays = { 10, 20 };

    /// <summary>恢复失败后的快速重试间隔（秒）。</summary>
    public const int RecoveryRetryDelaySeconds = 60;

    public static TimeSpan NextDelay(int consecutiveFailures, bool recoveryRetryPending, int configuredIntervalSeconds)
    {
        if (recoveryRetryPending)
        {
            return TimeSpan.FromSeconds(RecoveryRetryDelaySeconds);
        }

        int intervalSeconds = Math.Max(ProxyGuardService.MinimumIntervalSeconds, configuredIntervalSeconds);
        if (consecutiveFailures <= 0)
        {
            return TimeSpan.FromSeconds(intervalSeconds);
        }

        // 快速间隔不超过用户周期（源：min(quickConfirmDelays[index], interval)）
        int index = Math.Min(consecutiveFailures, QuickConfirmDelays.Length) - 1;
        return TimeSpan.FromSeconds(Math.Min(QuickConfirmDelays[index], intervalSeconds));
    }
}

/// <summary>恢复切换的选项决策（源：ProxyGuardRecoveryPlanner——子组链路测速经委托注入，供测试）。</summary>
public static class ProxyGuardRecoveryPlanner
{
    /// <summary>候选选项（组名与测得的链路延迟）。</summary>
    public sealed record OptionCandidate(string Name, int DelayMilliseconds);

    /// <summary>
    /// 选项是否可用：节点看组测速结果（&gt;0 为可用；订阅 provider 节点走 /proxies/{name}/delay 会 404，
    /// 不能单链路测）；不在结果里的选项按子组处理，由注入的链路测速决定。
    /// </summary>
    public static async Task<bool> IsOptionUsableAsync(
        string option, IReadOnlyDictionary<string, int> nodeDelays, Func<string, Task<int?>> probeOption)
    {
        if (nodeDelays.TryGetValue(option, out int delay))
        {
            return delay > 0;
        }

        return await probeOption(option).ConfigureAwait(false) is { } probed && probed > 0;
    }

    /// <summary>组内（排除当前选项）选最快可用选项：节点用组测速结果；子组单独测链路，数量封顶。</summary>
    public static async Task<OptionCandidate?> BestUsableOptionAsync(
        IReadOnlyList<string> options,
        string current,
        IReadOnlyDictionary<string, int> nodeDelays,
        int maxSubGroupProbes,
        Func<string, Task<int?>> probeOption)
    {
        OptionCandidate? best = null;
        int subGroupProbes = 0;
        foreach (string option in options)
        {
            if (option == current)
            {
                continue;
            }

            if (nodeDelays.TryGetValue(option, out int delay))
            {
                if (delay > 0 && (best is null || delay < best.DelayMilliseconds))
                {
                    best = new OptionCandidate(option, delay);
                }

                continue;
            }

            if (subGroupProbes >= maxSubGroupProbes)
            {
                continue;
            }

            subGroupProbes++;
            if (await probeOption(option).ConfigureAwait(false) is { } probed && probed > 0
                && (best is null || probed < best.DelayMilliseconds))
            {
                best = new OptionCandidate(option, probed);
            }
        }

        return best;
    }
}
