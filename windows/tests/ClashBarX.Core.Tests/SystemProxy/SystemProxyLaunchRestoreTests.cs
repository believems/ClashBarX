using ClashBarX.Core.SystemProxy;

namespace ClashBarX.Core.Tests.SystemProxy;

/// <summary>
/// 启动自动开启系统代理的求值与状态机规格测试（源：SystemProxyLaunchRestorePolicy /
/// SystemProxyLaunchRestoreMachine——语义对齐 Mac 实证形态：挂起来源固化、失败日志幂等、
/// 消费清账、开关关路径零动作。纯逻辑零 IO 零 WPF（Linux 分层红线）。
/// </summary>
public class SystemProxyLaunchRestoreTests
{
    // ---- 求值纯函数全组合（开关×退出记忆） ----

    [Theory]
    [InlineData(true, true, true)]
    [InlineData(true, false, true)]
    [InlineData(false, true, true)]
    [InlineData(false, false, false)]
    public void 求值纯函数全组合(bool autoEnableOnLaunch, bool quitStateWasEnabled, bool expected)
    {
        Assert.Equal(
            expected,
            SystemProxyLaunchRestorePolicy.ShouldPendRestore(autoEnableOnLaunch, quitStateWasEnabled));
    }

    // ---- 启动求值：挂起来源三态与 LogArmed 条件 ----

    [Theory]
    [InlineData(true, false, SystemProxyLaunchRestoreSource.LaunchAutoEnable)]
    [InlineData(false, true, SystemProxyLaunchRestoreSource.QuitMemory)]
    [InlineData(true, true, SystemProxyLaunchRestoreSource.Both)]
    public void 挂起来源三态固化(bool autoEnableOnLaunch, bool quitStateWasEnabled, SystemProxyLaunchRestoreSource expected)
    {
        var machine = new SystemProxyLaunchRestoreMachine();

        machine.EvaluateAtLaunch(autoEnableOnLaunch, quitStateWasEnabled);

        Assert.Equal(expected, machine.PendingSource);
    }

    [Fact]
    public void 开关开时求值附带LogArmed()
    {
        var machine = new SystemProxyLaunchRestoreMachine();

        IReadOnlyList<SystemProxyLaunchRestoreAction> actions = machine.EvaluateAtLaunch(true, false);

        Assert.Equal(
            new[] { SystemProxyLaunchRestoreAction.PendRestore, SystemProxyLaunchRestoreAction.LogArmed },
            actions);
    }

    [Fact]
    public void 仅退出记忆时挂起但不记LogArmed()
    {
        var machine = new SystemProxyLaunchRestoreMachine();

        IReadOnlyList<SystemProxyLaunchRestoreAction> actions = machine.EvaluateAtLaunch(false, true);

        Assert.Equal(new[] { SystemProxyLaunchRestoreAction.PendRestore }, actions);
        Assert.Equal(SystemProxyLaunchRestoreSource.QuitMemory, machine.PendingSource);
    }

    [Fact]
    public void 开关关且无记忆时零动作零挂起()
    {
        var machine = new SystemProxyLaunchRestoreMachine();

        IReadOnlyList<SystemProxyLaunchRestoreAction> actions = machine.EvaluateAtLaunch(false, false);

        Assert.Empty(actions);
        Assert.Null(machine.PendingSource);
    }

    // ---- 就绪消费与清账 ----

    [Fact]
    public void 内核就绪时挂起未清产出ApplyRestore且不改状态()
    {
        var machine = new SystemProxyLaunchRestoreMachine();
        machine.EvaluateAtLaunch(true, false);

        Assert.Equal(new[] { SystemProxyLaunchRestoreAction.ApplyRestore }, machine.NoteCoreBootstrapCompleted());
        Assert.Equal(SystemProxyLaunchRestoreSource.LaunchAutoEnable, machine.PendingSource);   // 来源固化不被就绪改写

        // 设置失败后的就绪重放（事件驱动非轮询）：再次就绪仍产出 ApplyRestore
        Assert.Equal(new[] { SystemProxyLaunchRestoreAction.ApplyRestore }, machine.NoteCoreBootstrapCompleted());
    }

    [Fact]
    public void 无挂起时内核就绪零动作()
    {
        var machine = new SystemProxyLaunchRestoreMachine();

        Assert.Empty(machine.NoteCoreBootstrapCompleted());
    }

    [Fact]
    public void 消费清账后就绪与失败均零动作()
    {
        var machine = new SystemProxyLaunchRestoreMachine();
        machine.EvaluateAtLaunch(true, false);
        machine.RestoreConsumed();

        Assert.Null(machine.PendingSource);
        Assert.Empty(machine.NoteCoreBootstrapCompleted());
        Assert.Empty(machine.NoteCoreStartFailed());
    }

    // ---- 失败路径：仅来源含开关记一条 warning，跨事件幂等 ----

    [Fact]
    public void 启动失败记一条跳过警告且幂等()
    {
        var machine = new SystemProxyLaunchRestoreMachine();
        machine.EvaluateAtLaunch(true, false);

        Assert.Equal(new[] { SystemProxyLaunchRestoreAction.LogSkipped }, machine.NoteCoreStartFailed());
        Assert.True(machine.SkipNoticeLogged);
        Assert.Empty(machine.NoteCoreStartFailed());   // 重复失败事件不再记
    }

    [Fact]
    public void 启动失败与意外退出跨事件只记一条()
    {
        var machine = new SystemProxyLaunchRestoreMachine();
        machine.EvaluateAtLaunch(true, true);   // Both 来源同样含开关

        Assert.Equal(new[] { SystemProxyLaunchRestoreAction.LogSkipped }, machine.NoteCoreStartFailed());
        Assert.Empty(machine.NoteCoreTerminatedUnexpectedly());   // 幂等位跨失败事件共用
    }

    [Fact]
    public void 仅退出记忆来源失败零动作()
    {
        var machine = new SystemProxyLaunchRestoreMachine();
        machine.EvaluateAtLaunch(false, true);

        Assert.Empty(machine.NoteCoreStartFailed());
        Assert.Empty(machine.NoteCoreTerminatedUnexpectedly());
        Assert.False(machine.SkipNoticeLogged);
    }

    [Fact]
    public void 意外退出记一条跳过警告()
    {
        var machine = new SystemProxyLaunchRestoreMachine();
        machine.EvaluateAtLaunch(true, false);

        Assert.Equal(new[] { SystemProxyLaunchRestoreAction.LogSkipped }, machine.NoteCoreTerminatedUnexpectedly());
    }

    // ---- 开关关路径零变化（不挂起不设置不记日志） ----

    [Fact]
    public void 开关关路径全程零动作()
    {
        var machine = new SystemProxyLaunchRestoreMachine();
        machine.EvaluateAtLaunch(false, false);

        Assert.Empty(machine.NoteCoreBootstrapCompleted());
        Assert.Empty(machine.NoteCoreStartFailed());
        Assert.Empty(machine.NoteCoreTerminatedUnexpectedly());
        Assert.Null(machine.PendingSource);
    }
}
