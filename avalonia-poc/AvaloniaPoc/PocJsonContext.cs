using System.Text.Json.Serialization;
using ClashBarX.Core.Models;
using ClashBarX.Core.Subscriptions;

namespace AvaloniaPoc;

/// <summary>判据①第三档：+JSON source-gen（判据②试编的同一份 context，量进体积曲线）。</summary>
[JsonSourceGenerationOptions(PropertyNameCaseInsensitive = false)]
[JsonSerializable(typeof(LogLine))]
[JsonSerializable(typeof(LogsResponse))]
[JsonSerializable(typeof(DelayMeasurement))]
[JsonSerializable(typeof(GroupDelayMeasurement))]
[JsonSerializable(typeof(VersionInfo))]
[JsonSerializable(typeof(CoreUpgradeResponse))]
[JsonSerializable(typeof(ProxyGroupsResponse))]
[JsonSerializable(typeof(ProxyGroup))]
[JsonSerializable(typeof(RulesSummary))]
[JsonSerializable(typeof(SubscriptionStore))]
[JsonSerializable(typeof(SubscriptionInfo))]
[JsonSerializable(typeof(ClashBarX.Core.ServiceChecks.ServiceCheckEntry))]
[JsonSerializable(typeof(List<ClashBarX.Core.ServiceChecks.ServiceCheckEntry>))]
[JsonSerializable(typeof(System.Text.Json.Nodes.JsonObject))]
[JsonSerializable(typeof(System.Text.Json.Nodes.JsonArray))]
[JsonSerializable(typeof(System.Text.Json.Nodes.JsonNode))]
public partial class PocJsonContext : JsonSerializerContext;
