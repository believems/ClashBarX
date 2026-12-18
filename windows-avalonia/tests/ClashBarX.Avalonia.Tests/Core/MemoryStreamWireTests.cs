using System.Text;
using ClashBarX.Avalonia.Services;
using ClashBarX.Avalonia.ViewModels;
using ClashBarX.Core.L10n;
using ClashBarX.Core.Proxies;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>
/// memory WS 转发接线规格测试（IL3QGX，稿 V1 的 L1/L2 层）。
/// L1：驱动提取出的 MemoryStreamWire.HandleMemoryPayload，喂假 payload →
/// 断言 UpdateMemory 被调且值正确（经真实 VM 的 TrafficSummary/StatusMiscText 观测）；
/// L2：直接调 UpdateMemory → 两个消费分支（TrafficSummary 拼接／StatusMiscText 拼接）
/// 各一条含 proxy.traffic.memory 文案与格式化字节值。
/// post 用同步执行器替代 Dispatcher.UIThread.Post（测试无 UI 线程）。
/// </summary>
public class MemoryStreamWireTests
{
    private static readonly Action<Action> SyncPost = static action => action();

    /// <summary>测试替身：这些路径只走 UpdateMemory，不触服务网络调用（既有 NewVm 同款）。</summary>
    private static ProxyPageViewModel NewVm() =>
        new(new ProxyBoardService(null!), _ => { }, () => true);

    private static ReadOnlyMemory<byte> Payload(string json) => Encoding.UTF8.GetBytes(json);

    [Fact]
    public void 假payload经接线驱动UpdateMemory值正确()
    {
        ProxyPageViewModel vm = NewVm();
        int miscRefreshCount = 0;

        Task task = MemoryStreamWire.HandleMemoryPayload(
            Payload("{\"inuse\":1048576}"), () => vm, SyncPost, () => miscRefreshCount++);

        Assert.True(task.IsCompleted);
        Assert.Contains(CoreL10n.T("proxy.traffic.memory", "1.0MB"), vm.TrafficSummary);
        Assert.Contains(CoreL10n.T("proxy.traffic.memory", "1.0MB"), vm.StatusMiscText);
        Assert.Equal(1, miscRefreshCount);
    }

    [Fact]
    public void 噪声payload按JsonException丢弃不抛不投递()
    {
        ProxyPageViewModel vm = NewVm();
        string before = vm.TrafficSummary;
        int miscRefreshCount = 0;

        MemoryStreamWire.HandleMemoryPayload(
            Payload("not-json"), () => vm, SyncPost, () => miscRefreshCount++);

        Assert.Equal(before, vm.TrafficSummary);
        Assert.Equal(0, miscRefreshCount);
    }

    [Fact]
    public void inuse缺失按0处理经接线投递()
    {
        ProxyPageViewModel vm = NewVm();

        MemoryStreamWire.HandleMemoryPayload(Payload("{}"), () => vm, SyncPost);

        Assert.Contains(CoreL10n.T("proxy.traffic.memory", "0B"), vm.TrafficSummary);
    }

    [Fact]
    public void 页面getter为null时投递不抛()
    {
        int miscRefreshCount = 0;

        MemoryStreamWire.HandleMemoryPayload(
            Payload("{\"inuse\":42}"), () => null, SyncPost, () => miscRefreshCount++);

        Assert.Equal(1, miscRefreshCount);
    }

    [Fact]
    public void L2直调UpdateMemory_TrafficSummary含内存段()
    {
        ProxyPageViewModel vm = NewVm();

        vm.UpdateMemory(2048);

        Assert.Contains(CoreL10n.T("proxy.traffic.memory", "2.0KB"), vm.TrafficSummary);
    }

    [Fact]
    public void L2直调UpdateMemory_StatusMiscText含内存段()
    {
        ProxyPageViewModel vm = NewVm();

        vm.UpdateMemory(1073741824);

        Assert.Contains(CoreL10n.T("proxy.traffic.memory", "1.0GB"), vm.StatusMiscText);
    }
}
