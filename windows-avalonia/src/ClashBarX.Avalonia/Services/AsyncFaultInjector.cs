namespace ClashBarX.Avalonia.Services;

/// <summary>
/// IL3HVE H5 取证抛点（双重门：ForensicMode 离屏取证 **且** 显式环境变量，先例
/// CLASHBARX_SETTLE_SELFTEST）。两者任一未设时一切行为逐字不变——产品 hot path 零测试口。
/// 抛点须落在**无 catch 逃逸面**才能验到全局钩子：A 组补 catch 后 handler 内抛点会被兜住
/// 走 toast，到不了钩子；故钩子证据另用 Post lambda（无 catch）注入。
/// 选择器取消是正常路径，不是失败场景，不得当失败取证。
/// </summary>
internal static class AsyncFaultInjector
{
    public const string EnvironmentVariable = "CLASHBARX_ASYNC_FAULT";

    /// <summary>门判据：取证模式开 + 环境变量非空。</summary>
    internal static bool IsEnabled =>
        ForensicMode.IsVisualDump
        && Environment.GetEnvironmentVariable(EnvironmentVariable) is { Length: > 0 };

    /// <summary>是否注入指定抛点（逗号分隔清单）。</summary>
    internal static bool Has(string name) =>
        IsEnabled
        && Environment.GetEnvironmentVariable(EnvironmentVariable)!
            .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
            .Contains(name, StringComparer.Ordinal);

    /// <summary>命中即抛（未命中逐字不变）。</summary>
    internal static void Throw(string name)
    {
        if (Has(name))
        {
            throw new InvalidOperationException($"[async-fault:{name}] injected for IL3HVE H5");
        }
    }

    private static int _elevationCall;

    /// <summary>H6/E6 提权 false 分支门内轮转：两抛点同时启用时，首次＝1223 用户取消（轻反馈）、
    /// 次次＝非 1223（Error toast），使一次取证跑覆盖两类反馈形态。不弹真 UAC、不真提权。</summary>
    internal static string? NextElevationFault()
    {
        bool cancel = Has("elevation-cancel");
        bool fail = Has("elevation-fail");
        if (!cancel && !fail)
        {
            return null;
        }

        if (cancel && fail)
        {
            return Interlocked.Increment(ref _elevationCall) % 2 == 1 ? "cancel" : "fail";
        }

        return cancel ? "cancel" : "fail";
    }
}
