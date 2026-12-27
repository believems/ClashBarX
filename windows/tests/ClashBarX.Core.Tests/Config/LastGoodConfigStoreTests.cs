using System.Text;
using ClashBarX.Core.Config;

namespace ClashBarX.Core.Tests.Config;

/// <summary>
/// last-good 回滚存储规格（W2，对齐 Mac ConfigRecovery）：
/// save/read 往返、discard 仅同名清理、三条护栏（字节不符拒绝 / rejected 归档 / reparse point 与逃逸拒绝）。
/// </summary>
public class LastGoodConfigStoreTests : IDisposable
{
    private readonly string _root =
        Path.Combine(Path.GetTempPath(), "clashbarx-lastgood-" + Path.GetRandomFileName());
    private readonly string _configs;
    private readonly string _recovery;
    private readonly LastGoodConfigStore _store;

    public LastGoodConfigStoreTests()
    {
        _configs = Path.Combine(_root, "configs");
        _recovery = Path.Combine(_root, "recovery");
        Directory.CreateDirectory(_configs);
        _store = new LastGoodConfigStore(_recovery, _configs, _root);
    }

    public void Dispose()
    {
        try
        {
            Directory.Delete(_root, recursive: true);
        }
        catch (IOException)
        {
        }
    }

    private string ConfigPath(string name = "config.yaml") => Path.Combine(_configs, name);

    private static void Write(string path, string content)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        File.WriteAllText(path, content);
    }

    [Fact]
    public void SaveRead往返_含二进制数据()
    {
        byte[] data = [1, 2, 3, 0xFF, 0x0A];
        var revision = new LocalConfigRevision("config.yaml", data);
        _store.SaveLastGood(revision);

        LocalConfigRevision? loaded = _store.ReadLastGood();
        Assert.NotNull(loaded);
        Assert.Equal("config.yaml", loaded.Name);
        Assert.Equal(data, loaded.Data);
        Assert.False(loaded.IsBlank);
    }

    [Fact]
    public void 空白内容判定IsBlank()
    {
        Assert.True(new LocalConfigRevision("a", " \t\r\n "u8.ToArray()).IsBlank);
        Assert.False(new LocalConfigRevision("a", "port: 1"u8.ToArray()).IsBlank);
    }

    [Fact]
    public void 无LastGood读取返回null_丢弃同名才删除()
    {
        Assert.Null(_store.ReadLastGood());

        _store.SaveLastGood(new LocalConfigRevision("config.yaml", "port: 1"u8.ToArray()));
        _store.DiscardLastGood("other.yaml");
        Assert.NotNull(_store.ReadLastGood());

        _store.DiscardLastGood("config.yaml");
        Assert.Null(_store.ReadLastGood());
    }

    [Fact]
    public void 护栏一_当前字节不等于失败版本拒绝回滚()
    {
        byte[] lastGood = "port: 1"u8.ToArray();
        byte[] failed = "port: 2"u8.ToArray();
        // 用户在失败后又编辑成 port: 3 —— 不得覆盖
        byte[] edited = "port: 3"u8.ToArray();
        Write(ConfigPath(), Encoding.UTF8.GetString(edited));

        InvalidOperationException error = Assert.Throws<InvalidOperationException>(
            () => _store.RestoreConfig(lastGood, ConfigPath(), failed, archiveEdit: true));
        Assert.Contains("拒绝回滚", error.Message);
        Assert.Equal(edited, File.ReadAllBytes(ConfigPath()));
    }

    [Fact]
    public void 护栏二_归档被拒编辑并回写()
    {
        byte[] lastGood = "port: 1"u8.ToArray();
        byte[] failed = "port: 2"u8.ToArray();
        Write(ConfigPath(), Encoding.UTF8.GetString(failed));

        string? archived = _store.RestoreConfig(lastGood, ConfigPath(), failed, archiveEdit: true);

        Assert.NotNull(archived);
        Assert.Contains("rejected-", Path.GetFileName(archived));
        Assert.Equal(failed, File.ReadAllBytes(archived));
        Assert.Equal(lastGood, File.ReadAllBytes(ConfigPath()));
    }

    [Fact]
    public void 不归档时返回null且回写()
    {
        byte[] lastGood = "port: 1"u8.ToArray();
        byte[] failed = "port: 2"u8.ToArray();
        Write(ConfigPath(), Encoding.UTF8.GetString(failed));

        Assert.Null(_store.RestoreConfig(lastGood, ConfigPath(), failed, archiveEdit: false));
        Assert.Equal(lastGood, File.ReadAllBytes(ConfigPath()));
    }

    [Fact]
    public void 护栏三_目标文件是symlink拒绝回滚()
    {
        if (!OperatingSystem.IsWindows())
        {
            return; // reparse point 为 Windows 专属攻击面，非 Windows 跳过；CI Windows runner（full-tests）真实覆盖
        }

        byte[] lastGood = "port: 1"u8.ToArray();
        string outside = Path.Combine(_root, "outside.yaml");
        Write(outside, Encoding.UTF8.GetString("port: 2"u8.ToArray()));
        string link = Path.Combine(_configs, "link.yaml");
        CreateSymlink(link, outside);

        Assert.Throws<InvalidOperationException>(
            () => _store.RestoreConfig(lastGood, link, "port: 2"u8.ToArray(), archiveEdit: false));
    }

    [Fact]
    public void 护栏三_祖先目录junction拒绝回滚()
    {
        if (!OperatingSystem.IsWindows())
        {
            return; // junction（mklink /J）为 Windows 专属攻击面，非 Windows 跳过；CI Windows runner（full-tests）真实覆盖
        }

        byte[] lastGood = "port: 1"u8.ToArray();
        string outsideDir = Path.Combine(_root, "outside-dir");
        string target = Path.Combine(outsideDir, "config.yaml");
        Write(target, Encoding.UTF8.GetString("port: 2"u8.ToArray()));
        string junction = Path.Combine(_configs, "junction");
        CreateJunction(junction, outsideDir);

        string viaJunction = Path.Combine(junction, "config.yaml");
        Assert.Throws<InvalidOperationException>(
            () => _store.RestoreConfig(lastGood, viaJunction, "port: 2"u8.ToArray(), archiveEdit: false));
    }

    [Fact]
    public void 护栏三_越出许可目录拒绝回滚()
    {
        byte[] lastGood = "port: 1"u8.ToArray();
        // 许可目录＝configs 与数据根；完全越出数据根的路径必须拒绝
        string elsewhere = Path.Combine(Path.GetTempPath(), "clashbarx-elsewhere-" + Path.GetRandomFileName());
        string outside = Path.Combine(elsewhere, "config.yaml");
        try
        {
            Write(outside, Encoding.UTF8.GetString("port: 2"u8.ToArray()));

            Assert.Throws<InvalidOperationException>(
                () => _store.RestoreConfig(lastGood, outside, "port: 2"u8.ToArray(), archiveEdit: false));
        }
        finally
        {
            try
            {
                Directory.Delete(elsewhere, recursive: true);
            }
            catch (IOException)
            {
            }
        }
    }

    [Fact]
    public void 数据根下的默认配置允许回滚()
    {
        byte[] lastGood = "port: 1"u8.ToArray();
        string defaultConfig = Path.Combine(_root, "config.yaml");
        Write(defaultConfig, Encoding.UTF8.GetString("port: 2"u8.ToArray()));

        Assert.Null(_store.RestoreConfig(lastGood, defaultConfig, "port: 2"u8.ToArray(), archiveEdit: false));
        Assert.Equal(lastGood, File.ReadAllBytes(defaultConfig));
    }

    private static void CreateSymlink(string link, string target)
    {
        CreateReparsePoint(link, target, isDirectory: false);
    }

    private static void CreateJunction(string junction, string target)
    {
        CreateReparsePoint(junction, target, isDirectory: true);
    }

    /// <summary>mklink 落盘：文件符号链接无旗标、目录 junction 走 /J（/D 需特权，本机已实证可建）。</summary>
    private static void CreateReparsePoint(string link, string target, bool isDirectory)
    {
        string flag = isDirectory ? "/J " : string.Empty;
        var startInfo = new System.Diagnostics.ProcessStartInfo("cmd.exe")
        {
            Arguments = $"/c mklink {flag}\"{link}\" \"{target}\"",
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
        };
        using var process = System.Diagnostics.Process.Start(startInfo)!;
        process.WaitForExit(10_000);
        if (process.ExitCode != 0)
        {
            throw new InvalidOperationException(
                $"mklink failed: {process.StandardError.ReadToEnd().Trim()} {process.StandardOutput.ReadToEnd().Trim()}");
        }
    }
}
