using ClashBarX.Avalonia.Interop;
using ClashBarX.Core.Config;

namespace ClashBarX.Avalonia.Tests.Config;

/// <summary>
/// 文件身份解析器真机行为（W2 签名三元组 fileNumber；Core 分层红线零 P/Invoke，
/// 解析器本体在 App 层 Interop——真实 P/Invoke 行为本套件覆盖）。
/// </summary>
public class FileIdentityTests : IDisposable
{
    private readonly string _directory =
        Path.Combine(Path.GetTempPath(), "clashbarx-fileid-" + Path.GetRandomFileName());

    public FileIdentityTests()
    {
        ConfigFileSignature.FileNumberResolver = FileIdentity.ReadFileNumber;   // 每用例统一装配（防跨用例静态态漂移）
        Directory.CreateDirectory(_directory);
    }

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
    public void 解析器注入后真实文件身份非零()
    {
        string path = FilePath();
        File.WriteAllText(path, "port: 1");
        ConfigFileSignature.FileNumberResolver = FileIdentity.ReadFileNumber;

        ConfigFileSignature signature = ConfigFileSignature.Read(path)!.Value;

        Assert.NotEqual(0ul, signature.FileNumber);
    }

    [Fact]
    public void 同内容不同文件身份可区分()
    {
        // mtime/size 全同（同秒同长度）时，旧二元组无法区分「文件被整体替换」；
        // fileNumber（卷序列号+文件索引）补上身份维度
        File.WriteAllText(FilePath("a.yaml"), "port: 1");
        File.WriteAllText(FilePath("b.yaml"), "port: 1");

        ConfigFileSignature? a = ConfigFileSignature.Read(FilePath("a.yaml"));
        ConfigFileSignature? b = ConfigFileSignature.Read(FilePath("b.yaml"));

        Assert.NotNull(a);
        Assert.NotNull(b);
        Assert.NotEqual(a!.Value.FileNumber, b!.Value.FileNumber);
    }

    [Fact]
    public void 原子替换写后身份前进()
    {
        // 同路径 .tmp 写好后 Move 覆盖＝新文件新索引：mtime/size 可能相同，身份必须可辨
        File.WriteAllText(FilePath(), "port: 1");
        ConfigFileSignature before = ConfigFileSignature.Read(FilePath())!.Value;

        string temporary = FilePath() + ".tmp";
        File.WriteAllText(temporary, "port: 2");
        File.Move(temporary, FilePath(), overwrite: true);
        ConfigFileSignature after = ConfigFileSignature.Read(FilePath())!.Value;

        Assert.NotEqual(before.FileNumber, after.FileNumber);
    }

    [Fact]
    public void 缺失文件解析器返回null()
    {
        Assert.Null(FileIdentity.ReadFileNumber(FilePath("missing.yaml")));
    }
}
