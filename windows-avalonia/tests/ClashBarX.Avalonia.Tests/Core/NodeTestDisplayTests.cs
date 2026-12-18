using System.Text.Json;
using ClashBarX.Avalonia.ViewModels;
using ClashBarX.Core.Json;
using ClashBarX.Core.L10n;
using ClashBarX.Core.Mihomo;
using ClashBarX.Core.Models;
using ClashBarX.Core.Proxies;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>
/// 单节点测速显示三态规格测试（IL3QH3，稿 V6 的 Avalonia 消费层）。
/// 未测过→空串／失败(503/504)→「超时」／成功→"{v} ms"；与组测速失败显示一致；
/// 全链用例（假客户端 503 → TestNodeAsync → ApplyNodeTestResult）是 V6③ 反转探针的
/// Avalonia 侧失败用例；ApplyNodeTestResult 不写历史样本（D6）。
/// </summary>
public class NodeTestDisplayTests
{
    private const string ProxiesJson = """
        {
          "proxies": {
            "GLOBAL": { "name": "GLOBAL", "type": "Selector", "now": "代理选择", "all": ["代理选择", "DIRECT"] },
            "代理选择": { "name": "代理选择", "type": "Selector", "now": "hk-01", "all": ["hk-01", "hk-02"] },
            "DIRECT": { "name": "DIRECT", "type": "Direct", "all": [] },
            "hk-01": { "name": "hk-01", "type": "Shadowsocks", "all": [] },
            "hk-02": { "name": "hk-02", "type": "Shadowsocks", "all": [] }
          }
        }
        """;

    private const string ProbesJsonWithNodeHistory = """
        {
          "proxies": {
            "GLOBAL": { "name": "GLOBAL", "type": "Selector", "now": "代理选择", "all": ["代理选择", "DIRECT"] },
            "代理选择": { "name": "代理选择", "type": "Selector", "now": "hk-01", "all": ["hk-01", "hk-02"] },
            "DIRECT": { "name": "DIRECT", "type": "Direct", "all": [] },
            "hk-01": { "name": "hk-01", "type": "Shadowsocks", "all": [], "history": [{"delay": 95}] },
            "hk-02": { "name": "hk-02", "type": "Shadowsocks", "all": [] }
          }
        }
        """;

    /// <summary>测速端点一律回指定失败码；板面端点回 fixture（provider 空）。</summary>
    private sealed class DelayFailureApiClient : IMihomoApiClient
    {
        private readonly int _statusCode;
        private readonly string _proxiesJson;

        public DelayFailureApiClient(int statusCode, string proxiesJson = ProxiesJson)
        {
            _statusCode = statusCode;
            _proxiesJson = proxiesJson;
        }

        public Task<T> RequestAsync<T>(MihomoEndpoint endpoint, CancellationToken cancellationToken = default)
            where T : class, IJsonRoot
        {
            object result = endpoint.Kind switch
            {
                MihomoEndpointKind.Proxies => JsonSerializer.Deserialize<ProxyGroupsResponse>(_proxiesJson, JsonSharedOptions.Json)!,
                MihomoEndpointKind.ProxyProviders => JsonSerializer.Deserialize<ProviderSummary>("{\"providers\":{}}", JsonSharedOptions.Json)!,
                _ => throw MihomoApiException.HttpError(_statusCode, "An error occurred"),
            };
            return Task.FromResult((T)result);
        }

        public Task RequestNoResponseAsync(MihomoEndpoint endpoint, CancellationToken cancellationToken = default) =>
            Task.CompletedTask;

        public IWebSocketConnection CreateWebSocketConnection(MihomoEndpoint endpoint) =>
            throw new NotSupportedException();

        public void UpdateCredentials(string controller, string? secret)
        {
        }

        public void Dispose()
        {
        }
    }

    private static async Task<(ProxyPageViewModel Vm, ProxyBoardService Service)> SetupAsync(
        int statusCode, string proxiesJson = ProxiesJson)
    {
        var client = new DelayFailureApiClient(statusCode, proxiesJson);
        var service = new ProxyBoardService(client);
        var vm = new ProxyPageViewModel(service, _ => { }, () => true);
        vm.ApplyCoreRunning(true);
        vm.ApplyBoard(await service.RefreshAsync());
        return (vm, service);
    }

    private static ProxyNodeViewModel Node(ProxyPageViewModel vm, string name = "hk-01") =>
        vm.Groups.First(g => g.Name == "代理选择").Nodes.First(n => n.Name == name);

    [Fact]
    public async Task 三态_未测过显示空串()
    {
        (ProxyPageViewModel vm, _) = await SetupAsync(503);

        Assert.Equal(string.Empty, Node(vm).DelayText);
    }

    [Fact]
    public async Task 三态_成功显示毫秒值()
    {
        (ProxyPageViewModel vm, _) = await SetupAsync(503);

        vm.ApplyNodeTestResult("代理选择", "hk-01", 120);

        Assert.Equal("120 ms", Node(vm).DelayText);
    }

    [Theory]
    [InlineData(503)]
    [InlineData(504)]
    public async Task 三态_失败显示超时_全链驱动(int statusCode)
    {
        (ProxyPageViewModel vm, ProxyBoardService service) = await SetupAsync(statusCode);

        int? delay = await service.TestNodeAsync("代理选择", "hk-01");
        vm.ApplyNodeTestResult("代理选择", "hk-01", delay);

        Assert.Equal(0, delay);
        Assert.Equal(CoreL10n.T("proxy.delay.timeout"), Node(vm).DelayText);
    }

    [Fact]
    public async Task 失败显示与组测速一致()
    {
        (ProxyPageViewModel vm, ProxyBoardService service) = await SetupAsync(503);

        IReadOnlyDictionary<string, int> groupResults = await service.TestGroupAsync("代理选择");
        vm.ApplyGroupTestResults("代理选择", groupResults);
        string groupFailureText = Node(vm).DelayText;

        int? nodeDelay = await service.TestNodeAsync("代理选择", "hk-01");
        vm.ApplyNodeTestResult("代理选择", "hk-01", nodeDelay);

        Assert.Equal(CoreL10n.T("proxy.delay.timeout"), groupFailureText);
        Assert.Equal(groupFailureText, Node(vm).DelayText);
    }

    [Fact]
    public async Task 测速结果不污染历史样本()
    {
        (ProxyPageViewModel vm, _) = await SetupAsync(503);
        vm.ApplyNodeTestResult("代理选择", "hk-01", 0);
        Assert.Equal(CoreL10n.T("proxy.delay.timeout"), Node(vm).DelayText);

        // 新板带 hk-01 历史样本 95：显示仍由样本驱动（未被失败结果 0 污染，D6）
        var client2 = new DelayFailureApiClient(503, ProbesJsonWithNodeHistory);
        var service2 = new ProxyBoardService(client2);
        vm.ApplyBoard(await service2.RefreshAsync());

        Assert.Equal("95 ms", Node(vm).DelayText);
    }
}
