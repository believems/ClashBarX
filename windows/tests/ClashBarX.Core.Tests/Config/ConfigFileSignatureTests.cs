using ClashBarX.Core.Config;

namespace ClashBarX.Core.Tests.Config;

/// <summary>
/// 配置文件签名三元组规格（W2：mtime + size + fileNumber，对齐 Mac B1）。
/// fileNumber 维度依赖 App 层注入的 FileNumberResolver（Core 分层红线零 P/Invoke），
/// 真实解析器行为在 Avalonia.Tests（Interop/FileIdentity）覆盖；本套件覆盖解析器无关语义。
/// </summary>
public class ConfigFileSignatureTests : IDisposable
{
    private readonly string _directory =
        Path.Combine(Path.GetTempPath(), "clashbarx-sig-" + Path.GetRandomFileName());

    public ConfigFileSignatureTests() => Directory.CreateDirectory(_directory);

    public void Dispose()
    {
        ConfigFileSignature.FileNumberResolver = null;
        try
        {
            Directory.Delete(_directory, recursive: true);
        }
        catch (IOException)
        {
        }
    }

    private string FilePath(string name = "a.yaml") => Path.Combine(_directory, name);

    [Fact]
    public void 缺失文件返回null()
    {
        Assert.Null(ConfigFileSignature.Read(FilePath("missing.yaml")));
    }

    [Fact]
    public void 未装配解析器时fileNumber退化而为0()
    {
        File.WriteAllText(FilePath(), "port: 1");

        ConfigFileSignature signature = ConfigFileSignature.Read(FilePath())!.Value;

        Assert.Equal(0ul, signature.FileNumber);
    }

    [Fact]
    public void 注入解析器时签名携带身份()
    {
        File.WriteAllText(FilePath(), "port: 1");
        ConfigFileSignature.FileNumberResolver = _ => 0x12345678ABCDEF;

        ConfigFileSignature signature = ConfigFileSignature.Read(FilePath())!.Value;

        Assert.Equal(0x12345678ABCDEFul, signature.FileNumber);
    }

    [Fact]
    public void 就地改写后内容变化签名必变()
    {
        File.WriteAllText(FilePath(), "port: 1");
        ConfigFileSignature before = ConfigFileSignature.Read(FilePath())!.Value;
        Thread.Sleep(20);
        File.WriteAllText(FilePath(), "port: 111111111111");
        ConfigFileSignature after = ConfigFileSignature.Read(FilePath())!.Value;

        Assert.NotEqual(before, after);
    }
}
