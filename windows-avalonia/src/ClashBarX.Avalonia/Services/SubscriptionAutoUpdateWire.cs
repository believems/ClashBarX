using ClashBarX.Core.Subscriptions;

namespace ClashBarX.Avalonia.Services;

/// <summary>订阅自动更新 tick 扫描（IL3QH9，稿 §2.1：due 过滤＋文件名排序，
/// 对齐 Mac performDueRemoteConfigAutoUpdatesIfNeeded；fake 列表＋fake now 可注入，L2 可测）。</summary>
internal static class SubscriptionAutoUpdateWire
{
    internal static IReadOnlyList<SubscriptionInfo> SelectDue(
        IEnumerable<SubscriptionInfo> subscriptions, DateTimeOffset now) =>
        subscriptions
            .Where(info => SubscriptionAutoUpdatePolicy.IsDue(info, now))
            .OrderBy(info => info.FileName, StringComparer.OrdinalIgnoreCase)
            .ToList();
}

/// <summary>每订阅刷新 in-flight 门（IL3QH9，稿 I4：对齐 Mac phase != .refreshing——
/// 自动 tick 与手动刷新同订阅并发时第二次调用早退；文件名大小写不敏感对齐存储键比较口径）。</summary>
internal sealed class SubscriptionRefreshGate
{
    private readonly object _gate = new();
    private readonly HashSet<string> _inFlight = new(StringComparer.OrdinalIgnoreCase);

    internal bool TryEnter(string fileName)
    {
        lock (_gate)
        {
            return _inFlight.Add(fileName);
        }
    }

    internal void Exit(string fileName)
    {
        lock (_gate)
        {
            _inFlight.Remove(fileName);
        }
    }
}
