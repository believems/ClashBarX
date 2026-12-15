namespace ClashBarX.Core.ServiceChecks;

/// <summary>探测状态四态（源：ServiceCheckStatus.swift）：Ok 带延迟、Failed 带短消息。</summary>
public enum ServiceCheckStatusKind
{
    Ok,
    Failed,
    Pending,
    Disabled,
}

/// <summary>
/// 服务连通性探测状态（源：ServiceCheckStatus）：Ok(latencyMs) / Failed(message) /
/// Pending / Disabled；record 判等供测试断言。
/// </summary>
public sealed record ServiceCheckStatus(
    ServiceCheckStatusKind Kind,
    int LatencyMs = 0,
    string Message = "")
{
    public static ServiceCheckStatus Ok(int latencyMs) => new(ServiceCheckStatusKind.Ok, latencyMs);

    public static ServiceCheckStatus Failed(string message) => new(ServiceCheckStatusKind.Failed, Message: message);

    public static ServiceCheckStatus Pending { get; } = new(ServiceCheckStatusKind.Pending);

    public static ServiceCheckStatus Disabled { get; } = new(ServiceCheckStatusKind.Disabled);
}
