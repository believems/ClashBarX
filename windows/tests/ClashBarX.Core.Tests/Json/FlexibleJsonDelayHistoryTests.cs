using System.Text.Json;
using ClashBarX.Core.Json;
using ClashBarX.Core.Models;

namespace ClashBarX.Core.Tests.Json;

/// <summary>
/// 延迟历史双形解码与时间窗去重规格（W6 件F F2，对齐上游 mihomo delay history 三元组）。
/// 旧内核 int 数组＋新内核字典数组 {delay,time,startedAt}；同 startedAt 保留末次；末尾 limit 截断。
/// </summary>
public class FlexibleJsonDelayHistoryTests
{
    private static JsonElement Obj(string json) => JsonDocument.Parse(json).RootElement;

    [Fact]
    public void 旧内核int数组形态可解()
    {
        JsonElement obj = Obj("""{"history":[100,200,300]}""");

        IReadOnlyList<ProxyDelaySample> samples = FlexibleJson.DelayHistorySamples(obj, "history");

        Assert.Equal(new[] { 100, 200, 300 }, samples.Select(s => s.Delay).ToArray());
        Assert.All(samples, s => Assert.Null(s.StartedAt));
        Assert.Equal(new[] { 100, 200, 300 }, FlexibleJson.DelayHistory(obj, "history"));
    }

    [Fact]
    public void 新内核字典数组三元组可解()
    {
        JsonElement obj = Obj("""{"history":[{"delay":80,"time":1,"startedAt":10},{"delay":90,"time":2,"startedAt":20}]}""");

        IReadOnlyList<ProxyDelaySample> samples = FlexibleJson.DelayHistorySamples(obj, "history");

        Assert.Equal(2, samples.Count);
        Assert.Equal(new ProxyDelaySample(80, 1, 10), samples[0]);
        Assert.Equal(new ProxyDelaySample(90, 2, 20), samples[1]);
        Assert.Equal(new[] { 80, 90 }, FlexibleJson.DelayHistory(obj, "history"));
    }

    [Fact]
    public void 同startedAt去重保留末次()
    {
        JsonElement obj = Obj("""{"history":[{"delay":80,"startedAt":10},{"delay":85,"startedAt":10},{"delay":90,"startedAt":20}]}""");

        IReadOnlyList<ProxyDelaySample> samples = FlexibleJson.DelayHistorySamples(obj, "history");

        Assert.Equal(new[] { 85, 90 }, samples.Select(s => s.Delay).ToArray());
        Assert.Equal(new long?[] { 10, 20 }, samples.Select(s => s.StartedAt).ToArray());
    }

    [Fact]
    public void 无startedAt旧内核不去重()
    {
        JsonElement obj = Obj("""{"history":[{"delay":80},{"delay":80},{"delay":90}]}""");

        Assert.Equal(new[] { 80, 80, 90 }, FlexibleJson.DelayHistory(obj, "history"));
    }

    [Fact]
    public void 保留末尾limit个()
    {
        JsonElement obj = Obj("""{"history":[{"delay":1},{"delay":2},{"delay":3},{"delay":4},{"delay":5},{"delay":6},{"delay":7}]}""");

        Assert.Equal(new[] { 3, 4, 5, 6, 7 }, FlexibleJson.DelayHistory(obj, "history"));
    }

    [Fact]
    public void 字符串整数delay可解()
    {
        JsonElement obj = Obj("""{"history":[{"delay":"80"},{"delay":"90"}]}""");

        Assert.Equal(new[] { 80, 90 }, FlexibleJson.DelayHistory(obj, "history"));
    }

    [Fact]
    public void 混合形态int与字典并存可解()
    {
        JsonElement obj = Obj("""{"history":[100,{"delay":200,"startedAt":5},300]}""");

        Assert.Equal(new[] { 100, 200, 300 }, FlexibleJson.DelayHistory(obj, "history"));
    }

    [Fact]
    public void 缺失或非数组返回空表不抛错()
    {
        Assert.Empty(FlexibleJson.DelayHistorySamples(Obj("{}"), "history"));
        Assert.Empty(FlexibleJson.DelayHistorySamples(Obj("""{"history":"x"}"""), "history"));
        Assert.Empty(FlexibleJson.DelayHistory(Obj("{}"), "history"));
    }
}
