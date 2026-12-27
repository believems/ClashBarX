using ClashBarX.Core.Mihomo;
using ClashBarX.Core.Proxies;

namespace ClashBarX.Core.Tests.Proxies;

/// <summary>
/// 测速失败三态判定真值表（W6 件F F1，对齐 Mac DelayMeasurement.isTestFailure）。
/// 超时（TimeoutException）/504/408/报文 timeout/delay test 成；401/403/404 与普通 500 败；
/// 503 为既有 Windows 行为超集（IL3QH3）亦成。
/// </summary>
public class DelayTestFailureThreeStateTests
{
    [Fact]
    public void 超时异常判为测速失败()
    {
        Assert.True(ProxyBoardService.IsTestFailure(new TimeoutException("timed out")));
    }

    [Theory]
    [InlineData(504)]
    [InlineData(408)]
    [InlineData(503)]   // 既有 Windows 行为超集
    public void 超时类状态码判为测速失败(int code)
    {
        Assert.True(ProxyBoardService.IsTestFailure(MihomoApiException.HttpError(code, "gateway")));
    }

    [Theory]
    [InlineData(401)]
    [InlineData(403)]
    [InlineData(404)]
    public void 鉴权与不存在不算测速失败(int code)
    {
        Assert.False(ProxyBoardService.IsTestFailure(MihomoApiException.HttpError(code, "auth or missing")));
    }

    [Fact]
    public void 普通500不算测速失败()
    {
        Assert.False(ProxyBoardService.IsTestFailure(MihomoApiException.HttpError(500, "internal error")));
    }

    [Theory]
    [InlineData("request timeout")]
    [InlineData("Delay Test failed")]
    [InlineData("upstream TIMEOUT reached")]
    public void 报文含timeout或delay_test判为测速失败(string body)
    {
        Assert.True(ProxyBoardService.IsTestFailure(MihomoApiException.HttpError(500, body)));
    }

    [Fact]
    public void 非测速异常不算测速失败()
    {
        Assert.False(ProxyBoardService.IsTestFailure(new InvalidOperationException("boom")));
        Assert.False(ProxyBoardService.IsTestFailure(new OperationCanceledException()));
    }

    [Fact]
    public void 无状态码的invalidResponse不算测速失败()
    {
        Assert.False(ProxyBoardService.IsTestFailure(MihomoApiException.InvalidResponse()));
        Assert.False(ProxyBoardService.IsTestFailure(MihomoApiException.InvalidResponseHtml("<html>")));
    }
}
