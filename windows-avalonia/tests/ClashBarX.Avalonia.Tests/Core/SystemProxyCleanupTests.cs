using System.IO;
using ClashBarX.Avalonia.Persistence;
using ClashBarX.Avalonia.Services;
using ClashBarX.Core.SystemProxy;
using Microsoft.Win32;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>
/// --cleanup-proxy 六要素匹配判据表驱动单测（IL3QKX，稿 V4b／D11）。
/// 隔离注册表子键（broadcast:false 不打扰系统）＋临时设置文件；
/// 每条断言注册表前后逐字对比（ProxyEnable/ProxyServer/ProxyOverride 三值），不只看开关。
/// 六要素：①本应用值＋本地 host＋开关 1→清；②值不等→不动；③远程 host→不动；
/// ④字段空→不动；⑤开关已 0→不动；⑥读取失败→不动（fail-safe）。
/// </summary>
public class SystemProxyCleanupTests : IDisposable
{
    private readonly string _testKeyPath = $@"Software\ClashBarX-Tests\{Guid.NewGuid():N}";
    private readonly string _settingsPath =
        Path.Combine(Path.GetTempPath(), $"clashbarx-cleanup-{Guid.NewGuid():N}.json");

    public void Dispose()
    {
        Registry.CurrentUser.DeleteSubKeyTree(_testKeyPath, throwOnMissingSubKey: false);
        try
        {
            File.Delete(_settingsPath);
        }
        catch (IOException)
        {
            // 锁定用例的句柄已释放；残留无害
        }
    }

    private WindowsSystemProxyController CreateController() => new(registryPath: _testKeyPath, broadcast: false);

    private AppSettingsStore CreateStore() => new(_settingsPath);

    private void SaveLastServer(string value) =>
        CreateStore().Save(AppSettings.Default with { SystemProxyLastServer = value });

    /// <summary>原始三值快照（独立于 Controller.Read，逐字对比用）。</summary>
    private (int Enable, string? Server, string? Override) ReadRaw()
    {
        using RegistryKey? key = Registry.CurrentUser.OpenSubKey(_testKeyPath);
        if (key == null)
        {
            return (0, null, null);
        }

        return (key.GetValue("ProxyEnable") is int v ? v : 0,
            key.GetValue("ProxyServer") as string,
            key.GetValue("ProxyOverride") as string);
    }

    public static TheoryData<string> Cases => new()
    {
        "match_local_clean",
        "value_mismatch_untouched",
        "remote_host_untouched",
        "empty_field_untouched",
        "already_disabled_untouched",
        "registry_read_failure_untouched",
        "settings_unreadable_untouched",
        "localhost_case_insensitive_clean",
        "verbatim_whitespace_mismatch_untouched",
        "null_field_untouched",
    };

    [Theory]
    [MemberData(nameof(Cases))]
    public void 六要素匹配判据表驱动(string caseName)
    {
        WindowsSystemProxyController controller = CreateController();
        AppSettingsStore store = CreateStore();
        bool expectClean;
        switch (caseName)
        {
            case "match_local_clean":
                controller.Enable(new SystemProxyTarget("127.0.0.1", 7890, SystemProxyDefaults.DefaultBypassList));
                SaveLastServer("127.0.0.1:7890");
                expectClean = true;
                break;
            case "value_mismatch_untouched":
                controller.Enable(new SystemProxyTarget("127.0.0.1", 7890, SystemProxyDefaults.DefaultBypassList));
                SaveLastServer("127.0.0.1:9999");   // 用户改过端口
                expectClean = false;
                break;
            case "remote_host_untouched":
                controller.Enable(new SystemProxyTarget("192.168.1.50", 7890, SystemProxyDefaults.DefaultBypassList));
                SaveLastServer("192.168.1.50:7890");   // 远程内核可能仍在跑（D12 不清）
                expectClean = false;
                break;
            case "empty_field_untouched":
                controller.Enable(new SystemProxyTarget("127.0.0.1", 7890, SystemProxyDefaults.DefaultBypassList));
                SaveLastServer("");   // 旧版本升级上来未再 Enable
                expectClean = false;
                break;
            case "already_disabled_untouched":
                controller.Enable(new SystemProxyTarget("127.0.0.1", 7890, SystemProxyDefaults.DefaultBypassList));
                controller.Disable();
                SaveLastServer("127.0.0.1:7890");   // Disable 有意保留 LastServer，开关 0 不触发
                expectClean = false;
                break;
            case "registry_read_failure_untouched":
                // 300 字符键名组件超注册表 255 上限 → OpenSubKey 抛 ArgumentException（实证）
                controller = new WindowsSystemProxyController(
                    registryPath: _testKeyPath + "\\" + new string('x', 300), broadcast: false);
                SaveLastServer("127.0.0.1:7890");
                expectClean = false;
                break;
            case "settings_unreadable_untouched":
                controller.Enable(new SystemProxyTarget("127.0.0.1", 7890, SystemProxyDefaults.DefaultBypassList));
                SaveLastServer("127.0.0.1:7890");
                expectClean = false;
                break;
            case "localhost_case_insensitive_clean":
                controller.Enable(new SystemProxyTarget("LOCALHOST", 7890, SystemProxyDefaults.DefaultBypassList));
                SaveLastServer("LOCALHOST:7890");   // host 白名单大小写不敏感
                expectClean = true;
                break;
            case "verbatim_whitespace_mismatch_untouched":
                controller.Enable(new SystemProxyTarget("127.0.0.1", 7890, SystemProxyDefaults.DefaultBypassList));
                SaveLastServer("127.0.0.1:7890 ");   // 逐字匹配：尾随空格即不等
                expectClean = false;
                break;
            case "null_field_untouched":
                controller.Enable(new SystemProxyTarget("127.0.0.1", 7890, SystemProxyDefaults.DefaultBypassList));
                File.WriteAllText(_settingsPath, "{\"SystemProxyEnabled\":true,\"SystemProxyLastServer\":null}");
                expectClean = false;
                break;
            default:
                throw new ArgumentOutOfRangeException(nameof(caseName), caseName);
        }

        // 设置文件不可读：独占句柄锁住（Load 捕 IOException 回落 Default → 字段空 → 不动）
        FileStream? lockStream = caseName == "settings_unreadable_untouched"
            ? new FileStream(_settingsPath, FileMode.Open, FileAccess.Read, FileShare.None)
            : null;
        try
        {
            (int Enable, string? Server, string? Override) before = ReadRaw();

            bool cleaned = SystemProxyCleanup.TryCleanupMatchingProxy(controller, store);

            (int Enable, string? Server, string? Override) after = ReadRaw();
            Assert.Equal(expectClean, cleaned);
            if (expectClean)
            {
                Assert.Equal(1, before.Enable);
                Assert.Equal(0, after.Enable);                       // 只翻开关
                Assert.Equal(before.Server, after.Server);           // Server 保留
                Assert.Equal(before.Override, after.Override);       // Override 保留
            }
            else if (caseName != "registry_read_failure_untouched")
            {
                // 不动＝三值逐字不变（注册表读取失败用例无有效键可比，只断言返回 false 不抛）
                Assert.Equal(before, after);
            }
        }
        finally
        {
            lockStream?.Dispose();
        }
    }
}
