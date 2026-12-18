using ClashBarX.Avalonia.ViewModels;
using ClashBarX.Core.L10n;
using ClashBarX.Core.Models;
using ClashBarX.Core.Proxies;

namespace ClashBarX.Avalonia.Tests;

/// <summary>
/// S5（稿 r5 §2.7，#53011333）：空态卡「启动内核」按钮形态门控——
/// 仅内核未运行引导形态显示；运行中无分组形态只留文案。
/// 通知到达例先在未加 RaiseEmptyState 通知的产品代码上跑挂（golden-failure），再补通知跑绿。
/// </summary>
public class ProxyPageEmptyStateGateTests
{
    /// <summary>测试替身：只走 ApplyBoard/ApplyCoreRunning，不触服务网络调用。</summary>
    private static ProxyPageViewModel NewVm() =>
        new(new ProxyBoardService(null!), _ => { }, () => true);

    private static ProxyGroup Group(string name, string now) =>
        new(name, "Selector", now, new[] { now }, null, null, null, false, Array.Empty<int>());

    private static ProxyBoard BoardWithGroup() => new(
        new[] { Group("代理选择", "节点A") },
        new Dictionary<string, string> { ["节点A"] = "Shadowsocks" },
        new Dictionary<string, IReadOnlyList<int>>(),
        new Dictionary<string, ProviderDetail>());

    [Fact]
    public void 内核未运行_ShowCoreGuideStart为true_引导形态显示按钮()
    {
        ProxyPageViewModel vm = NewVm();

        Assert.True(vm.ShowCoreGuideStart);
        Assert.Equal(CoreL10n.T("proxy.empty.core_not_running"), vm.EmptyStateHint);
        Assert.True(vm.HasEmptyStateHint);
    }

    [Fact]
    public void 内核运行中无分组_ShowCoreGuideStart为false_卡片只留文案()
    {
        ProxyPageViewModel vm = NewVm();
        vm.ApplyCoreRunning(true);

        // 有分组形态：门控同样为 false（只依赖内核运行态，不依赖分组数）
        vm.ApplyBoard(BoardWithGroup());
        Assert.False(vm.ShowCoreGuideStart);

        vm.ApplyBoard(ProxyBoard.Empty);
        Assert.False(vm.ShowCoreGuideStart);
        // 卡仍显示（no_groups 文案保留），只是按钮隐藏
        Assert.Equal(CoreL10n.T("proxy.empty.no_groups"), vm.EmptyStateHint);
        Assert.True(vm.HasEmptyStateHint);
    }

    [Fact]
    public void ApplyCoreRunning翻转_ShowCoreGuideStart通知到达_同值幂等不发()
    {
        ProxyPageViewModel vm = NewVm();
        var raised = new List<string?>();
        vm.PropertyChanged += (_, e) => raised.Add(e.PropertyName);

        vm.ApplyCoreRunning(true);
        Assert.Equal(1, raised.Count(name => name == nameof(ProxyPageViewModel.ShowCoreGuideStart)));
        Assert.False(vm.ShowCoreGuideStart);

        raised.Clear();
        vm.ApplyCoreRunning(false);
        Assert.Equal(1, raised.Count(name => name == nameof(ProxyPageViewModel.ShowCoreGuideStart)));
        Assert.True(vm.ShowCoreGuideStart);

        // 同值幂等守卫：不翻转就不发通知（与 ApplyCoreRunning 早退口径一致）
        raised.Clear();
        vm.ApplyCoreRunning(false);
        Assert.Empty(raised);
    }
}