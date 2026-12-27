using ClashBarX.Core.Mihomo;
using ClashBarX.Core.Remote;

namespace ClashBarX.Core.Tests.Remote;

/// <summary>W4 waitForRemoteCore 超时分类 L1：5xx/传输错误重试、成功即返、4xx 透传、超 deadline 抛 TimeoutException。</summary>
public class RemoteCoreReadinessTests
{
    private static readonly Func<TimeSpan, CancellationToken, Task> ImmediateDelay =
        static (_, _) => Task.CompletedTask;

    [Fact]
    public async Task 五xx重试后成功即返()
    {
        int probes = 0;
        await RemoteCoreReadiness.WaitForRemoteCoreAsync(_ =>
        {
            probes++;
            if (probes < 3)
            {
                throw MihomoApiException.HttpError(503, "restarting");
            }

            return Task.CompletedTask;
        }, TimeSpan.FromSeconds(5), ImmediateDelay);

        Assert.Equal(3, probes);
    }

    [Fact]
    public async Task 传输错误重试后成功()
    {
        int probes = 0;
        await RemoteCoreReadiness.WaitForRemoteCoreAsync(_ =>
        {
            probes++;
            if (probes == 1)
            {
                throw new HttpRequestException("connection refused");
            }

            return Task.CompletedTask;
        }, TimeSpan.FromSeconds(5), ImmediateDelay);

        Assert.Equal(2, probes);
    }

    [Fact]
    public async Task 四xx不重试直接透传()
    {
        await Assert.ThrowsAsync<MihomoApiException>(() => RemoteCoreReadiness.WaitForRemoteCoreAsync(
            _ => throw MihomoApiException.HttpError(404, "no endpoint"),
            TimeSpan.FromSeconds(5), ImmediateDelay));
    }

    [Fact]
    public async Task 持续五xx超deadline抛超时()
    {
        await Assert.ThrowsAsync<TimeoutException>(() => RemoteCoreReadiness.WaitForRemoteCoreAsync(
            _ => throw MihomoApiException.HttpError(500, "down"),
            TimeSpan.FromMilliseconds(60), ImmediateDelay));
    }
}
