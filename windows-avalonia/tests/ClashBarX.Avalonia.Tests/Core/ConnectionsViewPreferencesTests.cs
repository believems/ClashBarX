using System.IO;
using System.Text.Json;
using ClashBarX.Avalonia.Persistence;
using ClashBarX.Avalonia.ViewModels;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>
/// 连接页筛选/排序记忆规格测试（IL3QHB，PARITY 稿 §2.2 的 L2 层）。
/// 观察器装配本体在 AppHost.SetupConnectionsPage（既有观察器扩展），由 L3 真机与读码覆盖；
/// 本层断言：三字段 roundtrip／默认值（旧 JSON 兼容）／无效值回退、filterText 不落盘反证、
/// setter→落盘链（产品接线同构：IsPreferenceProperty 判定＋Save 与 AppHost 逐字同源）。
/// </summary>
public class ConnectionsViewPreferencesTests : IDisposable
{
    private readonly string _path =
        Path.Combine(Path.GetTempPath(), $"clashbarx-connprefs-{Guid.NewGuid():N}.json");
    private readonly ScopedEnv _env;

    public ConnectionsViewPreferencesTests()
    {
        _env = new ScopedEnv(
            (ClashBarXPaths.DataRootEnvironmentVariable,
                Path.Combine(Path.GetTempPath(), $"clashbarx-connprefs-root-{Guid.NewGuid():N}")),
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

    private static ConnectionsPageViewModel NewPage() =>
        new(_ => Task.CompletedTask, () => Task.CompletedTask, _ => { });

    /// <summary>产品观察器接线同构（AppHost.SetupConnectionsPage 既有观察器的偏好写回段）。</summary>
    private static void WirePersistence(ConnectionsPageViewModel page, AppSettingsStore store) =>
        page.PropertyChanged += (_, e) =>
        {
            if (ConnectionsViewPreferences.IsPreferenceProperty(e.PropertyName))
            {
                ConnectionsViewPreferences.Save(page, store);
            }
        };

    [Fact]
    public void 三字段默认值_旧JSON兼容()
    {
        Assert.Equal("all", AppSettings.Default.ConnectionsTransportFilter);
        Assert.Equal("", AppSettings.Default.ConnectionsSortKey);
        Assert.True(AppSettings.Default.ConnectionsSortDescending);

        File.WriteAllText(_path, "{\"SystemProxyEnabled\":true}");
        AppSettings settings = new AppSettingsStore(_path).Load();

        Assert.True(settings.SystemProxyEnabled);   // 旧字段保留
        Assert.Equal("all", settings.ConnectionsTransportFilter);
        Assert.Equal("", settings.ConnectionsSortKey);
        Assert.True(settings.ConnectionsSortDescending);
        Assert.Equal(ConnectionsTransportFilter.All,
            ConnectionsViewPreferences.ParseTransportFilter(settings.ConnectionsTransportFilter));
        Assert.Equal(ConnectionsSortKey.Default,
            ConnectionsViewPreferences.ParseSortKey(settings.ConnectionsSortKey));
    }

    [Fact]
    public void 三字段往返逐字一致()
    {
        var store = new AppSettingsStore(_path);
        store.Save(AppSettings.Default with
        {
            ConnectionsTransportFilter = "Udp",
            ConnectionsSortKey = "UploadSpeed",
            ConnectionsSortDescending = false,
        });

        AppSettings loaded = new AppSettingsStore(_path).Load();

        Assert.Equal("Udp", loaded.ConnectionsTransportFilter);
        Assert.Equal("UploadSpeed", loaded.ConnectionsSortKey);
        Assert.False(loaded.ConnectionsSortDescending);
        Assert.Equal(ConnectionsTransportFilter.Udp,
            ConnectionsViewPreferences.ParseTransportFilter(loaded.ConnectionsTransportFilter));
        Assert.Equal(ConnectionsSortKey.UploadSpeed,
            ConnectionsViewPreferences.ParseSortKey(loaded.ConnectionsSortKey));
    }

    [Theory]
    [InlineData(ConnectionsTransportFilter.All)]
    [InlineData(ConnectionsTransportFilter.Tcp)]
    [InlineData(ConnectionsTransportFilter.Udp)]
    [InlineData(ConnectionsTransportFilter.Other)]
    public void 传输过滤全值域_ToString往返(ConnectionsTransportFilter value) =>
        Assert.Equal(value, ConnectionsViewPreferences.ParseTransportFilter(value.ToString()));

    [Theory]
    [InlineData(ConnectionsSortKey.Default)]
    [InlineData(ConnectionsSortKey.StartTime)]
    [InlineData(ConnectionsSortKey.DownloadSpeed)]
    [InlineData(ConnectionsSortKey.UploadSpeed)]
    [InlineData(ConnectionsSortKey.Download)]
    [InlineData(ConnectionsSortKey.Upload)]
    [InlineData(ConnectionsSortKey.Total)]
    public void 排序键全值域_ToString往返(ConnectionsSortKey value) =>
        Assert.Equal(value, ConnectionsViewPreferences.ParseSortKey(value.ToString()));

    [Theory]
    [InlineData("bogus")]
    [InlineData("999")]
    [InlineData("")]
    [InlineData(null)]
    [InlineData("All ")]
    public void 传输过滤无效值回退默认(string? value) =>
        Assert.Equal(ConnectionsTransportFilter.All, ConnectionsViewPreferences.ParseTransportFilter(value));

    [Theory]
    [InlineData("bogus")]
    [InlineData("7")]
    [InlineData("")]
    [InlineData(null)]
    public void 排序键无效值回退默认(string? value) =>
        Assert.Equal(ConnectionsSortKey.Default, ConnectionsViewPreferences.ParseSortKey(value));

    [Fact]
    public void 记录默认小写all可解析为All() =>
        Assert.Equal(ConnectionsTransportFilter.All,
            ConnectionsViewPreferences.ParseTransportFilter(AppSettings.Default.ConnectionsTransportFilter));

    [Fact]
    public void Restore回填_设置到VM_搜索词不动()
    {
        ConnectionsPageViewModel page = NewPage();
        page.FilterText = "keyword";

        ConnectionsViewPreferences.Restore(page, AppSettings.Default with
        {
            ConnectionsTransportFilter = "Tcp",
            ConnectionsSortKey = "Download",
            ConnectionsSortDescending = false,
        });

        Assert.Equal(ConnectionsTransportFilter.Tcp, page.TransportFilter);
        Assert.Equal(ConnectionsSortKey.Download, page.SortKey);
        Assert.False(page.IsSortDescending);
        Assert.Equal("keyword", page.FilterText);   // 回填不触碰搜索词
    }

    [Fact]
    public void Restore无效值_VM取默认()
    {
        ConnectionsPageViewModel page = NewPage();

        ConnectionsViewPreferences.Restore(page, AppSettings.Default with
        {
            ConnectionsTransportFilter = "bogus",
            ConnectionsSortKey = "999",
        });

        Assert.Equal(ConnectionsTransportFilter.All, page.TransportFilter);
        Assert.Equal(ConnectionsSortKey.Default, page.SortKey);
        Assert.True(page.IsSortDescending);
    }

    [Fact]
    public void 观察器链_三setter各自落盘()
    {
        ConnectionsPageViewModel page = NewPage();
        var store = new AppSettingsStore(_path);
        WirePersistence(page, store);

        page.TransportFilter = ConnectionsTransportFilter.Udp;
        Assert.Equal("Udp", store.Load().ConnectionsTransportFilter);

        page.SortKey = ConnectionsSortKey.Total;
        Assert.Equal("Total", store.Load().ConnectionsSortKey);

        page.IsSortDescending = false;
        Assert.False(store.Load().ConnectionsSortDescending);
    }

    [Fact]
    public void 观察器链_filterText变更不写盘()
    {
        ConnectionsPageViewModel page = NewPage();
        var store = new AppSettingsStore(_path);
        WirePersistence(page, store);

        page.FilterText = "secret-keyword";

        Assert.False(File.Exists(_path));   // 搜索词变更不触发任何写盘
    }

    [Fact]
    public void filterText不落盘_反证()
    {
        ConnectionsPageViewModel page = NewPage();
        var store = new AppSettingsStore(_path);
        WirePersistence(page, store);
        page.FilterText = "secret-keyword";

        page.SortKey = ConnectionsSortKey.StartTime;   // 触发一次偏好写盘

        string json = File.ReadAllText(_path);
        using JsonDocument document = JsonDocument.Parse(json);
        Assert.DoesNotContain(document.RootElement.EnumerateObject(),
            property => property.Name.Contains("FilterText", StringComparison.OrdinalIgnoreCase));
        Assert.DoesNotContain("secret-keyword", json);
    }

    [Fact]
    public void 写回只动三字段_其余保留()
    {
        var store = new AppSettingsStore(_path);
        store.Save(AppSettings.Default with { SystemProxyEnabled = true, Language = "en" });
        ConnectionsPageViewModel page = NewPage();
        WirePersistence(page, store);

        page.IsSortDescending = false;

        AppSettings loaded = store.Load();
        Assert.True(loaded.SystemProxyEnabled);
        Assert.Equal("en", loaded.Language);
        Assert.False(loaded.ConnectionsSortDescending);
    }

    [Fact]
    public void IsPreferenceProperty判定_三键真其余假()
    {
        Assert.True(ConnectionsViewPreferences.IsPreferenceProperty(nameof(ConnectionsPageViewModel.TransportFilter)));
        Assert.True(ConnectionsViewPreferences.IsPreferenceProperty(nameof(ConnectionsPageViewModel.SortKey)));
        Assert.True(ConnectionsViewPreferences.IsPreferenceProperty(nameof(ConnectionsPageViewModel.IsSortDescending)));
        Assert.False(ConnectionsViewPreferences.IsPreferenceProperty(nameof(ConnectionsPageViewModel.FilterText)));
        Assert.False(ConnectionsViewPreferences.IsPreferenceProperty(nameof(ConnectionsPageViewModel.ShowsStatistics)));
        Assert.False(ConnectionsViewPreferences.IsPreferenceProperty(null));
    }
}
