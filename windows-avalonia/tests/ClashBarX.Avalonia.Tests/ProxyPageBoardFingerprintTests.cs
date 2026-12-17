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
}
