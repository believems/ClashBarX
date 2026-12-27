using ClashBarX.Core.Config;
using ClashBarX.Core.Tests.TestInfrastructure;

namespace ClashBarX.Core.Tests.Config;

/// <summary>配置写句柄静默退避规格（W2，对齐 Mac hasOpenHandle 指数等待 1→8s）。</summary>
public class ConfigHandleWaiterTests : IDisposable
{
    private readonly string _directory =
        Path.Combine(Path.GetTempPath(), "clashbarx-handlewait-" + Path.GetRandomFileName());

    public ConfigHandleWaiterTests() => Directory.CreateDirectory(_directory);

    public void Dispose()
    {
        try
        {
            Directory.Delete(_directory, recursive: true);
        }
        catch (IOException)
        {
        }
    }

    private string FilePath() => Path.Combine(_directory, "config.yaml");

    [Fact]
    public void 空闲文件判定未占用()
    {
        File.WriteAllText(FilePath(), "port: 1");

        Assert.False(ConfigHandleWaiter.IsOpenElsewhere(FilePath()));
    }

    [Fact]
    public void 独占句柄持有中判定被占用()
    {
        File.WriteAllText(FilePath(), "port: 1");
        using FileStream hold = new(FilePath(), FileMode.Open, FileAccess.ReadWrite, FileShare.None);

        Assert.True(ConfigHandleWaiter.IsOpenElsewhere(FilePath()));
    }

    [Fact]
    public void 文件缺失按未占用语义放行()
    {
        Assert.False(ConfigHandleWaiter.IsOpenElsewhere(FilePath()));
    }

    [Fact]
    public async Task 空闲时立即放行不进退避()
    {
        File.WriteAllText(FilePath(), "port: 1");
        var delays = new List<TimeSpan>();

        bool obtained = await new ConfigHandleWaiter().WaitForExclusiveAccessAsync(
            FilePath(),
            delay: (span, _) =>
            {
                delays.Add(span);
                return Task.CompletedTask;
            });

        Assert.True(obtained);
        Assert.Empty(delays);
    }

    [Fact]
    public async Task 占用中按指数序列退避_预算耗尽返回失败()
    {
        File.WriteAllText(FilePath(), "port: 1");
        using FileStream hold = new(FilePath(), FileMode.Open, FileAccess.ReadWrite, FileShare.None);
        var delays = new List<TimeSpan>();

        bool obtained = await new ConfigHandleWaiter().WaitForExclusiveAccessAsync(
            FilePath(),
            delay: (span, _) =>
            {
                delays.Add(span);
                return Task.CompletedTask;
            });

        Assert.False(obtained);
        Assert.Equal(ConfigHandleWaiter.BackoffSchedule, delays);
    }

    [Fact]
    public async Task 退避期间释放句柄则成功放行()
    {
        File.WriteAllText(FilePath(), "port: 1");
        FileStream? hold = new(FilePath(), FileMode.Open, FileAccess.ReadWrite, FileShare.None);
        int attempt = 0;
        bool obtained = await new ConfigHandleWaiter().WaitForExclusiveAccessAsync(
            FilePath(),
            delay: (_, _) =>
            {
                attempt++;
                if (attempt == 2)
                {
                    hold.Dispose();   // 第二次退避后释放
                    hold = null;
                }

                return Task.CompletedTask;
            });

        Assert.True(obtained);
        Assert.Equal(2, attempt);
    }
}
