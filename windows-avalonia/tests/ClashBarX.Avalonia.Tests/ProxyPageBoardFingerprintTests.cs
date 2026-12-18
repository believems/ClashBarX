using System.Collections.Specialized;
using ClashBarX.Avalonia.ViewModels;
using ClashBarX.Core.L10n;
using ClashBarX.Core.Models;
using ClashBarX.Core.Proxies;

namespace ClashBarX.Avalonia.Tests;

/// <summary>
/// IL3K8F：TL-59 指纹去重三处回归（切模式不刷新／空板首帧无空态／内核重启后空白页）。
/// 一实例一例，另加一例守 TL-59 原意图不回退（同值 board 重复喂且视图条件未变 → 不重建集合）。
/// 三例先在未修产品代码上跑挂（golden-failure），再修产品跑绿——证明用例真能抓缺陷。
/// </summary>
public class ProxyPageBoardFingerprintTests
{
    /// <summary>测试替身：这些路径只走 ApplyBoard/ApplyMode/ApplyCoreRunning，不触服务网络调用。</summary>
    private static ProxyPageViewModel NewVm() =>
        new(new ProxyBoardService(null!), _ => { }, () => true);

    private static ProxyGroup Group(string name, string now) =>
        new(name, "Selector", now, new[] { now }, null, null, null, false, Array.Empty<int>());

    /// <summary>含 GLOBAL 的非空板（rule 模式下 GLOBAL 应被过滤，global 模式下应可见）。</summary>
    private static ProxyBoard BoardWithGlobal() => new(
        new[] { Group("GLOBAL", "节点A"), Group("代理选择", "节点A") },
        new Dictionary<string, string> { ["节点A"] = "Shadowsocks" },
        new Dictionary<string, IReadOnlyList<int>>(),
        new Dictionary<string, ProviderDetail>());

    [Fact]
    public void 实例1_切模式后重喂同值board_GLOBAL可见()
    {
        ProxyPageViewModel vm = NewVm();
        vm.ApplyCoreRunning(true);
        ProxyBoard board = BoardWithGlobal();
        vm.ApplyBoard(board);
        Assert.DoesNotContain("GLOBAL", vm.Groups.Select(group => group.Name));

        vm.ApplyMode("global");
        vm.ApplyBoard(board);   // 同值重喂：指纹相同，但视图条件（模式）已变

        Assert.Contains("GLOBAL", vm.Groups.Select(group => group.Name));
    }

    [Fact]
    public void 实例2_空板首帧_EmptyStateHint为暂无分组()
    {
        ProxyPageViewModel vm = NewVm();
        vm.ApplyCoreRunning(true);

        vm.ApplyBoard(ProxyBoard.Empty);   // 指纹恰为空串，不得与哨兵初值相等而早退

        Assert.Equal(CoreL10n.T("proxy.empty.no_groups"), vm.EmptyStateHint);
        Assert.True(vm.HasEmptyStateHint);
    }

    [Fact]
    public void 实例3_内核重启后喂同一份board_分组非空()
    {
        ProxyPageViewModel vm = NewVm();
        vm.ApplyCoreRunning(true);
        ProxyBoard board = BoardWithGlobal();
        vm.ApplyBoard(board);
        Assert.NotEmpty(vm.Groups);

        vm.ApplyCoreRunning(false);
        Assert.Empty(vm.Groups);

        vm.ApplyCoreRunning(true);
        vm.ApplyBoard(board);   // 同一份数据：清空路径必须已重置指纹

        Assert.NotEmpty(vm.Groups);
    }

    [Fact]
    public void TL59不回退_同值board重复喂且视图条件未变_不重建集合()
    {
        ProxyPageViewModel vm = NewVm();
        vm.ApplyCoreRunning(true);
        ProxyBoard board = BoardWithGlobal();
        vm.ApplyBoard(board);
        ProxyGroupViewModel[] before = vm.Groups.ToArray();
        Assert.NotEmpty(before);

        int collectionChanges = 0;
        vm.Groups.CollectionChanged += (_, _) => collectionChanges++;
        vm.ApplyBoard(board);   // 同值、视图条件未变
        vm.ApplyMode("rule");   // 轮询每轮调 ApplyMode(同值)：幂等守卫不得触发重排

        Assert.Equal(0, collectionChanges);
        Assert.Equal(before.Length, vm.Groups.Count);
        for (int index = 0; index < before.Length; index++)
        {
            Assert.Same(before[index], vm.Groups[index]);   // 行 VM 实例未被重建
        }
    }

    // ---- IL3K8F 返工：真实 UI 点击路径（TwoWay 绑定回写先于 Click）----

    /// <summary>实例1-b：RadioButton TwoWay 回写 IsModeGlobal=true 先到（走 Mode setter），
    /// Click 的 ApplyMode 后到被幂等守卫挡掉；同值 board 重喂不得早退致 GLOBAL 不出现。</summary>
    [Fact]
    public void 实例1b_真实点击时序_绑定回写先于Click_GLOBAL可见()
    {
        ProxyPageViewModel vm = NewVm();
        vm.ApplyCoreRunning(true);
        ProxyBoard board = BoardWithGlobal();
        vm.ApplyBoard(board);
        Assert.DoesNotContain("GLOBAL", vm.Groups.Select(group => group.Name));

        vm.IsModeGlobal = true;   // 模拟 ToggleButton TwoWay 回写（11.3.23 无 IsPublishingValue 守卫）
        vm.ApplyMode("global");   // 模拟 Click 路由事件后到
        vm.ApplyBoard(board);     // 轮询同值重喂

        Assert.Contains("GLOBAL", vm.Groups.Select(group => group.Name));
    }

    /// <summary>Mode setter 通知完整性：四个通知齐＋按 global 重排（绑定回写路径不得劣化）。</summary>
    [Fact]
    public void ModeSetter_通知完整且重排()
    {
        ProxyPageViewModel vm = NewVm();
        vm.ApplyCoreRunning(true);
        vm.ApplyBoard(BoardWithGlobal());
        var raised = new List<string?>();
        vm.PropertyChanged += (_, e) => raised.Add(e.PropertyName);

        vm.Mode = "global";

        Assert.Contains("Mode", raised);
        Assert.Contains("IsModeRule", raised);
        Assert.Contains("IsModeGlobal", raised);
        Assert.Contains("IsModeDirect", raised);
        Assert.Contains("GLOBAL", vm.Groups.Select(group => group.Name));
    }

    /// <summary>TL-59 不回退（双触发只重排一次）：回写＋Click 合计 CollectionChanged=1；
    /// 随后同值重喂/同值 ApplyMode 不再重排，行 VM 实例 Assert.Same 稳定。</summary>
    [Fact]
    public void TL59不回退_双触发只重排一次_随后同值不重建()
    {
        ProxyPageViewModel vm = NewVm();
        vm.ApplyCoreRunning(true);
        ProxyBoard board = BoardWithGlobal();
        vm.ApplyBoard(board);

        // 重排次数以 Reset 事件计：ReapplyBoard 先 Groups.Clear()（发 1 个 Reset）再逐组 Add
        // （发 N 个 Add），故原始 CollectionChanged 总数＝1+N／次重排；Reset 计数才＝重排次数。
        int rebuilds = 0;
        int rawChanges = 0;
        vm.Groups.CollectionChanged += (_, e) =>
        {
            rawChanges++;
            if (e.Action == NotifyCollectionChangedAction.Reset)
            {
                rebuilds++;
            }
        };
        vm.IsModeGlobal = true;
        vm.ApplyMode("global");
        Assert.Equal(1, rebuilds);   // 不是 2（重复重排）、不是 0（漏重排）
        Assert.Equal(1 + vm.Groups.Count, rawChanges);   // 一次重排＝Clear+逐 Add，佐证确已重建

        ProxyGroupViewModel[] after = vm.Groups.ToArray();
        vm.ApplyBoard(board);
        vm.ApplyMode("global");
        Assert.Equal(1, rebuilds);   // 同值不再重排
        Assert.Equal(after.Length, vm.Groups.Count);
        for (int index = 0; index < after.Length; index++)
        {
            Assert.Same(after[index], vm.Groups[index]);
        }
    }

    /// <summary>语义守护：ApplyMode（初始化/快照）不触发 ModeChanged；Mode setter（用户切换）触发。</summary>
    [Fact]
    public void ApplyMode不触发ModeChanged_ModeSetter触发()
    {
        ProxyPageViewModel vm = NewVm();
        vm.ApplyCoreRunning(true);
        int modeChanged = 0;
        string? last = null;
        vm.ModeChanged += mode =>
        {
            modeChanged++;
            last = mode;
        };

        vm.ApplyMode("global");
        Assert.Equal(0, modeChanged);   // 初始化不触发 PATCH 上抛

        vm.Mode = "direct";
        Assert.Equal(1, modeChanged);
        Assert.Equal("direct", last);
    }
}
