using ClashBarX.Core.MemoryGuard;

namespace ClashBarX.Core.Tests.MemoryGuard;

/// <summary>
/// 内存守护状态机规格测试（IL3QHI，MEMORY 稿 §5 的 L1 层，双平台共享规格）：
/// 未超阈值不动／去抖 D=5 样本成立／单尖峰不误杀／冷却 600s 窗内不触发／冷却后仍超再次重启／
/// 达 M=3 熔断不再重启／计数清零＝冷却结束后连续 D 样本低于阈值／窗＝自启用起累计／
/// 关闭档全静默／in-flight 不触发／熔断后重设档位恢复——全部 fake clock 注入，不靠真实等待。
/// 时序锚点：重启决议发生在第 D 个样本时刻（TriggerRestart 返回该时刻），冷却以此为基准。
/// </summary>
public class MemoryGuardStateMachineTests
{
    private static readonly DateTimeOffset T0 = new(2026, 12, 19, 12, 0, 0, TimeSpan.Zero);

    private const long OverGb1 = 1L * 1024 * 1024 * 1024 + 1024;
    private const long UnderGb1 = 512L * 1024 * 1024;

    private static MemoryGuardStateMachine Armed(MemoryGuardLevel level = MemoryGuardLevel.Gb1)
    {
        var machine = new MemoryGuardStateMachine();
        machine.SetLevel(level);
        return machine;
    }

    /// <summary>喂 n 个超阈样本（间隔 1s），返回最后一个决议。</summary>
    private static MemoryGuardSampleResult FeedOver(MemoryGuardStateMachine machine, int n, DateTimeOffset start)
    {
        MemoryGuardSampleResult last = default;
        for (int i = 0; i < n; i++)
        {
            last = machine.OnSample(OverGb1, start.AddSeconds(i));
        }

        return last;
    }

    /// <summary>触发一次重启（喂满 D 样本）＋归还 in-flight，返回重启决议时刻。</summary>
    private static DateTimeOffset TriggerRestart(MemoryGuardStateMachine machine, DateTimeOffset start)
    {
        MemoryGuardSampleResult result = FeedOver(machine, MemoryGuardStateMachine.DebounceSamples, start);
        Assert.True(result.ShouldRestart);
        machine.SetRestartInFlight(false);
        return start.AddSeconds(MemoryGuardStateMachine.DebounceSamples - 1);
    }

    [Fact]
    public void 关闭档_全静默()
    {
        var machine = Armed(MemoryGuardLevel.Off);

        MemoryGuardSampleResult result = FeedOver(machine, 20, T0);

        Assert.False(result.ShouldRestart);
        Assert.False(machine.IsEnabled);
        Assert.Equal(0, machine.RestartCount);
    }

    [Fact]
    public void 未超阈值_不动()
    {
        var machine = Armed();

        for (int i = 0; i < 20; i++)
        {
            Assert.False(machine.OnSample(UnderGb1, T0.AddSeconds(i)).ShouldRestart);
        }

        Assert.Equal(0, machine.RestartCount);
    }

    [Fact]
    public void 去抖_D样本成立_第D个触发重启()
    {
        var machine = Armed();

        for (int i = 0; i < MemoryGuardStateMachine.DebounceSamples - 1; i++)
        {
            Assert.False(machine.OnSample(OverGb1, T0.AddSeconds(i)).ShouldRestart);
        }

        MemoryGuardSampleResult fifth = machine.OnSample(OverGb1, T0.AddSeconds(4));
        Assert.True(fifth.ShouldRestart);
        Assert.False(fifth.JustBroken);
        Assert.Equal(1, machine.RestartCount);
    }

    [Fact]
    public void 单尖峰_不误杀_去抖计数被低于阈值样本重置()
    {
        var machine = Armed();

        Assert.False(machine.OnSample(OverGb1, T0).ShouldRestart);
        Assert.False(machine.OnSample(UnderGb1, T0.AddSeconds(1)).ShouldRestart);
        MemoryGuardSampleResult last = FeedOver(machine, MemoryGuardStateMachine.DebounceSamples - 1, T0.AddSeconds(2));

        Assert.False(last.ShouldRestart);   // 尖峰前的 1 个不累计
        Assert.True(machine.OnSample(OverGb1, T0.AddSeconds(10)).ShouldRestart);
    }

    [Fact]
    public void 阈值边界_等于阈值计入()
    {
        var machine = Armed();
        long exact = MemoryGuardLevel.Gb1.ThresholdBytes()!.Value;

        MemoryGuardSampleResult last = default;
        for (int i = 0; i < MemoryGuardStateMachine.DebounceSamples; i++)
        {
            last = machine.OnSample(exact, T0.AddSeconds(i));
        }

        Assert.True(last.ShouldRestart);   // lovitus inuse >= thresholdBytes 同型
    }

    [Fact]
    public void 冷却窗内_不触发()
    {
        var machine = Armed();
        DateTimeOffset restartAt = TriggerRestart(machine, T0);

        // 冷却窗内持续超阈（含过去抖门槛）不再重启
        for (int i = 1; i < MemoryGuardStateMachine.CooldownSeconds; i += 60)
        {
            Assert.False(machine.OnSample(OverGb1, restartAt.AddSeconds(i)).ShouldRestart);
        }

        Assert.Equal(1, machine.RestartCount);
    }

    [Fact]
    public void 冷却结束仍超_再次重启_计数累计()
    {
        var machine = Armed();
        DateTimeOffset restartAt = TriggerRestart(machine, T0);

        // 连续采样语义：重启后去抖归零，冷却结束仍超阈须重新满 D 样本再重启
        MemoryGuardSampleResult result = FeedOver(
            machine,
            MemoryGuardStateMachine.DebounceSamples,
            restartAt.AddSeconds(MemoryGuardStateMachine.CooldownSeconds));

        Assert.True(result.ShouldRestart);
        Assert.Equal(2, machine.RestartCount);
    }

    [Fact]
    public void 达M次_熔断_不再重启()
    {
        var machine = Armed();
        DateTimeOffset clock = T0;
        for (int round = 1; round <= MemoryGuardStateMachine.MaxConsecutiveRestarts; round++)
        {
            MemoryGuardSampleResult result = FeedOver(machine, MemoryGuardStateMachine.DebounceSamples, clock);
            Assert.True(result.ShouldRestart);
            Assert.Equal(round == MemoryGuardStateMachine.MaxConsecutiveRestarts, result.JustBroken);
            machine.SetRestartInFlight(false);
            clock = clock.AddSeconds(MemoryGuardStateMachine.DebounceSamples - 1 + MemoryGuardStateMachine.CooldownSeconds);
        }

        Assert.True(machine.IsBroken);
        Assert.False(machine.IsEnabled);
        Assert.Equal(MemoryGuardStateMachine.MaxConsecutiveRestarts, machine.RestartCount);

        // 熔断后任意样本全静默（含冷却窗外）
        Assert.False(FeedOver(machine, 20, clock).ShouldRestart);
        Assert.False(machine.OnSample(UnderGb1, clock.AddSeconds(1)).ShouldRestart);
    }

    [Fact]
    public void 计数清零_冷却结束后连续D样本低于阈值()
    {
        var machine = Armed();
        DateTimeOffset restartAt = TriggerRestart(machine, T0);
        Assert.Equal(1, machine.RestartCount);

        DateTimeOffset afterCooldown = restartAt.AddSeconds(MemoryGuardStateMachine.CooldownSeconds);
        for (int i = 0; i < MemoryGuardStateMachine.DebounceSamples; i++)
        {
            machine.OnSample(UnderGb1, afterCooldown.AddSeconds(i));
        }

        Assert.Equal(0, machine.RestartCount);

        // 清零后再泄漏＝新窗第 1 次（非熔断）
        DateTimeOffset next = afterCooldown.AddSeconds(60);
        MemoryGuardSampleResult result = FeedOver(machine, MemoryGuardStateMachine.DebounceSamples, next);
        Assert.True(result.ShouldRestart);
        Assert.False(result.JustBroken);
        Assert.Equal(1, machine.RestartCount);
    }

    [Fact]
    public void 计数清零_冷却期内低于阈值样本不计入()
    {
        var machine = Armed();
        DateTimeOffset restartAt = TriggerRestart(machine, T0);

        // 冷却期内喂满 D 个低于阈值样本——不得清零
        for (int i = 0; i < MemoryGuardStateMachine.DebounceSamples; i++)
        {
            machine.OnSample(UnderGb1, restartAt.AddSeconds(60 + i));
        }

        Assert.Equal(1, machine.RestartCount);

        // 冷却结束后须重新连续 D 个才清零
        DateTimeOffset afterCooldown = restartAt.AddSeconds(MemoryGuardStateMachine.CooldownSeconds);
        for (int i = 0; i < MemoryGuardStateMachine.DebounceSamples - 1; i++)
        {
            machine.OnSample(UnderGb1, afterCooldown.AddSeconds(i));
        }

        Assert.Equal(1, machine.RestartCount);
        machine.OnSample(UnderGb1, afterCooldown.AddSeconds(MemoryGuardStateMachine.DebounceSamples - 1));
        Assert.Equal(0, machine.RestartCount);
    }

    [Fact]
    public void 计数清零_须连续_中断重新累计()
    {
        var machine = Armed();
        DateTimeOffset restartAt = TriggerRestart(machine, T0);

        DateTimeOffset afterCooldown = restartAt.AddSeconds(MemoryGuardStateMachine.CooldownSeconds);
        for (int i = 0; i < MemoryGuardStateMachine.DebounceSamples - 1; i++)
        {
            machine.OnSample(UnderGb1, afterCooldown.AddSeconds(i));
        }

        machine.OnSample(OverGb1, afterCooldown.AddSeconds(10));   // 中断连续
        for (int i = 0; i < MemoryGuardStateMachine.DebounceSamples - 1; i++)
        {
            machine.OnSample(UnderGb1, afterCooldown.AddSeconds(20 + i));
        }

        Assert.Equal(1, machine.RestartCount);   // 两段各 D-1 不抵一次清零
    }

    [Fact]
    public void InFlight_期间不触发_归还后恢复()
    {
        var machine = Armed();
        DateTimeOffset restartAt = TriggerRestart(machine, T0);
        machine.SetRestartInFlight(true);   // 模拟链未归还

        Assert.False(FeedOver(machine, 10, restartAt.AddSeconds(10)).ShouldRestart);

        machine.SetRestartInFlight(false);
        DateTimeOffset afterCooldown = restartAt.AddSeconds(MemoryGuardStateMachine.CooldownSeconds);
        Assert.True(machine.OnSample(OverGb1, afterCooldown).ShouldRestart);
    }

    [Fact]
    public void 熔断后_重设档位恢复()
    {
        var machine = Armed();
        DateTimeOffset clock = T0;
        for (int round = 0; round < MemoryGuardStateMachine.MaxConsecutiveRestarts; round++)
        {
            clock = TriggerRestart(machine, clock)
                .AddSeconds(MemoryGuardStateMachine.CooldownSeconds);
        }

        Assert.True(machine.IsBroken);

        machine.SetLevel(MemoryGuardLevel.Gb1);   // 重设同档＝重新启用（D3 用户手动干预）
        Assert.False(machine.IsBroken);
        Assert.Equal(0, machine.RestartCount);
        Assert.True(FeedOver(machine, MemoryGuardStateMachine.DebounceSamples, clock).ShouldRestart);
    }

    [Fact]
    public void 档位变更_状态全清_窗自启用起累计()
    {
        var machine = Armed();
        TriggerRestart(machine, T0);
        Assert.Equal(1, machine.RestartCount);

        machine.SetLevel(MemoryGuardLevel.Gb2);   // 换档＝重新启用
        Assert.Equal(0, machine.RestartCount);

        // 新档去抖重新累计（Gb1 超阈但 Gb2 未超的样本不计）
        long between = 1L * 1024 * 1024 * 1024 + 1024;
        for (int i = 0; i < 10; i++)
        {
            Assert.False(machine.OnSample(between, T0.AddSeconds(60 + i)).ShouldRestart);
        }

        long overGb2 = 2L * 1024 * 1024 * 1024 + 1024;
        MemoryGuardSampleResult last = default;
        for (int i = 0; i < MemoryGuardStateMachine.DebounceSamples; i++)
        {
            last = machine.OnSample(overGb2, T0.AddSeconds(120 + i));
        }

        Assert.True(last.ShouldRestart);
        Assert.Equal(1, machine.RestartCount);
    }

    [Fact]
    public void 重启后_去抖重新累计()
    {
        var machine = Armed();
        DateTimeOffset restartAt = TriggerRestart(machine, T0);

        // 冷却结束后仅 D-1 个超阈样本——重启后去抖归零，须重新满 D
        DateTimeOffset afterCooldown = restartAt.AddSeconds(MemoryGuardStateMachine.CooldownSeconds);
        MemoryGuardSampleResult last = FeedOver(machine, MemoryGuardStateMachine.DebounceSamples - 1, afterCooldown);
        Assert.False(last.ShouldRestart);
        Assert.True(machine.OnSample(OverGb1, afterCooldown.AddSeconds(10)).ShouldRestart);
    }

    [Theory]
    [InlineData(MemoryGuardLevel.Off, null)]
    [InlineData(MemoryGuardLevel.Mb500, 500L * 1024 * 1024)]
    [InlineData(MemoryGuardLevel.Gb1, 1L * 1024 * 1024 * 1024)]
    [InlineData(MemoryGuardLevel.Gb2, 2L * 1024 * 1024 * 1024)]
    [InlineData(MemoryGuardLevel.Gb5, 5L * 1024 * 1024 * 1024)]
    public void 阈值档_字节值逐字对齐lovitus(MemoryGuardLevel level, long? expected) =>
        Assert.Equal(expected, level.ThresholdBytes());

    [Fact]
    public void 默认状态_关闭档未熔断()
    {
        var machine = new MemoryGuardStateMachine();

        Assert.Equal(MemoryGuardLevel.Off, machine.Level);
        Assert.False(machine.IsEnabled);
        Assert.False(machine.IsBroken);
        Assert.False(machine.OnSample(long.MaxValue, T0).ShouldRestart);
    }
}
