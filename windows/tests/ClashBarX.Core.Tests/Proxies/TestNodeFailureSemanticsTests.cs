using System.Text.Json;
using ClashBarX.Core.Json;
using ClashBarX.Core.Mihomo;
using ClashBarX.Core.Models;
using ClashBarX.Core.Proxies;
using ClashBarX.Core.Tests.TestInfrastructure;

namespace ClashBarX.Core.Tests.Proxies;

/// <summary>
/// 单节点测速失败语义规格测试（IL3QH3，稿 V6 的 Core 层／D1 A 案）。
/// 失败（503/504）记 0 与组测速同口径；int? 签名不变；null 不承载「未测过」语义
/// （未测过由消费端 DelaySamples 无键表达）；不写历史样本（D6 边界）。
/// 反转探针（V6③）只跑本文件失败用例＋Avalonia 侧 NodeTestDisplayTests 全链失败用例。
/// </summary>
public class TestNodeFailureSemanticsTests
{
    private static T Deserialize<T>(string json) where T : class =>
        JsonSerializer.Deserialize<T>(json, JsonSharedOptions.Json)!;

    private const string ProxiesJson = """
        {
          "proxies": {
            "GLOBAL": { "name": "GLOBAL", "type": "Selector", "now": "代理选择", "all": ["代理选择", "DIRECT"] },
            "代理选择": { "name": "代理选择", "type": "Selector", "now": "hk-01", "all": ["hk-01", "hk-02"], "history": [{"delay": 80}] },
            "DIRECT": { "name": "DIRECT", "type": "Direct", "all": [] },
            "hk-01": { "name": "hk-01", "type": "Shadowsocks", "all": [] },
            "hk-02": { "name": "hk-02", "type": "Shadowsocks", "all": [] }
          }
        }
        """;

    private const string ProvidersJson = """
        { "providers": {} }
        """;

    private static StubHttpMessageHandler.ScriptStep FailureStep(int statusCode) =>
        new(Response: StubHttpMessageHandler.Text("An error occurred", (System.Net.HttpStatusCode)statusCode));

    [Theory]
    [InlineData(503)]
    [InlineData(504)]
    public async Task 单节点测速失败记0(int statusCode)
    {
        var handler = new StubHttpMessageHandler(
            new StubHttpMessageHandler.ScriptStep(Response: StubHttpMessageHandler.Json(ProxiesJson)),
            new StubHttpMessageHandler.ScriptStep(Response: StubHttpMessageHandler.Json(ProvidersJson)),
            FailureStep(statusCode));
        handler.RepeatLastStep = false;
        using var client = new MihomoApiClient("127.0.0.1:9090", null, handler);
        var service = new ProxyBoardService(client);

        int? delay = await service.TestNodeAsync("代理选择", "hk-01");

        Assert.Equal(0, delay);
    }

    [Fact]
    public async Task 单节点与组测速失败口径一致()
    {
        var handler = new StubHttpMessageHandler(
            new StubHttpMessageHandler.ScriptStep(Response: StubHttpMessageHandler.Json(ProxiesJson)),
            new StubHttpMessageHandler.ScriptStep(Response: StubHttpMessageHandler.Json(ProvidersJson)),
            FailureStep(503),
            new StubHttpMessageHandler.ScriptStep(Response: StubHttpMessageHandler.Json(ProxiesJson)),
            new StubHttpMessageHandler.ScriptStep(Response: StubHttpMessageHandler.Json(ProvidersJson)),
            FailureStep(503));
        handler.RepeatLastStep = false;
        using var client = new MihomoApiClient("127.0.0.1:9090", null, handler);
        var service = new ProxyBoardService(client);

        int? nodeDelay = await service.TestNodeAsync("代理选择", "hk-01");
        IReadOnlyDictionary<string, int> groupDelays = await service.TestGroupAsync("代理选择");

        Assert.Equal(0, nodeDelay);
        Assert.All(groupDelays.Values, value => Assert.Equal(0, value));
    }

    [Fact]
    public async Task 失败不写历史样本()
    {
        var handler = new StubHttpMessageHandler(
            new StubHttpMessageHandler.ScriptStep(Response: StubHttpMessageHandler.Json(ProxiesJson)),
            new StubHttpMessageHandler.ScriptStep(Response: StubHttpMessageHandler.Json(ProvidersJson)),
            FailureStep(503),
            new StubHttpMessageHandler.ScriptStep(Response: StubHttpMessageHandler.Json(ProxiesJson)),
            new StubHttpMessageHandler.ScriptStep(Response: StubHttpMessageHandler.Json(ProvidersJson)));
        handler.RepeatLastStep = false;
        using var client = new MihomoApiClient("127.0.0.1:9090", null, handler);
        var service = new ProxyBoardService(client);

        int? delay = await service.TestNodeAsync("代理选择", "hk-01");
        ProxyBoard boardAfter = await service.RefreshAsync();

        Assert.Equal(0, delay);
        // D6 边界：失败结果不入 DelaySamples——历史样本仍是内核 history 原值（分组 80），未被 0 污染
        Assert.Equal(new[] { 80 }, boardAfter.DelaySamples["代理选择"]);
        Assert.False(boardAfter.DelaySamples.ContainsKey("hk-01"));
    }
}
