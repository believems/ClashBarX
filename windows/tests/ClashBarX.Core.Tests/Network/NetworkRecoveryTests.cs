using ClashBarX.Core.Network;
using ClashBarX.Core.Tests.TestInfrastructure;

namespace ClashBarX.Core.Tests.Network;

/// <summary>W3 网络恢复三段式 L1：探测判定三态（204 成/200+Success 成/其他败）＋
/// 3 批→partial_recovery 终态＋启动≥5 放弃＋recovered 清意图（对齐 Mac NetworkRecoveryProbeTests／状态机语义）。</summary>
public class NetworkRecoveryTests
{
    [Theory]
    [InlineData(204, null, true)]
    [InlineData(204, "", true)]
    [InlineData(200, "<HTML><BODY>Success</BODY></HTML>", true)]
    [InlineData(200, "<body>success</body>", true)]   // 大小写不敏感
    [InlineData(200, "<HTML><BODY>Failure</BODY></HTML>", false)]
    [InlineData(200, null, false)]
    [InlineData(302, "<body>Success</body>", false)]   // 重定向不算可达
    [InlineData(500, null, false)]
    public void 探测判定三态(int status, string? body, bool expected) =>
        Assert.Equal(expected, NetworkRecoveryProbe.IsSuccessful(status, body));

    [Fact]
    public async Task 直连探测_204即可达()
    {
        using var handler = StubHttpMessageHandler.Script(
            new StubHttpMessageHandler.ScriptStep(Response: new HttpResponseMessage(System.Net.HttpStatusCode.NoContent)));
        Assert.True(await NetworkRecoveryProbe.CanReachInternetAsync(handler));
    }

    [Fact]
    public async Task 直连探测_200加Success即可达()
    {
        using var handler = StubHttpMessageHandler.Script(
            new StubHttpMessageHandler.ScriptStep(Response: StubHttpMessageHandler.Text("<HTML><BODY>Success</BODY></HTML>", System.Net.HttpStatusCode.OK)));
        Assert.True(await NetworkRecoveryProbe.CanReachInternetAsync(handler));
    }

    [Fact]
    public async Task 直连探测_首端点败换次端点成()
    {
        using var handler = StubHttpMessageHandler.Script(
            new StubHttpMessageHandler.ScriptStep(Response: new HttpResponseMessage(System.Net.HttpStatusCode.NotFound)),
            new StubHttpMessageHandler.ScriptStep(Response: new HttpResponseMessage(System.Net.HttpStatusCode.NoContent)));
        Assert.True(await NetworkRecoveryProbe.CanReachInternetAsync(handler));
        Assert.Equal(2, handler.Requests.Count);
    }

    [Fact]
    public async Task 直连探测_双端点皆败不可达()
    {
        using var handler = StubHttpMessageHandler.Script(
            new StubHttpMessageHandler.ScriptStep(Response: new HttpResponseMessage(System.Net.HttpStatusCode.InternalServerError)),
            new StubHttpMessageHandler.ScriptStep(Response: new HttpResponseMessage(System.Net.HttpStatusCode.InternalServerError)));
        Assert.False(await NetworkRecoveryProbe.CanReachInternetAsync(handler));
    }

    private sealed class FakeHost : INetworkRecoveryHost
    {
        public bool Resume = true;
        public bool Running = true;
        public bool CoreActionProcessing { get; set; }
        public bool ProviderFailed { get; set; }
        public bool Internet = true;
        public Func<int, bool> Verify = _ => true;   // 参数=第几次核内验证（1 起）
        public Func<bool, RecoveredCoreRefresh?> Refresh = _ => new RecoveredCoreRefresh(false, false);
        public int ClearCalls;
        public int StartCalls;
        public int VerifyCalls;
        public List<string> Logs = new();

        public bool CanResume => Resume;
        public bool IsRuntimeRunning => Running;
        public bool IsCoreActionProcessing => CoreActionProcessing;
        public bool ProviderRefreshFailed => ProviderFailed;
        public void ClearResumeIntent() => ClearCalls++;
        public void Log(string level, string messageKey) => Logs.Add(messageKey);
        public Task<bool> ProbeInternetAsync(CancellationToken cancellationToken) => Task.FromResult(Internet);
        public Task StartCoreAsync(CancellationToken cancellationToken)
        {
            StartCalls++;
            return Task.CompletedTask;
        }

        public Task<bool> VerifyCoreConnectivityAsync(CancellationToken cancellationToken) => Task.FromResult(Verify(++VerifyCalls));
        public Task<RecoveredCoreRefresh?> RefreshRecoveredCoreAsync(bool refreshProviders, CancellationToken cancellationToken) =>
            Task.FromResult(Refresh(refreshProviders));
    }

    private static async Task DriveDelaysAsync(ManualDelayController delays, int count)
    {
        for (int i = 1; i <= count; i++)
        {
            await delays.WaitForDelayCountAsync(i);
            delays.CompleteCurrentDelay();
        }
    }

    [Fact]
    public async Task 状态机_健康链路一次成功_recovered并清意图()
    {
        var host = new FakeHost();
        var machine = new NetworkRecoveryStateMachine();

        NetworkRecoveryOutcome outcome = await machine.RunAsync(host, CancellationToken.None);

        Assert.Equal(NetworkRecoveryOutcome.Recovered, outcome);
        Assert.Equal(1, host.ClearCalls);
    }

    [Fact]
    public async Task 状态机_三批全超时后直连复验过_partial_recovery终态()
    {
        var host = new FakeHost { Refresh = _ => new RecoveredCoreRefresh(true, false) };
        var delays = new ManualDelayController();
        var machine = new NetworkRecoveryStateMachine(delays.AsFunc());

        Task<NetworkRecoveryOutcome> run = machine.RunAsync(host, CancellationToken.None);
        await DriveDelaysAsync(delays, 2);   // 批1→2s、批2→4s；批3 直连复验过落终态
        NetworkRecoveryOutcome outcome = await run;

        Assert.Equal(NetworkRecoveryOutcome.PartialRecovery, outcome);
        Assert.Equal(1, host.ClearCalls);
        Assert.Contains("log.network.partial_recovery", host.Logs);
        Assert.Equal(new[] { TimeSpan.FromSeconds(2), TimeSpan.FromSeconds(4) }, delays.RequestedDelays);
    }

    [Fact]
    public async Task 状态机_三批后直连复验败_重置计数再三轮落终态()
    {
        // 第 4 次核内验证（首轮第 3 批后的直连复验）败→failedBatches 重置；第 8 次（二轮第 3 批后）过→partial_recovery
        var host = new FakeHost
        {
            Refresh = _ => new RecoveredCoreRefresh(true, false),
            Verify = call => call != 4,
        };
        var delays = new ManualDelayController();
        var machine = new NetworkRecoveryStateMachine(delays.AsFunc());

        Task<NetworkRecoveryOutcome> run = machine.RunAsync(host, CancellationToken.None);
        await DriveDelaysAsync(delays, 4);   // 2,4（首轮）＋2,4（二轮）
        NetworkRecoveryOutcome outcome = await run;

        Assert.Equal(NetworkRecoveryOutcome.PartialRecovery, outcome);
        Assert.Equal(
            new[] { TimeSpan.FromSeconds(2), TimeSpan.FromSeconds(4), TimeSpan.FromSeconds(2), TimeSpan.FromSeconds(4) },
            delays.RequestedDelays);
    }

    [Fact]
    public async Task 状态机_启动失败五次_放弃并清意图()
    {
        var host = new FakeHost { Running = false };   // startCore 后仍不运行
        var delays = new ManualDelayController();
        var machine = new NetworkRecoveryStateMachine(delays.AsFunc());

        Task<NetworkRecoveryOutcome> run = machine.RunAsync(host, CancellationToken.None);
        await DriveDelaysAsync(delays, 4);   // 2,4,8,16；第 5 次放弃
        NetworkRecoveryOutcome outcome = await run;

        Assert.Equal(NetworkRecoveryOutcome.StartAttemptsExhausted, outcome);
        Assert.Equal(5, host.StartCalls);
        Assert.Equal(1, host.ClearCalls);
    }

    [Fact]
    public async Task 状态机_无恢复意图_立即取消()
    {
        var host = new FakeHost { Resume = false };
        var machine = new NetworkRecoveryStateMachine();

        Assert.Equal(NetworkRecoveryOutcome.Cancelled, await machine.RunAsync(host, CancellationToken.None));
        Assert.Equal(0, host.ClearCalls);
    }

    [Fact]
    public async Task 状态机_断网探测败_等待互联网退避()
    {
        var host = new FakeHost { Internet = false };
        var delays = new ManualDelayController();
        var machine = new NetworkRecoveryStateMachine(delays.AsFunc());
        using var cts = new CancellationTokenSource();

        Task<NetworkRecoveryOutcome> run = machine.RunAsync(host, cts.Token);
        await delays.WaitForDelayCountAsync(1);
        Assert.Equal(TimeSpan.FromSeconds(1), delays.RequestedDelays[0]);   // 指数退避起点 1s
        Assert.Contains("log.network.waiting_for_internet", host.Logs);
        cts.Cancel();
        delays.CompleteCurrentDelay();
        Assert.Equal(NetworkRecoveryOutcome.Cancelled, await run);
    }
}
