using ClashBarX.Core.ServiceChecks;
using ClashBarX.Core.Tests.TestInfrastructure;

namespace ClashBarX.Core.Tests.ServiceChecks;

/// <summary>服务连通性检查纯逻辑单测（源：ServiceCheckTests.swift 16 条对齐；
/// 零 WPF 引用，保 Linux 分层红线）。</summary>
public class ServiceCheckEntryTests
{
    [Fact]
    public void 条目JSON编解码往返()
    {
        var entry = new ServiceCheckEntry(
            Guid.NewGuid(), "GitHub", new Uri("https://github.com"), isEnabled: false);
        var options = new System.Text.Json.JsonSerializerOptions
        {
            PropertyNamingPolicy = System.Text.Json.JsonNamingPolicy.CamelCase,
            PropertyNameCaseInsensitive = true,
        };
        string json = System.Text.Json.JsonSerializer.Serialize(new[] { entry }, options);

        // 字段形态对齐 Mac Codable（id/name/url/isEnabled）
        Assert.Contains("\"id\":", json);
        Assert.Contains("\"isEnabled\":", json);

        var decoded = System.Text.Json.JsonSerializer.Deserialize<List<ServiceCheckEntry>>(json, options);

        Assert.Equal(new[] { entry }, decoded);
    }

    [Fact]
    public void 损坏JSON解码抛出由仓库容错()
    {
        Assert.ThrowsAny<System.Text.Json.JsonException>(() =>
            System.Text.Json.JsonSerializer.Deserialize<List<ServiceCheckEntry>>("junk"));
    }

    [Fact]
    public void 校验接受HTTP与HTTPS并trim名称()
    {
        Assert.NotNull(ServiceCheckEntry.TryValidate("OA", "https://oa.example.com"));
        Assert.NotNull(ServiceCheckEntry.TryValidate("OA", "http://10.0.0.1:8080/"));
        Assert.Equal(
            "OA",
            ServiceCheckEntry.TryValidate(" OA ", " https://oa.example.com ")?.Name);
    }

    [Fact]
    public void 校验拒绝非法输入()
    {
        Assert.Null(ServiceCheckEntry.TryValidate("", "https://example.com"));
        Assert.Null(ServiceCheckEntry.TryValidate("   ", "https://example.com"));
        Assert.Null(ServiceCheckEntry.TryValidate("OA", "ftp://example.com"));
        Assert.Null(ServiceCheckEntry.TryValidate("OA", "example.com"));
        Assert.Null(ServiceCheckEntry.TryValidate("OA", "https://"));
    }
}

public class ServiceCheckScheduleTests
{
    [Fact]
    public void 开面板立即刷新()
    {
        Assert.True(ServiceCheckSchedule.ShouldRefresh(
            panelPresented: true, lastRefreshAt: null, now: DateTimeOffset.Now, interval: TimeSpan.FromSeconds(60)));
    }

    [Fact]
    public void 距上次刷新超过间隔即刷新()
    {
        DateTimeOffset now = DateTimeOffset.Now;
        Assert.True(ServiceCheckSchedule.ShouldRefresh(
            true, now.AddSeconds(-60), now, TimeSpan.FromSeconds(60)));
    }

    [Fact]
    public void 未到间隔不刷新()
    {
        DateTimeOffset now = DateTimeOffset.Now;
        Assert.False(ServiceCheckSchedule.ShouldRefresh(
            true, now.AddSeconds(-30), now, TimeSpan.FromSeconds(60)));
    }

    [Fact]
    public void 面板关闭永不刷新()
    {
        DateTimeOffset now = DateTimeOffset.Now;
        Assert.False(ServiceCheckSchedule.ShouldRefresh(
            false, null, now, TimeSpan.FromSeconds(60)));
        Assert.False(ServiceCheckSchedule.ShouldRefresh(
            false, now.AddSeconds(-120), now, TimeSpan.FromSeconds(60)));
    }
}

/// <summary>mock 探测器（源：MockServiceCheckProber）：按 URL 定outcome、记探测轨迹；
/// Task.Yield 保证调用方先观察到中途态（Pending），对齐 Mac 的 Task 调度时序。</summary>
internal sealed class MockServiceCheckProber : IServiceCheckProber
{
    private readonly object _gate = new();
    private readonly Dictionary<Uri, ServiceCheckStatus> _outcomes = new();
    private readonly List<Uri> _probedUrls = new();

    public MockServiceCheckProber(Dictionary<Uri, ServiceCheckStatus>? outcomes = null)
    {
        if (outcomes != null)
        {
            _outcomes = outcomes;
        }
    }

    public int ProbeCount
    {
        get
        {
            lock (_gate)
            {
                return _probedUrls.Count;
            }
        }
    }

    public IReadOnlyList<Uri> ProbedUrls
    {
        get
        {
            lock (_gate)
            {
                return _probedUrls.ToArray();
            }
        }
    }

    public void ResetCounters()
    {
        lock (_gate)
        {
            _probedUrls.Clear();
        }
    }

    public async Task<ServiceCheckStatus> ProbeAsync(Uri url, CancellationToken cancellationToken = default)
    {
        await Task.Yield();
        lock (_gate)
        {
            _probedUrls.Add(url);
            return _outcomes.TryGetValue(url, out ServiceCheckStatus? status)
                ? status
                : ServiceCheckStatus.Failed("unexpected URL");
        }
    }
}

public class ServiceCheckStoreTests
{
    /// <summary>假持久化通道（对齐 App 层 settings 桥的注入形态）。</summary>
    private sealed class FakeStorage
    {
        public string Json = "";
    }

    private readonly FakeStorage _storage = new();

    private ServiceCheckStore MakeStore(MockServiceCheckProber prober) =>
        new(prober, loadJson: () => _storage.Json, persistJson: json => _storage.Json = json);

    private static Uri MakeUrl(string host) => new($"https://{host}");

    private static ServiceCheckEntry Entry(string name, Uri url, bool isEnabled = true) =>
        new(name, url, isEnabled);

    [Fact]
    public async Task 条目持久化跨实例()
    {
        var entry = Entry("GitHub", MakeUrl("github.com"));
        using (var first = MakeStore(new MockServiceCheckProber()))
        {
            first.AddEntry(entry);
        }

        using var second = MakeStore(new MockServiceCheckProber());
        Assert.Equal(new[] { entry }, second.Entries);
    }

    [Fact]
    public void 损坏持久化数据回空条目()
    {
        _storage.Json = "not-a-json";
        using var store = MakeStore(new MockServiceCheckProber());
        Assert.Empty(store.Entries);
    }

    [Fact]
    public async Task 三态探测结果全链归位()
    {
        Uri okUrl = MakeUrl("ok.example.com");
        Uri failedUrl = MakeUrl("failed.example.com");
        Uri timeoutUrl = MakeUrl("timeout.example.com");
        var prober = new MockServiceCheckProber(new Dictionary<Uri, ServiceCheckStatus>
        {
            [okUrl] = ServiceCheckStatus.Ok(120),
            [failedUrl] = ServiceCheckStatus.Failed("Connection refused"),
            [timeoutUrl] = ServiceCheckStatus.Failed("Timeout"),
        });
        using var store = MakeStore(prober);
        ServiceCheckEntry okEntry = Entry("A", okUrl);
        ServiceCheckEntry failedEntry = Entry("B", failedUrl);
        ServiceCheckEntry timeoutEntry = Entry("C", timeoutUrl);
        store.AddEntry(okEntry);
        store.AddEntry(failedEntry);
        store.AddEntry(timeoutEntry);

        store.SetPanelPresented(true);

        await TestAsyncHelper.WaitUntilAsync(
            () => store.StatusOf(okEntry.Id) == ServiceCheckStatus.Ok(120)
                && store.StatusOf(failedEntry.Id) == ServiceCheckStatus.Failed("Connection refused")
                && store.StatusOf(timeoutEntry.Id) == ServiceCheckStatus.Failed("Timeout"),
            "三态探测结果归位");
    }

    [Fact]
    public async Task 停用条目零探测()
    {
        Uri enabledUrl = MakeUrl("enabled.example.com");
        Uri disabledUrl = MakeUrl("disabled.example.com");
        var prober = new MockServiceCheckProber(new Dictionary<Uri, ServiceCheckStatus>
        {
            [enabledUrl] = ServiceCheckStatus.Ok(60),
        });
        using var store = MakeStore(prober);
        ServiceCheckEntry enabledEntry = Entry("A", enabledUrl);
        ServiceCheckEntry disabledEntry = Entry("B", disabledUrl, isEnabled: false);
        store.AddEntry(enabledEntry);
        store.AddEntry(disabledEntry);

        store.SetPanelPresented(true);

        Assert.Equal(ServiceCheckStatus.Disabled, store.StatusOf(disabledEntry.Id));
        await TestAsyncHelper.WaitUntilAsync(
            () => store.StatusOf(enabledEntry.Id) == ServiceCheckStatus.Ok(60), "启用条目探测归位");
        Assert.Equal(new[] { enabledUrl }, prober.ProbedUrls);
    }

    [Fact]
    public async Task 启停重置状态后再探测()
    {
        Uri url = MakeUrl("toggle.example.com");
        var prober = new MockServiceCheckProber(new Dictionary<Uri, ServiceCheckStatus>
        {
            [url] = ServiceCheckStatus.Ok(50),
        });
        using var store = MakeStore(prober);
        ServiceCheckEntry entry = Entry("A", url);
        store.AddEntry(entry);
        store.SetPanelPresented(true);
        await TestAsyncHelper.WaitUntilAsync(
            () => store.StatusOf(entry.Id) == ServiceCheckStatus.Ok(50), "首轮探测完成");

        store.ToggleEnabled(entry.Id);
        Assert.Equal(ServiceCheckStatus.Disabled, store.StatusOf(entry.Id));

        prober.ResetCounters();
        store.ToggleEnabled(entry.Id);
        Assert.Equal(ServiceCheckStatus.Pending, store.StatusOf(entry.Id));
        await TestAsyncHelper.WaitUntilAsync(
            () => store.StatusOf(entry.Id) == ServiceCheckStatus.Ok(50), "重新启用后探测归位");
        Assert.Equal(1, prober.ProbeCount);
    }

    [Fact]
    public void 删除条目清状态且零探测()
    {
        Uri url = MakeUrl("removed.example.com");
        var prober = new MockServiceCheckProber(new Dictionary<Uri, ServiceCheckStatus>
        {
            [url] = ServiceCheckStatus.Ok(40),
        });
        using var store = MakeStore(prober);
        ServiceCheckEntry entry = Entry("A", url);
        store.AddEntry(entry);

        store.RemoveEntry(entry.Id);

        Assert.Empty(store.Entries);
        Assert.Equal(ServiceCheckStatus.Pending, store.StatusOf(entry.Id));
        Assert.Equal(0, prober.ProbeCount);
    }

    [Fact]
    public async Task 关面板停止周期探测()
    {
        Uri url = MakeUrl("closed.example.com");
        var prober = new MockServiceCheckProber();
        using var store = MakeStore(prober);
        store.AddEntry(Entry("A", url));

        store.SetPanelPresented(true);
        await TestAsyncHelper.WaitUntilAsync(() => prober.ProbeCount == 1, "开面板首轮探测");

        store.SetPanelPresented(false);
        prober.ResetCounters();

        await Task.Delay(200);
        Assert.Equal(0, prober.ProbeCount);
    }

    [Fact]
    public async Task 关面板期间新增条目不探测()
    {
        Uri url = MakeUrl("closed-add.example.com");
        var prober = new MockServiceCheckProber();
        using var store = MakeStore(prober);

        store.AddEntry(Entry("A", url));

        await Task.Delay(100);
        Assert.Equal(0, prober.ProbeCount);
    }
}
