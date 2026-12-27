using ClashBarX.Core.Mihomo;

namespace ClashBarX.Core.Remote;

/// <summary>v1.4.0 W4（源：AppViewModel+RemoteCore.swift waitForRemoteCore）：restart 后轮询读探针
/// （/version＋/configs）直至就绪；500-599 与传输错误重试（只重试读，不重放写）；超 deadline 抛 TimeoutException。</summary>
public static class RemoteCoreReadiness
{
    public static readonly TimeSpan DefaultTimeout = TimeSpan.FromSeconds(25);
    public static readonly TimeSpan PollInterval = TimeSpan.FromMilliseconds(750);

    public static async Task WaitForRemoteCoreAsync(
        Func<CancellationToken, Task> readProbe,
        TimeSpan? timeout = null,
        Func<TimeSpan, CancellationToken, Task>? delayAsync = null,
        CancellationToken cancellationToken = default)
    {
        TimeSpan budget = timeout ?? DefaultTimeout;
        Func<TimeSpan, CancellationToken, Task> delay = delayAsync ?? (static (d, t) => Task.Delay(d, t));
        DateTime deadline = DateTime.UtcNow + budget;

        while (DateTime.UtcNow < deadline && !cancellationToken.IsCancellationRequested)
        {
            try
            {
                await delay(PollInterval, cancellationToken).ConfigureAwait(false);
            }
            catch (OperationCanceledException)
            {
                throw;
            }

            try
            {
                await readProbe(cancellationToken).ConfigureAwait(false);
                return;
            }
            catch (MihomoApiException error) when (error.StatusCode is >= 500 and <= 599)
            {
                // 重启中 5xx 重试
            }
            catch (HttpRequestException)
            {
                // 传输错误重试
            }
        }

        throw new TimeoutException("remote core readiness timed out");
    }
}
