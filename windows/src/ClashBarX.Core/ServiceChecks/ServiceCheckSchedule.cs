namespace ClashBarX.Core.ServiceChecks;

/// <summary>
/// 面板可见期间的刷新调度决策（源：ServiceCheckSchedule）：纯函数，
/// 时间与间隔全部参数注入供测试（勿读系统时钟）。
/// </summary>
public static class ServiceCheckSchedule
{
    /// <summary>面板已关不刷；尚无刷新记录即刷（开面板即刷）；否则距上次刷新超过间隔才刷。</summary>
    public static bool ShouldRefresh(
        bool panelPresented,
        DateTimeOffset? lastRefreshAt,
        DateTimeOffset now,
        TimeSpan interval)
    {
        if (!panelPresented)
        {
            return false;
        }

        if (lastRefreshAt is not { } last)
        {
            return true;
        }

        return now - last >= interval;
    }
}
