using System.Text.Json.Nodes;
using System.Text.Json.Serialization;
using ClashBarX.Core.Config;
using ClashBarX.Core.Models;
using ClashBarX.Core.Remote;
using ClashBarX.Core.ServiceChecks;
using ClashBarX.Core.Ssid;
using ClashBarX.Core.Subscriptions;
using ClashBarX.Core.Updates;

namespace ClashBarX.Core.Json;

/// <summary>
/// 全仓 STJ source-gen 上下文（NativeAOT 反射死点的解法，蓝本：avalonia-poc 判据② 的 PocJsonContext 试编）。
/// 规则：凡走 JsonSerializer 的根类型必须在此登记。泛型入口（RequestAsync&lt;T&gt;）以 IJsonRoot 标记接口
/// 做编译期强制枚举；具体类型调用点漏登记时 JIT 下即抛「metadata for type ... was not provided」，
/// 测试期就能暴露（AOT 无反射兜底，JIT 也不设兜底，两者行为一致）。JsonContextCoverageTests
/// 反射核对 IJsonRoot 实现集与注册集闭环。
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
[JsonSerializable(typeof(ProviderSummary))]
[JsonSerializable(typeof(RulesSummary))]
[JsonSerializable(typeof(ConfigSnapshot))]
[JsonSerializable(typeof(ConnectionsSnapshot))]
[JsonSerializable(typeof(ConnectionSummary))]
[JsonSerializable(typeof(TrafficSnapshot))]
[JsonSerializable(typeof(MemorySnapshot))]
[JsonSerializable(typeof(ProviderDetail))]
[JsonSerializable(typeof(ProviderProxyNode))]
[JsonSerializable(typeof(ProviderSubscriptionInfo))]
[JsonSerializable(typeof(SubscriptionStore))]
[JsonSerializable(typeof(SubscriptionInfo))]
[JsonSerializable(typeof(ServiceCheckEntry))]
[JsonSerializable(typeof(List<ServiceCheckEntry>))]
[JsonSerializable(typeof(RemoteMachineStorage))]
// last-good 配置回滚持久化（W2：LastGoodConfigStore 单文件 JSON 载荷，.tmp+Move 原子写）
[JsonSerializable(typeof(LastGoodRevision))]
// SSID 策略规则（设置持久化 SsidStrategyRulesJson 的根类型；批3 Avalonia 轨 AOT 化补登记，
// WPF 轨沿用反射序列化不受影响，wire 格式逐字一致）
[JsonSerializable(typeof(SsidStrategyRule))]
[JsonSerializable(typeof(List<SsidStrategyRule>))]
// GitHub Releases DTO（批3 终验 AOT 清零补登：AppReleaseService 原走无 resolver 的
// ReadFromJsonAsync<T> 反射死点，NativeAOT 下运行时抛——注册后改 context 重载）
[JsonSerializable(typeof(AppReleaseInfo))]
[JsonSerializable(typeof(AppReleaseAsset))]
[JsonSerializable(typeof(List<AppReleaseInfo>))]
[JsonSerializable(typeof(JsonObject))]
[JsonSerializable(typeof(JsonArray))]
[JsonSerializable(typeof(JsonNode))]
internal sealed partial class ClashBarJsonContext : JsonSerializerContext;
