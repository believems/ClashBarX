using System.IO;
using System.Text.Json;
using ClashBarX.Avalonia.Persistence;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>设置持久化规格测试（含旧 JSON 兼容——新字段带默认值）。</summary>
public class AppSettingsStoreTests : IDisposable
{
    private readonly string _path = Path.Combine(Path.GetTempPath(), $"clashbarx-settings-{Guid.NewGuid():N}.json");
    private readonly ScopedEnv _env;

    public AppSettingsStoreTests()
    {
        // 数据根重定向到临时目录（照源隔离手法：显式临时文件路径），并清取证冻结开关——
        // Avalonia 版 Save 在 CLASHBARX_VISUAL_DUMP 模式下冻结写回，不清会让往返用例假失败
        _env = new ScopedEnv(
            (ClashBarXPaths.DataRootEnvironmentVariable,
                Path.Combine(Path.GetTempPath(), $"clashbarx-settings-root-{Guid.NewGuid():N}")),
            (ClashBarX.Avalonia.Services.ForensicMode.DumpEnvironmentVariable, null));
    }

    [Fact]
    public void 文件不存在返回默认值()
    {
        var store = new AppSettingsStore(_path);

        AppSettings settings = store.Load();

        Assert.False(settings.SystemProxyEnabled);
        Assert.False(settings.ProxyGuardEnabled);
        Assert.Equal(300, settings.ProxyGuardIntervalSeconds);
        Assert.False(settings.CoreSetupGuideShown);
    }

    [Fact]
    public void 旧版JSON只有系统代理字段时守护字段取默认值()
    {
        File.WriteAllText(_path, "{\"SystemProxyEnabled\":true}");

        AppSettings settings = new AppSettingsStore(_path).Load();

        Assert.True(settings.SystemProxyEnabled);   // 旧字段保留
        Assert.False(settings.ProxyGuardEnabled);   // 新字段默认
        Assert.Equal(300, settings.ProxyGuardIntervalSeconds);
        Assert.False(settings.CoreSetupGuideShown);   // 新字段默认：升级上来的用户首次启动仍会看到无内核引导
    }

    [Fact]
    public void 旧版JSON缺静默启动字段时默认开()
    {
        File.WriteAllText(_path, "{\"SystemProxyEnabled\":true}");

        AppSettings settings = new AppSettingsStore(_path).Load();

        Assert.True(settings.SilentStartupEnabled);   // 升级用户默认静默进托盘（IL28TK 默认行为）
    }

    [Fact]
    public void 旧版JSON缺启动自动开启系统代理字段时默认关()
    {
        File.WriteAllText(_path, "{\"SystemProxyEnabled\":true}");

        AppSettings settings = new AppSettingsStore(_path).Load();

        Assert.False(settings.AutoEnableSystemProxyOnLaunch);   // opt-in：升级用户不会被静默改行为（IL28TQ）
    }

    [Fact]
    public void 启动自动开启系统代理开启态可往返()
    {
        var store = new AppSettingsStore(_path);
        store.Save(store.Load() with { AutoEnableSystemProxyOnLaunch = true });

        Assert.True(new AppSettingsStore(_path).Load().AutoEnableSystemProxyOnLaunch);
    }

    [Fact]
    public void 静默启动关闭态可往返()
    {
        var store = new AppSettingsStore(_path);
        store.Save(new AppSettings(SystemProxyEnabled: false, SilentStartupEnabled: false));

        Assert.False(store.Load().SilentStartupEnabled);
    }

    [Fact]
    public void 无内核引导已展示标记可往返()
    {
        var store = new AppSettingsStore(_path);
        store.Save(new AppSettings(SystemProxyEnabled: false, CoreSetupGuideShown: true));

        Assert.True(store.Load().CoreSetupGuideShown);
    }

    [Fact]
    public void 新版字段完整往返()
    {
        var store = new AppSettingsStore(_path);
        store.Save(new AppSettings(
            SystemProxyEnabled: true,
            ProxyGuardEnabled: true,
            ProxyGuardIntervalSeconds: 45));

        AppSettings loaded = store.Load();

        Assert.True(loaded.SystemProxyEnabled);
        Assert.True(loaded.ProxyGuardEnabled);
        Assert.Equal(45, loaded.ProxyGuardIntervalSeconds);
    }

    [Theory]
    [InlineData("not json at all")]
    [InlineData("{\"SystemProxyEnabled\":")]
    public void 损坏JSON回退默认值(string content)
    {
        File.WriteAllText(_path, content);

        AppSettings settings = new AppSettingsStore(_path).Load();

        Assert.Equal(AppSettings.Default, settings);
    }

    [Fact]
    public void Save写入缩进JSON且字段完整()
    {
        var store = new AppSettingsStore(_path);
        store.Save(new AppSettings(false, true, 60));

        using JsonDocument document = JsonDocument.Parse(File.ReadAllText(_path));
        Assert.True(document.RootElement.GetProperty("ProxyGuardEnabled").GetBoolean());
        Assert.Equal(60, document.RootElement.GetProperty("ProxyGuardIntervalSeconds").GetInt32());
    }

    public void Dispose()
    {
        if (File.Exists(_path))
        {
            File.Delete(_path);
        }

        _env.Dispose();
    }
}
