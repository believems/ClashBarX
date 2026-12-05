using ClashBarX.Core.ProxyGuard;

namespace ClashBarX.Core.Tests.ProxyGuard;

/// <summary>
/// 代理守护 v2 纯逻辑规格（对齐 Mac ProxyGuardV2Tests 16 用例口径）：拨号错误识别 /
/// 滑动窗口 / 调度延迟 / 跨组候选决策。真实日志样本取自 12-06 断网事件复盘。
/// </summary>
public class ProxyGuardV2RulesTests
{
    // ---- KernelDialErrorDetector ----

    [Fact]
    public void 拨号识别接受TCP走代理的失败()
    {
        string message = "[TCP] dial 代理连接 (match Match) 198.18.0.0:51485 --> example.com:443 "
            + "error: dial tcp 203.0.113.7:443: connect timeout";
        Assert.True(ProxyGuardKernelDialErrorDetector.IsError("warning", message));
    }

    [Fact]
    public void 拨号识别忽略UDP失败()
    {
        string message = "[UDP] dial 代理连接 (match SubRules/(RULE-SET,proxy-lite)) "
            + "198.18.0.0:58057(limactl) --> ntp.ubuntu.com:123 error: proxy does not support UDP";
        Assert.False(ProxyGuardKernelDialErrorDetector.IsError("warning", message));
    }

    [Fact]
    public void 拨号识别忽略直连失败两种形态()
    {
        string localized = "[TCP] dial 直接连接 (match RuleSet/direct_ip) 198.18.0.0:57623(x) "
            + "--> 223.5.5.5:443 error: dial tcp 223.5.5.5:443: operation was canceled";
        Assert.False(ProxyGuardKernelDialErrorDetector.IsError("warning", localized));

        string plain = "[TCP] dial DIRECT 198.18.0.0:57623 --> 223.5.5.5:443 error: dial tcp 223.5.5.5:443: i/o timeout";
        Assert.False(ProxyGuardKernelDialErrorDetector.IsError("warning", plain));
    }

    [Fact]
    public void 拨号识别忽略info级流量行()
    {
        string message = "[TCP] 198.18.0.0:12345 --> example.com:443 match Match using 代理连接[香港aw2]";
        Assert.False(ProxyGuardKernelDialErrorDetector.IsError("info", message));
    }

    // ---- DialErrorWindow ----

    [Fact]
    public void 窗口丢弃过期条目()
    {
        DateTimeOffset now = DateTimeOffset.Now;
        DateTimeOffset old = now.AddSeconds(-61);
        DateTimeOffset recent = now.AddSeconds(-30);

        IReadOnlyList<DateTimeOffset> trimmed =
            ProxyGuardDialErrorWindow.Trimmed(new[] { old, recent }, now, TimeSpan.FromSeconds(60));

        Assert.Equal(new[] { recent }, trimmed);
    }

    [Fact]
    public void 窗口阈值判定()
    {
        var stamps = new DateTimeOffset[8];
        Array.Fill(stamps, DateTimeOffset.Now);
        Assert.True(ProxyGuardDialErrorWindow.ReachedThreshold(stamps, threshold: 8));
        Assert.False(ProxyGuardDialErrorWindow.ReachedThreshold(stamps[..7], threshold: 8));
    }

    // ---- Scheduler ----

    [Fact]
    public void 健康时返回用户周期()
    {
        TimeSpan delay = ProxyGuardScheduler.NextDelay(
            consecutiveFailures: 0, recoveryRetryPending: false, configuredIntervalSeconds: 300);
        Assert.Equal(TimeSpan.FromSeconds(300), delay);
    }

    [Fact]
    public void 失败后用快速确认间隔()
    {
        Assert.Equal(
            TimeSpan.FromSeconds(10),
            ProxyGuardScheduler.NextDelay(consecutiveFailures: 1, recoveryRetryPending: false, configuredIntervalSeconds: 300));
        Assert.Equal(
            TimeSpan.FromSeconds(20),
            ProxyGuardScheduler.NextDelay(consecutiveFailures: 2, recoveryRetryPending: false, configuredIntervalSeconds: 300));
    }

    [Fact]
    public void 快速间隔不超过短用户周期()
    {
        Assert.Equal(
            TimeSpan.FromSeconds(20),
            ProxyGuardScheduler.NextDelay(consecutiveFailures: 2, recoveryRetryPending: false, configuredIntervalSeconds: 30));
    }

    [Fact]
    public void 恢复重试优先于周期()
    {
        TimeSpan delay = ProxyGuardScheduler.NextDelay(
            consecutiveFailures: 0, recoveryRetryPending: true, configuredIntervalSeconds: 300);
        Assert.Equal(TimeSpan.FromSeconds(60), delay);
    }

    // ---- RecoveryPlanner ----

    [Fact]
    public async Task 节点选项可用性来自组测速结果()
    {
        var delays = new Dictionary<string, int> { ["node-a"] = 120, ["node-b"] = 0 };
        Task<int?> Probe(string name) => Task.FromResult<int?>(999);

        Assert.True(await ProxyGuardRecoveryPlanner.IsOptionUsableAsync("node-a", delays, Probe));
        Assert.False(await ProxyGuardRecoveryPlanner.IsOptionUsableAsync("node-b", delays, Probe));
    }

    [Fact]
    public async Task 子组选项可用性走单链路测速()
    {
        static Task<int?> Probe(string name) =>
            Task.FromResult<int?>(name == "子组A" ? 80 : null);

        Assert.True(await ProxyGuardRecoveryPlanner.IsOptionUsableAsync("子组A", new Dictionary<string, int>(), Probe));
        Assert.False(await ProxyGuardRecoveryPlanner.IsOptionUsableAsync("子组B", new Dictionary<string, int>(), Probe));
    }

    [Fact]
    public async Task 节点候选选最快()
    {
        var options = new List<string> { "node-slow", "node-fast", "node-dead" };
        var delays = new Dictionary<string, int> { ["node-slow"] = 300, ["node-fast"] = 90, ["node-dead"] = 0 };
        Task<int?> Probe(string name) => Task.FromResult<int?>(null);

        ProxyGuardRecoveryPlanner.OptionCandidate? best = await ProxyGuardRecoveryPlanner.BestUsableOptionAsync(
            options, "当前", delays, maxSubGroupProbes: 6, Probe);

        Assert.NotNull(best);
        Assert.Equal("node-fast", best!.Name);
        Assert.Equal(90, best.DelayMilliseconds);
    }

    [Fact]
    public async Task 候选排除当前选项()
    {
        var options = new List<string> { "current", "node-a" };
        var delays = new Dictionary<string, int> { ["current"] = 50, ["node-a"] = 200 };
        Task<int?> Probe(string name) => Task.FromResult<int?>(null);

        ProxyGuardRecoveryPlanner.OptionCandidate? best = await ProxyGuardRecoveryPlanner.BestUsableOptionAsync(
            options, "current", delays, maxSubGroupProbes: 6, Probe);

        Assert.NotNull(best);
        Assert.Equal("node-a", best!.Name);
    }

    [Fact]
    public async Task 子组测速数量封顶()
    {
        var options = new List<string> { "g1", "g2", "g3", "g4" };
        var probed = new List<string>();
        Task<int?> Probe(string name)
        {
            probed.Add(name);
            return Task.FromResult<int?>(100);
        }

        await ProxyGuardRecoveryPlanner.BestUsableOptionAsync(
            options, "current", new Dictionary<string, int>(), maxSubGroupProbes: 2, Probe);

        Assert.Equal(new[] { "g1", "g2" }, probed);
    }

    [Fact]
    public async Task 无可用选项返回空()
    {
        var delays = new Dictionary<string, int> { ["node-a"] = 0, ["node-b"] = 0 };
        Task<int?> Probe(string name) => Task.FromResult<int?>(null);

        ProxyGuardRecoveryPlanner.OptionCandidate? best = await ProxyGuardRecoveryPlanner.BestUsableOptionAsync(
            new List<string> { "node-a", "node-b", "子组" }, "当前", delays, maxSubGroupProbes: 6, Probe);

        Assert.Null(best);
    }
}
