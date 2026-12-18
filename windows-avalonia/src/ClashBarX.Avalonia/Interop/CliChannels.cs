namespace ClashBarX.Avalonia.Interop;

/// <summary>
/// CLI 跨进程通知通道（IL3QKX T19 --exit／IL3QKY T18 --proxy-guard 共用基建）。
/// 命名硬约束（稿 D5）：ClashBarX.Avalonia.* 前缀＋复用 SingleInstanceGuard.AppendDataRootSuffix——
/// WPF 通道是裸名（ClashBarX.Exit 等），前缀防跨轨误触发；数据根后缀防绿色版/另安装互相误杀。
/// 事件形态对齐 WPF：AutoReset 命名 EventWaitHandle，CLI 侧 TryOpenExisting＋Set（无实例静默）。
/// </summary>
internal static class CliChannels
{
    /// <summary>卸载器温和关闭参数（源：WPF ExitArgument；iss [UninstallRun] 消费）。</summary>
    internal const string ExitArgument = "--exit";

    /// <summary>强杀兜底后的匹配清理参数（稿 D10：短命进程，六要素匹配才翻 ProxyEnable=0）。</summary>
    internal const string CleanupProxyArgument = "--cleanup-proxy";

    private const string ExitEventNameBase = "ClashBarX.Avalonia.Exit";
    private const string GuardTriggerEventNameBase = "ClashBarX.Avalonia.ProxyGuard.Trigger";

    internal static string ExitEventName => SingleInstanceGuard.AppendDataRootSuffix(ExitEventNameBase);

    internal static string GuardTriggerEventName => SingleInstanceGuard.AppendDataRootSuffix(GuardTriggerEventNameBase);

    /// <summary>CLI 侧：通知运行中实例；无实例（TryOpenExisting 失败）静默返回 false。</summary>
    internal static bool TrySignal(string eventName)
    {
        if (EventWaitHandle.TryOpenExisting(eventName, out EventWaitHandle? existing))
        {
            try
            {
                return existing.Set();
            }
            finally
            {
                existing.Dispose();
            }
        }

        return false;
    }

    /// <summary>运行实例侧：建监听事件（首实例创建；AutoReset 一次 Set 放行一个等待）。</summary>
    internal static EventWaitHandle CreateExitListener() => new(false, EventResetMode.AutoReset, ExitEventName);

    internal static EventWaitHandle CreateGuardTriggerListener() => new(false, EventResetMode.AutoReset, GuardTriggerEventName);
}
