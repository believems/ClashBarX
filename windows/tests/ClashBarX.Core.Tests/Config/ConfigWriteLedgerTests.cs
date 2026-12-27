using ClashBarX.Core.Config;
using ClashBarX.Core.Tests.TestInfrastructure;

namespace ClashBarX.Core.Tests.Config;

/// <summary>自有写入登记规格（W2，对齐 Mac recordConfigWrite 语义）。</summary>
public class ConfigWriteLedgerTests : IDisposable
{
    private readonly string _directory =
        Path.Combine(Path.GetTempPath(), "clashbarx-ledger-" + Path.GetRandomFileName());

    private readonly FakeTimeProvider _time = new();
    private readonly ConfigWriteLedger _ledger;

    public ConfigWriteLedgerTests()
    {
        Directory.CreateDirectory(_directory);
        _ledger = new ConfigWriteLedger(timeProvider: _time);
    }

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

    private string FilePath(string name = "config.yaml") => Path.Combine(_directory, name);

    private void WriteFile(string content, string name = "config.yaml")
    {
        File.WriteAllText(FilePath(name), content);
        Thread.Sleep(20);   // 保 LastWriteTimeUtc 前进（文件系统时间戳粒度）
    }

    [Fact]
    public void 落盘后登记_同签名判定命中并消费()
    {
        WriteFile("port: 1");
        _ledger.Record(FilePath("config.yaml"));

        Assert.True(_ledger.TryConsumeOwnWrite(FilePath("config.yaml")));
        Assert.False(_ledger.TryConsumeOwnWrite(FilePath("config.yaml")), "登记一次性消费");
    }

    [Fact]
    public void 用户在自写后又编辑_签名前进不命中()
    {
        WriteFile("port: 1");
        _ledger.Record(FilePath("config.yaml"));
        WriteFile("port: 2");

        Assert.False(_ledger.TryConsumeOwnWrite(FilePath("config.yaml")));
    }

    [Fact]
    public void 未登记路径不命中()
    {
        WriteFile("port: 1");
        WriteFile("port: 2", "other.yaml");
        _ledger.Record(FilePath("config.yaml"));

        Assert.False(_ledger.TryConsumeOwnWrite(FilePath("other.yaml")));
    }

    [Fact]
    public void 超时登记自动失效()
    {
        WriteFile("port: 1");
        _ledger.Record(FilePath("config.yaml"));
        _time.Advance(TimeSpan.FromSeconds(16));

        Assert.False(_ledger.TryConsumeOwnWrite(FilePath("config.yaml")));
    }

    [Fact]
    public void 有效期内命中()
    {
        WriteFile("port: 1");
        _ledger.Record(FilePath("config.yaml"));
        _time.Advance(TimeSpan.FromSeconds(10));

        Assert.True(_ledger.TryConsumeOwnWrite(FilePath("config.yaml")));
    }

    [Fact]
    public void 同路径重复登记取最新()
    {
        WriteFile("port: 1");
        _ledger.Record(FilePath("config.yaml"));
        WriteFile("port: 2");
        _ledger.Record(FilePath("config.yaml"));

        // 判定按当前签名匹配：命中最新登记，一次性消费后不再命中
        Assert.True(_ledger.TryConsumeOwnWrite(FilePath("config.yaml")));
        Assert.False(_ledger.TryConsumeOwnWrite(FilePath("config.yaml")));
    }

    [Fact]
    public void 文件缺失时不登记()
    {
        _ledger.Record(FilePath("missing.yaml"));

        Assert.False(_ledger.TryConsumeOwnWrite(FilePath("missing.yaml")));
    }
}
