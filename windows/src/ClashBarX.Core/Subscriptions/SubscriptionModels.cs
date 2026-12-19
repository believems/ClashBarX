using System.Text.Json;
using ClashBarX.Core.Json;

namespace ClashBarX.Core.Subscriptions;

/// <summary>订阅记录（源：RemoteConfigSubscription 的稳定子集；文件名是存储键）。
/// IL3QH9 扩自动更新四字段：默认值兼容旧 JSON；间隔构造钳制 ≥1（对齐 Mac init max 语义；
/// with 变更不经钳制，写入方须走 SubscriptionAutoUpdatePolicy.ClampIntervalHours）。</summary>
public sealed record SubscriptionInfo(
    string Url,
    string FileName,
    DateTimeOffset AddedAt,
    DateTimeOffset? LastSuccessAt,
    bool AutoUpdateEnabled = false,
    int AutoUpdateIntervalHours = 6,
    DateTimeOffset? LastAutoUpdateAttemptAt = null,
    DateTimeOffset? NextAutoUpdateDueAt = null)
{
    public int AutoUpdateIntervalHours { get; init; } = Math.Max(1, AutoUpdateIntervalHours);
}

/// <summary>订阅自动更新纯逻辑（IL3QH9，PARITY 稿 §2.1，对齐 Mac RemoteConfigSubscription）：
/// due＝启用且（无到期时刻视为立即到期——Mac nextUpdateAt nil→true 同型，或 now≥due）；
/// 失败退避 min(15min, interval*3600)；成功顺延 interval；间隔钳制 ≥1。</summary>
public static class SubscriptionAutoUpdatePolicy
{
    public const int DefaultIntervalHours = 6;
    public const int MinimumIntervalHours = 1;
    public const int FailureBackoffSeconds = 15 * 60;

    public static int ClampIntervalHours(int intervalHours) => Math.Max(MinimumIntervalHours, intervalHours);

    public static bool IsDue(SubscriptionInfo info, DateTimeOffset now) =>
        info.AutoUpdateEnabled && (info.NextAutoUpdateDueAt is not { } due || now >= due);

    public static DateTimeOffset NextDueAfterSuccess(DateTimeOffset now, int intervalHours) =>
        now.AddHours(ClampIntervalHours(intervalHours));

    public static DateTimeOffset NextDueAfterFailure(DateTimeOffset now, int intervalHours) =>
        now.AddSeconds(Math.Min(FailureBackoffSeconds, ClampIntervalHours(intervalHours) * 3600));

    /// <summary>刷新完成后的到期时刻决议（Mac markSucceeded/markFailed 同型）：
    /// 成功→顺延 interval（无论开关，供后续启用时已有合理到期）；失败且启用且（自动触发或本就到期）→
    /// min 退避；其余保持原到期时刻不动。</summary>
    public static DateTimeOffset? NextDueAfterRefresh(
        SubscriptionInfo current, DateTimeOffset completedAt, bool success, bool isAutoUpdate) =>
        success
            ? NextDueAfterSuccess(completedAt, current.AutoUpdateIntervalHours)
            : current.AutoUpdateEnabled && (isAutoUpdate || IsDue(current, completedAt))
                ? NextDueAfterFailure(completedAt, current.AutoUpdateIntervalHours)
                : current.NextAutoUpdateDueAt;
}

/// <summary>订阅存储的持久化根（subscriptions.json）。</summary>
public sealed record SubscriptionStore(
    IReadOnlyList<SubscriptionInfo> Subscriptions,
    string? SelectedFileName)
{
    public static readonly SubscriptionStore Empty = new(Array.Empty<SubscriptionInfo>(), null);
}

/// <summary>订阅操作异常（对应 ConfigImportService 的 NSError 语义）。</summary>
public sealed class SubscriptionException : Exception
{
    public SubscriptionException(string message)
        : base(message)
    {
    }
}

internal static class SubscriptionStoreJson
{
    public static readonly JsonSerializerOptions Options = new()
    {
        TypeInfoResolver = ClashBarJsonContext.Default,
        Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
        WriteIndented = true,
        PropertyNameCaseInsensitive = true,
    };
}
