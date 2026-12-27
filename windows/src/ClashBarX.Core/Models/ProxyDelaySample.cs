namespace ClashBarX.Core.Models;

/// <summary>
/// 延迟历史样本（W6 件F F2，对齐上游 mihomo API 的 delay history 三元组）。
/// 旧内核仅上报 delay（time/startedAt 为 null）；新内核上报 {delay, time, startedAt}。
/// 显示层沿用 int 延迟面（DelayHistory），三元组用于时间窗去重与未来历史曲线。
/// </summary>
public sealed record ProxyDelaySample(int Delay, long? Time, long? StartedAt);
