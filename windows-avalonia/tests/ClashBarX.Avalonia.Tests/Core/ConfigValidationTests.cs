using System.IO;
using ClashBarX.Avalonia.Persistence;
using ClashBarX.Avalonia.Services;
using ClashBarX.Avalonia.Tests.TestInfrastructure;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>
/// 配置 -t 预校验规格测试（IL3QHH，PARITY 稿 §2.3 的 L1 层）。
/// 批处理假内核做真实子进程验证（MihomoProcessManagerTests 同型，仅可在 Windows 上运行）：
/// 好/坏临时 YAML fixture 的通过/失败态、参数形态 -d/-f/-t、工作目录、合并输出、
/// 退出码传递、超时杀进程、二进制缺失、不触碰常驻状态机。
/// 真 mihomo -t 的输出格式与生成版场景归 L3 真机取证（稿未确证项 3）。
/// </summary>
public class ConfigValidationTests
{
    private const string GoodYaml = """
        mixed-port: 7890
        allow-lan: false
        mode: rule
        proxies:
          - name: node-a
            type: ss
            server: 127.0.0.1
            port: 8388
            cipher: aes-256-gcm
            password: test
        """;

    // 故意语法错误（缩进错乱＋未闭合流序列）；BROKEN 标记供假内核判定坏 fixture
    private const string BadYaml = """
        mixed-port: 7890
        proxies:
          - name: node-a
           type: ss
          BROKEN: [unclosed
        """;

    /// <summary>假校验内核：参数须以 -t 结尾；配置含 BROKEN → stderr 报错＋exit 1，否则 exit 0。</summary>
    private static string CreateValidatorCore(string directory)
    {
        string binaryPath = Path.Combine(directory, "fake-mihomo.bat");
        File.WriteAllText(binaryPath,
            "@echo off\r\n" +
            "if not \"%~5\"==\"-t\" (echo missing -t flag 1>&2 & exit /b 2)\r\n" +
            "findstr /c:\"BROKEN\" \"%~4\" >nul 2>&1\r\n" +
            "if %errorlevel%==0 (\r\n" +
            "  echo mihomo: config file syntax error: line 5: mapping values are not allowed here 1>&2\r\n" +
            "  exit /b 1\r\n" +
            ")\r\n" +
            "exit /b 0\r\n");
        return binaryPath;
    }

    private static (string Directory, string BinaryPath, string ConfigPath) CreateFixture(string yaml)
    {
        string directory = Path.Combine(Path.GetTempPath(), "clashbarx-validate-tests-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(directory);
        string configPath = Path.Combine(directory, "config.yaml");
        File.WriteAllText(configPath, yaml);
        return (directory, CreateValidatorCore(directory), configPath);
    }

    [Fact]
    public async Task 好fixture_通过_退出码0_零输出()
    {
        (string directory, string binaryPath, string configPath) = CreateFixture(GoodYaml);
        try
        {
            using var manager = new MihomoProcessManager(binaryPath);

            ConfigValidationResult result = await manager.ValidateConfigAsync(configPath, directory);

            Assert.True(result.IsValid);
            Assert.Equal(0, result.ExitCode);
            Assert.Equal(string.Empty, result.Output);
            Assert.False(result.TimedOut);
        }
        finally
        {
            AppTestHelper.CleanupDirectory(directory);
        }
    }

    [Fact]
    public async Task 坏fixture_失败_退出码1_错误全文非空()
    {
        (string directory, string binaryPath, string configPath) = CreateFixture(BadYaml);
        try
        {
            using var manager = new MihomoProcessManager(binaryPath);

            ConfigValidationResult result = await manager.ValidateConfigAsync(configPath, directory);

            Assert.False(result.IsValid);
            Assert.Equal(1, result.ExitCode);
            Assert.Contains("syntax error", result.Output);
            Assert.Contains("line 5", result.Output);   // 行号详情可展示
        }
        finally
        {
            AppTestHelper.CleanupDirectory(directory);
        }
    }

    [Fact]
    public async Task 参数形态_d_f_t_与工作目录传递()
    {
        string directory = Path.Combine(Path.GetTempPath(), "clashbarx-validate-tests-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(directory);
        try
        {
            string configPath = Path.Combine(directory, "config.yaml");
            File.WriteAllText(configPath, GoodYaml);
            string binaryPath = Path.Combine(directory, "fake-echo-args.bat");
            File.WriteAllText(binaryPath, "@echo off\r\necho args=%*\r\necho cd=%CD%\r\nexit /b 0\r\n");
            using var manager = new MihomoProcessManager(binaryPath);

            ConfigValidationResult result = await manager.ValidateConfigAsync(configPath, directory);

            Assert.True(result.IsValid);
            Assert.Contains($"args=-d {directory} -f {configPath} -t", result.Output);
            Assert.Contains($"cd={directory}", result.Output);
        }
        finally
        {
            AppTestHelper.CleanupDirectory(directory);
        }
    }

    [Fact]
    public async Task 未显式工作目录_按配置路径推导()
    {
        string directory = Path.Combine(Path.GetTempPath(), "clashbarx-validate-tests-" + Guid.NewGuid().ToString("N"));
        string configDir = Path.Combine(directory, "config");
        Directory.CreateDirectory(configDir);
        try
        {
            string configPath = Path.Combine(configDir, "config.yaml");
            File.WriteAllText(configPath, GoodYaml);
            string binaryPath = Path.Combine(directory, "fake-echo-cd.bat");
            File.WriteAllText(binaryPath, "@echo off\r\necho cd=%CD%\r\nexit /b 0\r\n");
            using var manager = new MihomoProcessManager(binaryPath);

            ConfigValidationResult result = await manager.ValidateConfigAsync(configPath);

            // ResolveWorkingDirectory：目录名为 config 时取父目录（StartCore 同型推导）
            Assert.Contains($"cd={directory}", result.Output);
        }
        finally
        {
            AppTestHelper.CleanupDirectory(directory);
        }
    }

    [Fact]
    public async Task 合并stdout与stderr全文()
    {
        string directory = Path.Combine(Path.GetTempPath(), "clashbarx-validate-tests-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(directory);
        try
        {
            string configPath = Path.Combine(directory, "config.yaml");
            File.WriteAllText(configPath, GoodYaml);
            string binaryPath = Path.Combine(directory, "fake-both-streams.bat");
            File.WriteAllText(binaryPath, "@echo off\r\necho out-line\r\necho err-line 1>&2\r\nexit /b 1\r\n");
            using var manager = new MihomoProcessManager(binaryPath);

            ConfigValidationResult result = await manager.ValidateConfigAsync(configPath, directory);

            Assert.False(result.IsValid);
            Assert.Equal(1, result.ExitCode);
            Assert.Contains("out-line", result.Output);
            Assert.Contains("err-line", result.Output);
        }
        finally
        {
            AppTestHelper.CleanupDirectory(directory);
        }
    }

    [Fact]
    public async Task 超时_杀进程_TimedOut失败态()
    {
        (string directory, string binaryPath) = AppTestHelper.CreateSleepCore();
        try
        {
            string configPath = Path.Combine(directory, "config.yaml");
            File.WriteAllText(configPath, GoodYaml);
            using var manager = new MihomoProcessManager(binaryPath);

            ConfigValidationResult result = await manager.ValidateConfigAsync(
                configPath, directory, timeoutMilliseconds: 500);

            Assert.False(result.IsValid);
            Assert.True(result.TimedOut);
            Assert.Equal(-1, result.ExitCode);
        }
        finally
        {
            AppTestHelper.CleanupDirectory(directory);
        }
    }

    [Fact]
    public async Task 二进制缺失_抛解析异常()
    {
        string directory = Path.Combine(Path.GetTempPath(), "clashbarx-validate-tests-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(directory);
        try
        {
            using var manager = new MihomoProcessManager(Path.Combine(directory, "missing-mihomo.exe"));

            await Assert.ThrowsAsync<MihomoBinaryResolutionException>(
                () => manager.ValidateConfigAsync(Path.Combine(directory, "config.yaml"), directory));
        }
        finally
        {
            AppTestHelper.CleanupDirectory(directory);
        }
    }

    [Fact]
    public async Task 校验不触碰常驻状态机()
    {
        (string directory, string binaryPath, string configPath) = CreateFixture(GoodYaml);
        try
        {
            using var manager = new MihomoProcessManager(binaryPath);

            await manager.ValidateConfigAsync(configPath, directory);

            Assert.Equal(CoreLifecycleStatus.Stopped, manager.Status);
            Assert.Null(manager.RunningProcessId);
            Assert.False(manager.IsRunning);
        }
        finally
        {
            AppTestHelper.CleanupDirectory(directory);
        }
    }
}

/// <summary>详情纯逻辑规格测试（IL3QHH 的 L2 层：geo 特征表逐字对齐 Mac＋归一化）。
/// overlay 可见性/复制装配本体在 MainWindow code-behind，由 L3 真机与读码覆盖。</summary>
public class ConfigValidationDetailsTests
{
    [Theory]
    [InlineData("geoip")]
    [InlineData("geosite")]
    [InlineData("mmdb")]
    [InlineData("geox-url")]
    [InlineData("geodata")]
    [InlineData("country.mmdb")]
    [InlineData("geosite.dat")]
    [InlineData("geoip.dat")]
    [InlineData(".metadb")]
    [InlineData("geolite")]
    [InlineData("asn")]
    public void Geo特征_任一命中即判定相关(string needle) =>
        Assert.True(ConfigValidationDetails.LooksGeoRelated($"load {needle} failed: file not found"));

    [Fact]
    public void Geo特征_大小写不敏感() =>
        Assert.True(ConfigValidationDetails.LooksGeoRelated("GEOIP.dat verification failed"));

    [Theory]
    [InlineData("syntax error: line 5: mapping values are not allowed here")]
    [InlineData("proxy 0: unsupport proxy type: hysteria")]
    [InlineData("")]
    public void Geo特征_无关错误不误报(string details) =>
        Assert.False(ConfigValidationDetails.LooksGeoRelated(details));

    [Fact]
    public void 归一化_去首尾空白() =>
        Assert.Equal("error line", ConfigValidationDetails.Normalize("  error line \r\n"));

    [Fact]
    public void 归一化_null与空安全()
    {
        Assert.Equal(string.Empty, ConfigValidationDetails.Normalize(null));
        Assert.Equal(string.Empty, ConfigValidationDetails.Normalize("   "));
    }
}
