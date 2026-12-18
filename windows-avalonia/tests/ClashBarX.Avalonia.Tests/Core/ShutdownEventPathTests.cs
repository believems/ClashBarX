using Avalonia.Controls.ApplicationLifetimes;
using ClashBarX.Avalonia;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>
/// 退出链事件路径规格测试（IL3QKX r4 S2，稿 V4②⑥⑦ 的 L1 层）。
/// MainWindow.RequestShutdown 经 internal 接缝 ShutdownViaEventPath（D9 同型）调 lifetime；
/// 本层用真实 ClassicDesktopStyleApplicationLifetime（接口含 internal 标记不可假实现）断言
/// 「走 TryShutdown 触发 ShutdownRequested」——Avalonia 11.3.23 源码 DoShutdown：
/// 事件仅在 if (!force) 分支，Shutdown() 传 force=true 跳过。真机退出链由 L3 V4②⑥⑦ 覆盖。
/// </summary>
public class ShutdownEventPathTests
{
    [Fact]
    public void 退出请求走TryShutdown_ShutdownRequested触发一次()
    {
        var lifetime = new ClassicDesktopStyleApplicationLifetime();
        int shutdownRequestedCount = 0;
        // 产品同构：App.axaml.cs 把 OnShutdownRequested（Dispose 唯一产品入口）订在 ShutdownRequested
        lifetime.ShutdownRequested += (_, _) => shutdownRequestedCount++;

        MainWindow.ShutdownViaEventPath(lifetime);

        // 回退成 desktop.Shutdown() 即挂（force=true 跳过事件 → Dispose 不跑 → 代理泄漏）
        Assert.Equal(1, shutdownRequestedCount);
    }

    [Fact]
    public void 强制Shutdown不触发ShutdownRequested_根因语义对照()
    {
        var lifetime = new ClassicDesktopStyleApplicationLifetime();
        int shutdownRequestedCount = 0;
        lifetime.ShutdownRequested += (_, _) => shutdownRequestedCount++;

        lifetime.Shutdown();

        Assert.Equal(0, shutdownRequestedCount);
    }

    [Fact]
    public void TryShutdown无窗无取消_返回true且Exit可达()
    {
        var lifetime = new ClassicDesktopStyleApplicationLifetime();
        int exitCount = 0;
        lifetime.Exit += (_, _) => exitCount++;

        // 稿 §2.4：事件处理器不设 e.Cancel（仅 Dispose），取消分支不会出现
        bool result = lifetime.TryShutdown();

        Assert.True(result);
        Assert.Equal(1, exitCount);
    }
}