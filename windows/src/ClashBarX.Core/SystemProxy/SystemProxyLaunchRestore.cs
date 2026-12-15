namespace ClashBarX.Core.SystemProxy;

/// <summary>启动时自动开启系统代理的求值判定（纯逻辑；源：SystemProxyLaunchRestorePolicy）。</summary>
public static class SystemProxyLaunchRestorePolicy
{
    /// <summary>开关开或退出记忆为开即挂起（源：shouldPendRestore——autoEnableOnLaunch || quitStateWasEnabled）。</summary>
    public static bool ShouldPendRestore(bool autoEnableOnLaunch, bool quitStateWasEnabled) =>
        autoEnableOnLaunch || quitStateWasEnabled;
}

/// <summary>挂起恢复意图的来源（源：PendingSource——来源固化于求值时，会话中途切开关零副作用）。</summary>
public enum SystemProxyLaunchRestoreSource
{
    /// <summary>仅退出记忆（开关关）：不记挂起 info 日志与失败 warning。</summary>
    QuitMemory,

    /// <summary>仅启动开关（退出记忆为关）。</summary>
    LaunchAutoEnable,

    /// <summary>开关与退出记忆同时命中。</summary>
    Both,
}

/// <summary>状态机动作（源：Action——机器只记账不执行，动作由调用方解释为日志/设置调用）。</summary>
public enum SystemProxyLaunchRestoreAction
{
    /// <summary>求值产出挂起意图（来源看机器 PendingSource）。</summary>
    PendRestore,

    /// <summary>挂起来源含启动开关：记一条「等待内核就绪」info 日志。</summary>
    LogArmed,

    /// <summary>内核就绪且挂起未消费：调用方执行实际设置。</summary>
    ApplyRestore,

    /// <summary>失败路径（启动失败/意外退出）：记一条「请手动开启」warning（幂等一次）。</summary>
    LogSkipped,
}

/// <summary>
/// 启动恢复意图的事件状态机（纯逻辑，零 IO 零 WPF；源：SystemProxyLaunchRestoreMachine——
/// 语义对齐非逐字移植）。只记账挂起来源与跳过提示幂等位；系统代理的实际设置由
/// 调用方在收到 ApplyRestore 后走既有恢复链执行。
/// </summary>
public sealed class SystemProxyLaunchRestoreMachine
{
    /// <summary>挂起来源（null = 无挂起意图）。</summary>
    public SystemProxyLaunchRestoreSource? PendingSource { get; private set; }

    /// <summary>失败提示是否已记（跨启动失败/意外退出两类事件只记一条）。</summary>
    public bool SkipNoticeLogged { get; private set; }

    /// <summary>
    /// 启动早期求值（唯一求值入口，其后只消费不清账）：开关快照 × 退出记忆 →
    /// 挂起意图；来源含启动开关时附带 LogArmed。
    /// </summary>
    public IReadOnlyList<SystemProxyLaunchRestoreAction> EvaluateAtLaunch(
        bool autoEnableOnLaunch,
        bool quitStateWasEnabled)
    {
        SystemProxyLaunchRestoreSource? source = ResolveSource(autoEnableOnLaunch, quitStateWasEnabled);
        if (source is null)
        {
            return Array.Empty<SystemProxyLaunchRestoreAction>();
        }

        PendingSource = source;
        List<SystemProxyLaunchRestoreAction> actions = new() { SystemProxyLaunchRestoreAction.PendRestore };
        if (IncludesLaunchAutoEnable(source.Value))
        {
            actions.Add(SystemProxyLaunchRestoreAction.LogArmed);
        }

        return actions;
    }

    /// <summary>内核就绪信号（源：coreBootstrapCompleted）：挂起未清即产出 ApplyRestore（幂等，不改状态）。</summary>
    public IReadOnlyList<SystemProxyLaunchRestoreAction> NoteCoreBootstrapCompleted() =>
        PendingSource is null
            ? Array.Empty<SystemProxyLaunchRestoreAction>()
            : new[] { SystemProxyLaunchRestoreAction.ApplyRestore };

    /// <summary>内核启动失败（源：coreStartFailed——归并 Mac 的 reportCoreStartFailure 触点）。</summary>
    public IReadOnlyList<SystemProxyLaunchRestoreAction> NoteCoreStartFailed() => NoteCoreFailure();

    /// <summary>内核意外退出（源：coreTerminatedUnexpectedly）。</summary>
    public IReadOnlyList<SystemProxyLaunchRestoreAction> NoteCoreTerminatedUnexpectedly() => NoteCoreFailure();

    /// <summary>恢复已消费（源：restoreConsumed）：清挂起意图；其后就绪/失败事件零动作。</summary>
    public void RestoreConsumed() => PendingSource = null;

    private IReadOnlyList<SystemProxyLaunchRestoreAction> NoteCoreFailure()
    {
        if (PendingSource is not { } source || !IncludesLaunchAutoEnable(source) || SkipNoticeLogged)
        {
            return Array.Empty<SystemProxyLaunchRestoreAction>();
        }

        SkipNoticeLogged = true;
        return new[] { SystemProxyLaunchRestoreAction.LogSkipped };
    }

    private static SystemProxyLaunchRestoreSource? ResolveSource(bool autoEnableOnLaunch, bool quitStateWasEnabled) =>
        (autoEnableOnLaunch, quitStateWasEnabled) switch
        {
            (true, true) => SystemProxyLaunchRestoreSource.Both,
            (true, false) => SystemProxyLaunchRestoreSource.LaunchAutoEnable,
            (false, true) => SystemProxyLaunchRestoreSource.QuitMemory,
            _ => null,
        };

    /// <summary>来源是否含启动开关（仅退出记忆的挂起不记 info/警告日志——开关关路径零变化）。</summary>
    private static bool IncludesLaunchAutoEnable(SystemProxyLaunchRestoreSource source) =>
        source != SystemProxyLaunchRestoreSource.QuitMemory;
}
