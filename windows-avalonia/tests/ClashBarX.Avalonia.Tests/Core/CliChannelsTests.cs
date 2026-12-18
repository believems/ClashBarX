using ClashBarX.Avalonia.Interop;
using ClashBarX.Avalonia.Persistence;
using ClashBarX.Core.ProxyGuard;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>
/// CLI 通知通道规格测试（IL3QKX V4①／IL3QKY V5① 的通道层）。
/// 数据根重定向到唯一临时目录 → 通道名带唯一后缀，与真实实例/其它测试互不串扰；
/// 进程级「自身退出/不建窗」行为归 L3 真机（批 F 脚本）。
/// </summary>
public class CliChannelsTests
{
    private static string UniqueRoot() =>
        Path.Combine(Path.GetTempPath(), "cbx-cli-test-" + Guid.NewGuid().ToString("N"));

    [Fact]
    public void exit通道_通知与接收_roundtrip()
    {
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, UniqueRoot()));
        using EventWaitHandle listener = CliChannels.CreateExitListener();

        Assert.True(CliChannels.TrySignal(CliChannels.ExitEventName));
        Assert.True(listener.WaitOne(0));        // 信号到达
        Assert.False(listener.WaitOne(0));       // AutoReset：一次 Set 只放行一个等待
    }

    [Fact]
    public void 无运行实例时通知静默返回false()
    {
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, UniqueRoot()));

        Assert.False(CliChannels.TrySignal(CliChannels.ExitEventName));
        Assert.False(CliChannels.TrySignal(CliChannels.GuardTriggerEventName));
    }

    [Fact]
    public void guard触发通道_通知与接收_roundtrip()
    {
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, UniqueRoot()));
        using EventWaitHandle listener = CliChannels.CreateGuardTriggerListener();

        Assert.True(CliChannels.TrySignal(CliChannels.GuardTriggerEventName));
        Assert.True(listener.WaitOne(0));
        Assert.False(listener.WaitOne(0));
    }

    [Fact]
    public void 不同数据根_通道互不串扰()
    {
        string rootA = UniqueRoot();
        string rootB = UniqueRoot();
        EventWaitHandle listenerA;
        using (var envA = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, rootA)))
        {
            listenerA = CliChannels.CreateExitListener();
        }

        try
        {
            using (var envB = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, rootB)))
            {
                // B 数据根的通知不打到 A 的监听（绿色版/另安装互不误杀，D5）
                Assert.False(CliChannels.TrySignal(CliChannels.ExitEventName));
            }

            Assert.False(listenerA.WaitOne(0));
        }
        finally
        {
            listenerA.Dispose();
        }
    }

    [Fact]
    public void 通道命名_Avalonia前缀加数据根后缀_区别于WPF裸名()
    {
        string root = UniqueRoot();
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, root));

        string exitName = CliChannels.ExitEventName;
        string guardName = CliChannels.GuardTriggerEventName;
        Assert.StartsWith("ClashBarX.Avalonia.Exit", exitName);
        Assert.StartsWith("ClashBarX.Avalonia.ProxyGuard.Trigger", guardName);
        Assert.NotEqual("ClashBarX.Avalonia.Exit", exitName);   // 数据根后缀已追加
        Assert.EndsWith(SingleInstanceGuard.ShortPathHash(root), exitName);
        Assert.NotEqual("ClashBarX.Exit", exitName);            // WPF 裸名（跨轨隔离）
        Assert.NotEqual("ClashBarX.ProxyGuard.Trigger", guardName);
    }

    [Fact]
    public void 跨轨隔离_Avalonia通知不触发WPF裸名事件()
    {
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, UniqueRoot()));
        // 模拟 WPF 残留实例的裸名监听（本机无 WPF 实例时本测试自建；有则 TryOpenExisting 语义同样隔离）
        using var wpfListener = new EventWaitHandle(false, EventResetMode.AutoReset, "ClashBarX.Exit");

        Assert.False(CliChannels.TrySignal(CliChannels.ExitEventName));   // 无 Avalonia 监听
        Assert.False(wpfListener.WaitOne(0));                             // WPF 事件未被误触发
    }

    [Fact]
    public void guard参数复用Core常量不硬编码()
    {
        Assert.Equal("--proxy-guard", ProxyGuardService.CliTriggerArgument);
        Assert.Equal("--exit", CliChannels.ExitArgument);
        Assert.Equal("--cleanup-proxy", CliChannels.CleanupProxyArgument);
    }
}
