using System.Text.Json.Serialization;
using ClashBarX.Core.Models;
using ClashBarX.Core.ServiceChecks;
using ClashBarX.Core.Subscriptions;

namespace CoreAotShell;

/// <summary>
/// 判据② 试编：为 Core 走 System.Text.Json 的公开根类型补 JsonSerializerContext source-gen。
/// 实际迁移时此文件应放进 ClashBarX.Core（RemoteMachineStorage 为 internal，context 须与类型同程序集）。
/// </summary>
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
[JsonSerializable(typeof(ServiceCheckEntry))]
[JsonSerializable(typeof(List<ServiceCheckEntry>))]
[JsonSerializable(typeof(System.Text.Json.Nodes.JsonObject))]
[JsonSerializable(typeof(System.Text.Json.Nodes.JsonArray))]
[JsonSerializable(typeof(System.Text.Json.Nodes.JsonNode))]
public partial class PocJsonContext : JsonSerializerContext;
