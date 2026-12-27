using ClashBarX.Core.SystemProxy;

namespace ClashBarX.Core.Tests.SystemProxy;

/// <summary>
/// 退出清理结果判定真值表（W9 件I C6，对齐 Mac D4 writer）：
/// 成功+managed 前提→true；读回仍开/写异常→false；远程→不清；无前提→不清。
/// 失败判定口径＝写后读回 ProxyEnable≠0（Disable 内置读回 LastSnapshot），写异常经 catch 归失败。
/// </summary>
public class SystemProxyQuitCleanupTests
{
    private sealed class FakeController : ISystemProxyController
    {
        public SystemProxySnapshot State { get; private set; } = SystemProxySnapshot.Disabled;
        public bool DisableActuallyClears { get; set; } = true;
        public bool ThrowOnDisable { get; set; }
        public int DisableCalls { get; private set; }

        public SystemProxySnapshot Read() => State;

        public void Enable(SystemProxyTarget target) =>
            State = new SystemProxySnapshot(true, target.ServerDisplay, target.BypassList);

        public void Disable()
        {
            DisableCalls++;
            if (ThrowOnDisable)
            {
                throw new InvalidOperationException("registry write failed");
            }

            if (DisableActuallyClears)
            {
                State = State with { Enabled = false };
            }
        }
    }

    private static SystemProxyTarget Target() => new("127.0.0.1", 7890, Array.Empty<string>());

    [Fact]
    public void 成功且有managed前提记true()
    {
        var controller = new FakeController();
        using var service = new SystemProxyService(controller);
        service.Enable(Target());

        Assert.True(SystemProxyQuitCleanup.TryCleanup(service, isRemoteTarget: false));
        Assert.Equal(1, controller.DisableCalls);
    }

    [Fact]
    public void 写后读回仍开记false()
    {
        var controller = new FakeController { DisableActuallyClears = false };
        using var service = new SystemProxyService(controller);
        service.Enable(Target());

        Assert.False(SystemProxyQuitCleanup.TryCleanup(service, isRemoteTarget: false));
    }

    [Fact]
    public void 注册表写异常记false()
    {
        var controller = new FakeController { ThrowOnDisable = true };
        using var service = new SystemProxyService(controller);
        service.Enable(Target());

        Assert.False(SystemProxyQuitCleanup.TryCleanup(service, isRemoteTarget: false));
    }

    [Fact]
    public void 远程目标态不清记false()
    {
        var controller = new FakeController();
        using var service = new SystemProxyService(controller);
        service.Enable(Target());

        Assert.False(SystemProxyQuitCleanup.TryCleanup(service, isRemoteTarget: true));
        Assert.Equal(0, controller.DisableCalls);
    }

    [Fact]
    public void 无managed前提不清记false()
    {
        var controller = new FakeController();
        using var service = new SystemProxyService(controller);   // 未 Enable → ExpectedTarget null

        Assert.False(SystemProxyQuitCleanup.TryCleanup(service, isRemoteTarget: false));
        Assert.Equal(0, controller.DisableCalls);
    }

    [Theory]
    [InlineData(false, true, true)]    // 开关关＋清理成功 → 退出记忆挂恢复
    [InlineData(false, false, false)]  // 开关关＋清理失败 → 不恢复（残留由 --cleanup-proxy 收）
    [InlineData(true, false, true)]    // 启动开关开 → 无论清理结果均挂恢复
    public void reader按清理结果挂恢复意图(bool autoEnable, bool cleanupSucceeded, bool expectedPend)
    {
        var machine = new SystemProxyLaunchRestoreMachine();

        machine.EvaluateAtLaunch(autoEnable, cleanupSucceeded);

        Assert.Equal(expectedPend, machine.PendingSource is not null);
    }
}
