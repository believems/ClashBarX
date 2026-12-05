using ClashBarX.Core.Config;

namespace ClashBarX.Core.Tests.Config;

/// <summary>
/// 配置重载判定门规格（事件当信号、签名做判定）：无基线首判放行、同签名不再放行、
/// 变化后放行并消费、文件缺失 / 属性不可读不放行、基线刷新收敛。
/// </summary>
public class ConfigReloadGateTests : IDisposable
{
    private readonly string _directory =
        Path.Combine(Path.GetTempPath(), "clashbarx-gate-" + Path.GetRandomFileName());

    private string FilePath(string name = "config.yaml") => Path.Combine(_directory, name);

    public ConfigReloadGateTests() => Directory.CreateDirectory(_directory);

    public void Dispose()
    {
        try
        {
            Directory.Delete(_directory, recursive: true);
        }
        catch (IOException)
        {
            // 临时目录清理失败不影响用例结论
        }
    }

    private void WriteFile(string content, string name = "config.yaml")
    {
        // 原地写入保 LastWriteTimeUtc 前进：显式 sleep 避开文件系统时间戳粒度
        File.WriteAllText(FilePath(name), content);
        Thread.Sleep(20);
    }

    [Fact]
    public void 无基线时首个信号放行()
    {
        WriteFile("port: 1");
        var gate = new ConfigReloadGate();

        Assert.True(gate.TryConsumeChange(FilePath()));
    }

    [Fact]
    public void 签名未变时不放行()
    {
        WriteFile("port: 1");
        var gate = new ConfigReloadGate();
        gate.UpdateBaseline(FilePath());

        Assert.False(gate.TryConsumeChange(FilePath()));
    }

    [Fact]
    public void 内容变化后放行且消费后同签名不再放行()
    {
        WriteFile("port: 1");
        var gate = new ConfigReloadGate();
        Assert.True(gate.TryConsumeChange(FilePath()));

        // 同签名再次信号：已被消费，不再放行
        Assert.False(gate.TryConsumeChange(FilePath()));

        // 模拟编辑器原地保存：内容变化（时间戳前进 + 长度变化）
        WriteFile("port: 1000");
        Assert.True(gate.TryConsumeChange(FilePath()));
        Assert.False(gate.TryConsumeChange(FilePath()));
    }

    [Fact]
    public void 文件不存在时不放行()
    {
        var gate = new ConfigReloadGate();

        // 首判时文件就不存在（如「先删后建」的删除瞬间）：不重载
        Assert.False(gate.TryConsumeChange(FilePath()));

        // 删除已建立的基线（文件被删，如「先删后建」的删除瞬间）：不重载、基线保持旧签名
        WriteFile("port: 1");
        gate.UpdateBaseline(FilePath());
        File.Delete(FilePath());
        Assert.False(gate.TryConsumeChange(FilePath()));
        Assert.False(gate.TryConsumeChange(FilePath()));

        // 「先删后建」完成：新文件签名与旧基线不同 → 放行
        WriteFile("port: 2");
        Assert.True(gate.TryConsumeChange(FilePath()));
    }

    [Fact]
    public void 基线刷新后同签名不放行变化后放行()
    {
        WriteFile("port: 1");
        var gate = new ConfigReloadGate();
        gate.UpdateBaseline(FilePath());
        Assert.False(gate.TryConsumeChange(FilePath()));

        // 原子保存（rename 覆盖）：内容换了新签名
        string temporary = FilePath("tmp-save.yaml");
        File.WriteAllText(temporary, "port: 12345");
        Thread.Sleep(20);
        File.Move(temporary, FilePath(), overwrite: true);
        Thread.Sleep(20);

        Assert.True(gate.TryConsumeChange(FilePath()));
    }

    [Fact]
    public void 原子保存后原地保存仍能放行()
    {
        // 回归锁定 Mac 侧 25b524f 同款场景的 Windows 形态：rename 覆盖后（事件流只剩后续
        // 原地写入），签名判定不依赖事件形态，仍按内容差异放行
        WriteFile("port: 1");
        var gate = new ConfigReloadGate();
        gate.UpdateBaseline(FilePath());

        string temporary = FilePath("tmp-atomic.yaml");
        File.WriteAllText(temporary, "port: 2");
        Thread.Sleep(20);
        File.Move(temporary, FilePath(), overwrite: true);
        Thread.Sleep(20);
        Assert.True(gate.TryConsumeChange(FilePath()));

        // 原子保存漏检后（如事件缓冲溢出），再原地保存：签名仍不同 → 仍放行（自愈）
        WriteFile("port: 3000");
        Assert.True(gate.TryConsumeChange(FilePath()));
    }
}
