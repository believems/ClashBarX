using System.IO;
using System.Net;
using System.Text.Json;
using ClashBarX.Core.Subscriptions;
using ClashBarX.Core.Tests.TestInfrastructure;

namespace ClashBarX.Core.Tests.Subscriptions;

/// <summary>
/// 订阅自动更新规格测试（IL3QH9，PARITY 稿 §2.1 的 L1/L2 层）：
/// L1 due 判定／退避 min 语义／成功顺延／间隔钳制纯函数；
/// L2 模型 JSON 兼容（旧 JSON 默认值／新字段往返／反序列化钳制）＋
/// UpdateAutoUpdateState/SetAutoUpdatePolicy 原子性（并发写不丢字段）＋AddAsync upsert 保留新字段。
/// </summary>
public class SubscriptionAutoUpdateTests : IDisposable
{
    private static readonly DateTimeOffset Now = new(2026, 12, 19, 12, 0, 0, TimeSpan.Zero);

    private readonly string _root;

    public SubscriptionAutoUpdateTests()
    {
        _root = Path.Combine(Path.GetTempPath(), "clashbarx-subauto-tests-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(_root);
    }

    public void Dispose()
    {
        try
        {
            Directory.Delete(_root, recursive: true);
        }
        catch (IOException)
        {
            // 临时目录残留无害
        }
    }

    private SubscriptionService CreateService(HttpMessageHandler? handler = null) =>
        new(
            Path.Combine(_root, "configs"),
            Path.Combine(_root, "subscriptions.json"),
            handler);

    private string StorePath => Path.Combine(_root, "subscriptions.json");

    private static SubscriptionInfo Info(
        string fileName,
        bool enabled = false,
        int interval = 6,
        DateTimeOffset? due = null) =>
        new("https://sub.example.com/" + fileName, fileName, Now, null, enabled, interval, null, due);

    private const string ValidYaml = "proxies:\n  - name: node-a\n    type: ss\nproxy-groups:\n  - name: g\n";

    private static StubHttpMessageHandler RespondYaml() =>
        new(new StubHttpMessageHandler.ScriptStep(
            Handler: (_, _) => Task.FromResult(StubHttpMessageHandler.Text(ValidYaml, HttpStatusCode.OK))))
        { RepeatLastStep = true };

    // ---- L1：due 判定 ----

    [Fact]
    public void IsDue_未启用_恒不触发()
    {
        Assert.False(SubscriptionAutoUpdatePolicy.IsDue(Info("a.yaml", enabled: false, due: Now.AddHours(-1)), Now));
        Assert.False(SubscriptionAutoUpdatePolicy.IsDue(Info("a.yaml", enabled: false, due: null), Now));
    }

    [Fact]
    public void IsDue_启用_到期触发_未到期跳过()
    {
        Assert.True(SubscriptionAutoUpdatePolicy.IsDue(Info("a.yaml", enabled: true, due: Now.AddSeconds(-1)), Now));
        Assert.False(SubscriptionAutoUpdatePolicy.IsDue(Info("a.yaml", enabled: true, due: Now.AddSeconds(1)), Now));
    }

    [Fact]
    public void IsDue_启用_无到期时刻_视为立即到期() =>
        // Mac nextUpdateAt() nil → isDue true 同型（升级旧记录右键开启后下轮 tick 即更新）
        Assert.True(SubscriptionAutoUpdatePolicy.IsDue(Info("a.yaml", enabled: true, due: null), Now));

    [Fact]
    public void IsDue_边界_now等于due_触发() =>
        Assert.True(SubscriptionAutoUpdatePolicy.IsDue(Info("a.yaml", enabled: true, due: Now), Now));

    // ---- L1：退避／顺延／钳制 ----

    [Theory]
    [InlineData(1)]
    [InlineData(6)]
    public void NextDueAfterFailure_min语义_两档均15分钟(int intervalHours) =>
        Assert.Equal(
            Now.AddSeconds(15 * 60),
            SubscriptionAutoUpdatePolicy.NextDueAfterFailure(Now, intervalHours));

    [Theory]
    [InlineData(0)]
    [InlineData(-3)]
    public void NextDueAfterFailure_间隔非法_钳制后仍15分钟(int intervalHours) =>
        Assert.Equal(
            Now.AddSeconds(15 * 60),
            SubscriptionAutoUpdatePolicy.NextDueAfterFailure(Now, intervalHours));

    [Fact]
    public void NextDueAfterSuccess_顺延interval()
    {
        Assert.Equal(Now.AddHours(6), SubscriptionAutoUpdatePolicy.NextDueAfterSuccess(Now, 6));
        Assert.Equal(Now.AddHours(1), SubscriptionAutoUpdatePolicy.NextDueAfterSuccess(Now, 1));
        Assert.Equal(Now.AddHours(24), SubscriptionAutoUpdatePolicy.NextDueAfterSuccess(Now, 24));
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-3)]
    public void NextDueAfterSuccess_间隔非法_钳制为1小时(int intervalHours) =>
        Assert.Equal(Now.AddHours(1), SubscriptionAutoUpdatePolicy.NextDueAfterSuccess(Now, intervalHours));

    [Theory]
    [InlineData(0, 1)]
    [InlineData(-5, 1)]
    [InlineData(1, 1)]
    [InlineData(6, 6)]
    [InlineData(24, 24)]
    public void ClampIntervalHours_钳制(int input, int expected) =>
        Assert.Equal(expected, SubscriptionAutoUpdatePolicy.ClampIntervalHours(input));

    // ---- L1：刷新后到期决议（Mac markSucceeded/markFailed 同型） ----

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void NextDueAfterRefresh_成功_顺延interval_与开关无关(bool enabled) =>
        Assert.Equal(
            Now.AddHours(6),
            SubscriptionAutoUpdatePolicy.NextDueAfterRefresh(Info("a.yaml", enabled: enabled), Now, success: true, isAutoUpdate: false));

    [Fact]
    public void NextDueAfterRefresh_失败_自动触发_启用_退避15分钟() =>
        Assert.Equal(
            Now.AddSeconds(900),
            SubscriptionAutoUpdatePolicy.NextDueAfterRefresh(
                Info("a.yaml", enabled: true, due: Now.AddHours(6)), Now, success: false, isAutoUpdate: true));

    [Fact]
    public void NextDueAfterRefresh_失败_手动且本就到期_退避15分钟() =>
        Assert.Equal(
            Now.AddSeconds(900),
            SubscriptionAutoUpdatePolicy.NextDueAfterRefresh(
                Info("a.yaml", enabled: true, due: Now.AddHours(-1)), Now, success: false, isAutoUpdate: false));

    [Fact]
    public void NextDueAfterRefresh_失败_手动且未到期_保持原到期()
    {
        DateTimeOffset? existing = Now.AddHours(3);
        Assert.Equal(
            existing,
            SubscriptionAutoUpdatePolicy.NextDueAfterRefresh(
                Info("a.yaml", enabled: true, due: existing), Now, success: false, isAutoUpdate: false));
    }

    [Fact]
    public void NextDueAfterRefresh_失败_未启用_保持原到期()
    {
        DateTimeOffset? existing = Now.AddHours(3);
        Assert.Equal(
            existing,
            SubscriptionAutoUpdatePolicy.NextDueAfterRefresh(
                Info("a.yaml", enabled: false, due: existing), Now, success: false, isAutoUpdate: true));
    }

    // ---- L2：模型构造钳制与 JSON 兼容 ----

    [Fact]
    public void 构造钳制_非法间隔取1_默认6()
    {
        Assert.Equal(1, Info("a.yaml", interval: 0).AutoUpdateIntervalHours);
        Assert.Equal(1, Info("a.yaml", interval: -3).AutoUpdateIntervalHours);
        Assert.Equal(6, new SubscriptionInfo("https://x", "a.yaml", Now, null).AutoUpdateIntervalHours);
    }

    [Fact]
    public void 旧JSON无新字段_反序列化取默认值()
    {
        File.WriteAllText(StorePath, """
            {"Subscriptions":[{"Url":"https://sub.example.com/a.yaml","FileName":"a.yaml","AddedAt":"2026-12-19T00:00:00+00:00","LastSuccessAt":"2026-12-19T01:00:00+00:00"}],"SelectedFileName":"a.yaml"}
            """);

        SubscriptionInfo info = Assert.Single(CreateService().List());

        Assert.False(info.AutoUpdateEnabled);
        Assert.Equal(6, info.AutoUpdateIntervalHours);
        Assert.Null(info.LastAutoUpdateAttemptAt);
        Assert.Null(info.NextAutoUpdateDueAt);
        Assert.Equal("https://sub.example.com/a.yaml", info.Url);   // 旧字段保留
    }

    [Fact]
    public void JSON反序列化_非法间隔同样钳制()
    {
        File.WriteAllText(StorePath, """
            {"Subscriptions":[{"Url":"https://x","FileName":"a.yaml","AddedAt":"2026-12-19T00:00:00+00:00","LastSuccessAt":null,"AutoUpdateEnabled":true,"AutoUpdateIntervalHours":0}],"SelectedFileName":null}
            """);

        SubscriptionInfo info = Assert.Single(CreateService().List());

        Assert.True(info.AutoUpdateEnabled);
        Assert.Equal(1, info.AutoUpdateIntervalHours);
    }

    [Fact]
    public void 新字段写读一致_落盘含四字段()
    {
        SubscriptionService service = CreateService();
        SeedStore(service, Info("a.yaml", enabled: true, interval: 12, due: Now.AddHours(12)));
        DateTimeOffset attempt = Now.AddMinutes(-5);
        service.UpdateAutoUpdateState("a.yaml", attempt, Now.AddHours(12));

        using (JsonDocument document = JsonDocument.Parse(File.ReadAllText(StorePath)))
        {
            JsonElement record = document.RootElement.GetProperty("Subscriptions")[0];
            Assert.True(record.GetProperty("AutoUpdateEnabled").GetBoolean());
            Assert.Equal(12, record.GetProperty("AutoUpdateIntervalHours").GetInt32());
            Assert.Equal(attempt, record.GetProperty("LastAutoUpdateAttemptAt").GetDateTimeOffset());
            Assert.Equal(Now.AddHours(12), record.GetProperty("NextAutoUpdateDueAt").GetDateTimeOffset());
        }

        SubscriptionInfo loaded = Assert.Single(service.List());
        Assert.True(loaded.AutoUpdateEnabled);
        Assert.Equal(12, loaded.AutoUpdateIntervalHours);
        Assert.Equal(attempt, loaded.LastAutoUpdateAttemptAt);
        Assert.Equal(Now.AddHours(12), loaded.NextAutoUpdateDueAt);
    }

    // ---- L2：原子方法 ----

    [Fact]
    public void UpdateAutoUpdateState_只动目标记录_选择保留()
    {
        SubscriptionService service = CreateService();
        SeedStore(service, Info("a.yaml"), Info("b.yaml", enabled: true, interval: 3, due: Now.AddHours(3)));
        Directory.CreateDirectory(Path.Combine(_root, "configs"));
        File.WriteAllText(Path.Combine(_root, "configs", "b.yaml"), ValidYaml);
        service.Select("b.yaml");

        service.UpdateAutoUpdateState("a.yaml", Now, Now.AddHours(6));

        SubscriptionInfo a = service.List().Single(item => item.FileName == "a.yaml");
        SubscriptionInfo b = service.List().Single(item => item.FileName == "b.yaml");
        Assert.Equal(Now, a.LastAutoUpdateAttemptAt);
        Assert.Equal(Now.AddHours(6), a.NextAutoUpdateDueAt);
        Assert.Null(b.LastAutoUpdateAttemptAt);   // 其余记录不动
        Assert.Equal(Now.AddHours(3), b.NextAutoUpdateDueAt);
        Assert.True(b.AutoUpdateEnabled);
        Assert.Equal("b.yaml", service.GetSelectedFileName());
    }

    [Fact]
    public void UpdateAutoUpdateState_记录不存在_不动存储()
    {
        SubscriptionService service = CreateService();
        SeedStore(service, Info("a.yaml"));
        string before = File.ReadAllText(StorePath);

        service.UpdateAutoUpdateState("missing.yaml", Now, Now);

        Assert.Equal(before, File.ReadAllText(StorePath));
    }

    [Fact]
    public void SetAutoUpdatePolicy_动开关与钳制间隔_不触碰到期()
    {
        SubscriptionService service = CreateService();
        SeedStore(service, Info("a.yaml", enabled: false, interval: 6, due: Now.AddHours(2)));

        service.SetAutoUpdatePolicy("a.yaml", enabled: true, intervalHours: 0);

        SubscriptionInfo info = Assert.Single(service.List());
        Assert.True(info.AutoUpdateEnabled);
        Assert.Equal(1, info.AutoUpdateIntervalHours);
        Assert.Equal(Now.AddHours(2), info.NextAutoUpdateDueAt);   // 到期归 UpdateAutoUpdateState 专管
    }

    [Fact]
    public void SetAutoUpdatePolicy_记录不存在_不动存储()
    {
        SubscriptionService service = CreateService();
        SeedStore(service, Info("a.yaml"));
        string before = File.ReadAllText(StorePath);

        service.SetAutoUpdatePolicy("missing.yaml", enabled: true, intervalHours: 6);

        Assert.Equal(before, File.ReadAllText(StorePath));
    }

    [Fact]
    public void 并发写_各记录状态不丢字段()
    {
        SubscriptionService service = CreateService();
        string[] names = Enumerable.Range(0, 16).Select(i => $"sub{i}.yaml").ToArray();
        SeedStore(service, names.Select(name => Info(name)).ToArray());

        Parallel.For(0, names.Length, i =>
        {
            DateTimeOffset attempt = Now.AddMinutes(i);
            DateTimeOffset due = Now.AddHours(i + 1);
            service.UpdateAutoUpdateState(names[i], attempt, due);
            service.SetAutoUpdatePolicy(names[i], enabled: true, intervalHours: i + 1);
        });

        IReadOnlyList<SubscriptionInfo> final = service.List();
        Assert.Equal(names.Length, final.Count);
        for (int i = 0; i < names.Length; i++)
        {
            SubscriptionInfo info = final.Single(item => item.FileName == names[i]);
            Assert.Equal(Now.AddMinutes(i), info.LastAutoUpdateAttemptAt);
            Assert.Equal(Now.AddHours(i + 1), info.NextAutoUpdateDueAt);
            Assert.True(info.AutoUpdateEnabled);
            Assert.Equal(i + 1, info.AutoUpdateIntervalHours);
        }
    }

    [Fact]
    public async Task AddAsync_upsert_保留自动更新字段()
    {
        using StubHttpMessageHandler handler = RespondYaml();
        SubscriptionService service = CreateService(handler);
        var url = new Uri("https://sub.example.com/config.yaml");

        SubscriptionInfo first = await service.AddAsync(url, "clash.meta/v1");
        service.SetAutoUpdatePolicy(first.FileName, enabled: true, intervalHours: 12);
        DateTimeOffset due = Now.AddHours(12);
        service.UpdateAutoUpdateState(first.FileName, Now, due);

        SubscriptionInfo second = await service.AddAsync(url, "clash.meta/v1");

        Assert.True(second.AutoUpdateEnabled);
        Assert.Equal(12, second.AutoUpdateIntervalHours);
        Assert.Equal(due, second.NextAutoUpdateDueAt);
        Assert.Equal(Now, second.LastAutoUpdateAttemptAt);
        Assert.Single(service.List());   // upsert 不新增记录
    }

    /// <summary>经 SetAutoUpdatePolicy/UpdateAutoUpdateState 之外的直写种子（旧字段＋指定新字段一次落盘）。</summary>
    private void SeedStore(SubscriptionService service, params SubscriptionInfo[] records)
    {
        // 借 AddAsync 的落盘路径无法直写任意字段——用存储文件直写（与旧 JSON 兼容用例同手法）
        var options = new JsonSerializerOptions { WriteIndented = true };
        string json = JsonSerializer.Serialize(
            new { Subscriptions = records, SelectedFileName = (string?)null }, options);
        File.WriteAllText(StorePath, json);
        Assert.Equal(records.Length, service.List().Count);   // 种子可读回（防手写 JSON 形态漂移）
    }
}
