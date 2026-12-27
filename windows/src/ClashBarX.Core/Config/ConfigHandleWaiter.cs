namespace ClashBarX.Core.Config;

/// <summary>
/// 配置写句柄静默退避（W2，对齐 Mac ConfigFileSignature.hasOpenHandle＋监视链指数等待）：
/// FileStream 独占试开（FileShare.None）探测文件是否仍被占用（编辑器 / 下载器未落完）；
/// 占用按 1→2→4→8s 指数退避等待，预算耗尽放弃等待返回（调用方按当前内容继续，不无限挂起）。
/// 权限问题 / 文件缺失不属于「被占用」，等待无用，按未占用放行（后续启动自然报错）。
/// </summary>
public sealed class ConfigHandleWaiter
{
    /// <summary>指数退避序列（对齐 Mac waitSeconds 1→min(8, ×2) 的前四档，总预算 15s）。</summary>
    public static readonly TimeSpan[] BackoffSchedule =
    {
        TimeSpan.FromSeconds(1),
        TimeSpan.FromSeconds(2),
        TimeSpan.FromSeconds(4),
        TimeSpan.FromSeconds(8),
    };

    /// <summary>文件是否正被其他进程占用（独占试开；共享冲突＝占用，缺失/权限＝非占用语义）。</summary>
    public static bool IsOpenElsewhere(string path)
    {
        try
        {
            using FileStream stream = new(path, FileMode.Open, FileAccess.Read, FileShare.None);
            return false;
        }
        catch (Exception error) when (error is FileNotFoundException or DirectoryNotFoundException)
        {
            return false;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            // 共享冲突（ERROR_SHARING_VIOLATION）落在 IOException；权限问题等待无用，按未占用放行
            return error is IOException;
        }
    }

    /// <summary>
    /// 等待文件可独占打开。返回 true＝预算内获得独占；false＝预算耗尽仍被占用（调用方自行决定继续与否）。
    /// <paramref name="delay"/> 供测试注入假时钟。
    /// </summary>
    public async Task<bool> WaitForExclusiveAccessAsync(
        string path,
        CancellationToken cancellationToken = default,
        Func<TimeSpan, CancellationToken, Task>? delay = null)
    {
        delay ??= static (span, token) => Task.Delay(span, token);
        foreach (TimeSpan span in BackoffSchedule)
        {
            if (!IsOpenElsewhere(path))
            {
                return true;
            }

            await delay(span, cancellationToken).ConfigureAwait(false);
        }

        return !IsOpenElsewhere(path);
    }
}
