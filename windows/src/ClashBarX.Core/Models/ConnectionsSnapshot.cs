using System.Text.Json;
using System.Text.Json.Serialization;
using ClashBarX.Core.Json;

namespace ClashBarX.Core.Models;

/// <summary>
/// 连接列表快照（源：Connection.swift 的 ConnectionsSnapshot）。
/// W5 件E A15：解码保留全量，显示层按目标决定截断（远程全量、本地 <see cref="RetainedConnectionLimit"/>）；
/// totalCount 统计全量，供标题栏显示真实总数。统计链（ConnectionStatisticsService）吃全量不吃截断。
/// </summary>
[JsonConverter(typeof(ConnectionsSnapshotConverter))]
public sealed record ConnectionsSnapshot(
    int TotalCount,
    IReadOnlyList<ConnectionSummary> Connections,
    long? UploadTotal,
    long? DownloadTotal)
{
    public const int RetainedConnectionLimit = 120;

    public static readonly ConnectionsSnapshot Empty = new(0, Array.Empty<ConnectionSummary>(), null, null);

    /// <summary>
    /// 显示层截断分岔（源：retainedConnections(forDashboard:)）：远程目标（dashboard）全量保留，
    /// 本地保留前 <see cref="RetainedConnectionLimit"/> 条（上游有意设计，本地不放开）。
    /// </summary>
    public IReadOnlyList<ConnectionSummary> RetainedConnections(bool forDashboard) =>
        forDashboard
            ? Connections
            : Connections.Count <= RetainedConnectionLimit
                ? Connections
                : Connections.Take(RetainedConnectionLimit).ToList();

    public static ConnectionsSnapshot FromJson(JsonElement element)
    {
        if (element.ValueKind != JsonValueKind.Object)
        {
            throw new JsonException($"连接快照应为对象，实际为 {element.ValueKind}");
        }

        long? uploadTotal = FlexibleJson.Int64OrNull(element, "uploadTotal");
        long? downloadTotal = FlexibleJson.Int64OrNull(element, "downloadTotal");

        if (!FlexibleJson.TryGet(element, "connections", out var array))
        {
            return new ConnectionsSnapshot(0, Array.Empty<ConnectionSummary>(), uploadTotal, downloadTotal);
        }

        if (array.ValueKind != JsonValueKind.Array)
        {
            throw new JsonException($"connections 应为数组，实际为 {array.ValueKind}");
        }

        var all = new List<ConnectionSummary>();
        foreach (var item in array.EnumerateArray())
        {
            all.Add(ConnectionSummary.FromJson(item, parseStartTimestamp: false));
        }

        return new ConnectionsSnapshot(all.Count, all, uploadTotal, downloadTotal);
    }
}

public sealed class ConnectionsSnapshotConverter : JsonConverter<ConnectionsSnapshot>
{
    public override ConnectionsSnapshot? Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options)
    {
        using var document = JsonDocument.ParseValue(ref reader);
        return ConnectionsSnapshot.FromJson(document.RootElement);
    }

    public override void Write(Utf8JsonWriter writer, ConnectionsSnapshot value, JsonSerializerOptions options) =>
        throw new NotSupportedException("仅反序列化");
}
