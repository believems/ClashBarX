using System.IO;
using ClashBarX.Avalonia.Persistence;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>
/// SystemProxyLastServer 持久化字段规格测试（IL3QKX，稿 D11／§13 核1）。
/// record 带默认值 → 旧 JSON 天然兼容；source-gen 按类型登记 → 新字段编译期自动纳入。
/// 两个 Enable 调用点的写入归 AppHost 装配层（L3 真机＋读码覆盖），本层守 JSON 往返与兼容。
/// </summary>
public class SystemProxyLastServerPersistenceTests : IDisposable
{
    private readonly string _path =
        Path.Combine(Path.GetTempPath(), $"clashbarx-lastserver-{Guid.NewGuid():N}.json");
    private readonly ScopedEnv _env;

    public SystemProxyLastServerPersistenceTests()
    {
        _env = new ScopedEnv(
            (ClashBarXPaths.DataRootEnvironmentVariable,
                Path.Combine(Path.GetTempPath(), $"clashbarx-lastserver-root-{Guid.NewGuid():N}")),
            (ClashBarX.Avalonia.Services.ForensicMode.DumpEnvironmentVariable, null));
    }

    public void Dispose()
    {
        _env.Dispose();
        try
        {
            File.Delete(_path);
        }
        catch (IOException)
        {
        }
    }

    [Fact]
    public void 默认值为空串()
    {
        Assert.Equal("", AppSettings.Default.SystemProxyLastServer);
        Assert.Equal("", new AppSettingsStore(_path).Load().SystemProxyLastServer);
    }

    [Fact]
    public void 旧版JSON缺字段时取默认空串()
    {
        File.WriteAllText(_path, "{\"SystemProxyEnabled\":true}");

        AppSettings settings = new AppSettingsStore(_path).Load();

        Assert.True(settings.SystemProxyEnabled);
        Assert.Equal("", settings.SystemProxyLastServer);   // 升级用户不匹配 → 不动（fail-safe）
    }

    [Fact]
    public void 写入值往返逐字一致()
    {
        var store = new AppSettingsStore(_path);
        store.Save(AppSettings.Default with { SystemProxyLastServer = "127.0.0.1:7890" });

        Assert.Equal("127.0.0.1:7890", store.Load().SystemProxyLastServer);

        store.Save(store.Load() with { SystemProxyLastServer = "192.168.1.50:7891" });
        Assert.Equal("192.168.1.50:7891", store.Load().SystemProxyLastServer);
    }

    [Fact]
    public void ServerDisplay形态与注册表写入值同源()
    {
        // 匹配判据要求持久化值＝写进注册表 ProxyServer 的原值（Core ServerDisplay 定义）
        var target = new ClashBarX.Core.SystemProxy.SystemProxyTarget(
            "127.0.0.1", 7890, ClashBarX.Core.SystemProxy.SystemProxyDefaults.DefaultBypassList);
        var store = new AppSettingsStore(_path);
        store.Save(AppSettings.Default with { SystemProxyLastServer = target.ServerDisplay });

        Assert.Equal("127.0.0.1:7890", store.Load().SystemProxyLastServer);
    }
}
