using ClashBarX.Avalonia.Services;
using ClashBarX.Core.Subscriptions;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>
/// 订阅自动更新接线规格测试（IL3QH9，PARITY 稿 §2.1 的 L2 层）。
/// timer 装配与刷新链编组本体在 AppHost（60s tick＋Dispatcher.UIThread.InvokeAsync），
/// 由 L3 真机与读码覆盖；本层断言接线所依赖的纯逻辑：
/// tick 扫描（fake 列表＋fake now）与 per-file in-flight 去抖门（含并发唯一胜者）。
/// </summary>
public class SubscriptionAutoUpdateWireTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 19, 12, 0, 0, TimeSpan.Zero);

    private static SubscriptionInfo Info(
        string fileName,
        bool enabled = false,
        DateTimeOffset? due = null) =>
        new("https://sub.example.com/" + fileName, fileName, Now, null, enabled, 6, null, due);

    [Fact]
    public void Tick扫描_只选启用且到期_按文件名排序()
    {
        SubscriptionInfo[] list =
        [
            Info("z-due.yaml", enabled: true, due: Now.AddHours(-1)),
            Info("a-notdue.yaml", enabled: true, due: Now.AddHours(1)),
            Info("m-disabled.yaml", enabled: false, due: Now.AddHours(-1)),
            Info("B-nulldue.yaml", enabled: true, due: null),
            Info("c-due.yaml", enabled: true, due: Now),
        ];

        IReadOnlyList<SubscriptionInfo> due = SubscriptionAutoUpdateWire.SelectDue(list, Now);

        Assert.Equal(["B-nulldue.yaml", "c-due.yaml", "z-due.yaml"], due.Select(item => item.FileName));
    }

    [Fact]
    public void Tick扫描_空列表_空结果() =>
        Assert.Empty(SubscriptionAutoUpdateWire.SelectDue([], Now));

    [Fact]
    public void Tick扫描_全未启用_空结果() =>
        Assert.Empty(SubscriptionAutoUpdateWire.SelectDue(
            [Info("a.yaml", enabled: false, due: Now.AddHours(-1)), Info("b.yaml")], Now));

    [Fact]
    public void 去抖门_同订阅第二次早退_退出后可再入()
    {
        var gate = new SubscriptionRefreshGate();

        Assert.True(gate.TryEnter("a.yaml"));
        Assert.False(gate.TryEnter("a.yaml"));   // 并发第二次早退（Mac phase != .refreshing 同型）
        gate.Exit("a.yaml");
        Assert.True(gate.TryEnter("a.yaml"));
    }

    [Fact]
    public void 去抖门_文件名大小写不敏感()
    {
        var gate = new SubscriptionRefreshGate();

        Assert.True(gate.TryEnter("A.YAML"));
        Assert.False(gate.TryEnter("a.yaml"));
    }

    [Fact]
    public void 去抖门_不同订阅互不阻塞()
    {
        var gate = new SubscriptionRefreshGate();

        Assert.True(gate.TryEnter("a.yaml"));
        Assert.True(gate.TryEnter("b.yaml"));
        gate.Exit("a.yaml");
        Assert.False(gate.TryEnter("b.yaml"));   // b 仍在飞
    }

    [Fact]
    public void 去抖门_并发同订阅_恰好一个胜者()
    {
        var gate = new SubscriptionRefreshGate();
        int winners = 0;

        Parallel.For(0, 32, _ =>
        {
            if (gate.TryEnter("a.yaml"))
            {
                Interlocked.Increment(ref winners);
            }
        });

        Assert.Equal(1, winners);
    }
}
