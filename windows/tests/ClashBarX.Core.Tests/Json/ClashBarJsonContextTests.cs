using System.Reflection;
using System.Text.Json;
using System.Text.Json.Serialization;
using ClashBarX.Core.Json;
using ClashBarX.Core.Models;
using ClashBarX.Core.Remote;
using ClashBarX.Core.ServiceChecks;
using ClashBarX.Core.Subscriptions;

namespace ClashBarX.Core.Tests.Json;

/// <summary>
/// STJ source-gen 上下文覆盖闭环（蓝本：avalonia-poc 判据②）。RequestAsync&lt;T&gt; 以 IJsonRoot
/// 标记接口做编译期强制枚举，本测试补反射侧核对（实现集 ⊆ ClashBarJsonContext 注册集），
/// 并钉住各持久化 options 挂 source-gen 后行为不变：字段名形态、缩进、WhenWritingNull、Uri 往返。
/// </summary>
public sealed class ClashBarJsonContextTests
{
    [Fact]
    public void AllIJsonRootImplementationsAreRegisteredInContext()
    {
        Assembly core = typeof(ClashBarJsonContext).Assembly;
        var resolver = JsonSharedOptions.Json.TypeInfoResolver!;

        Type[] roots = core.GetTypes()
            .Where(type => type.IsClass && typeof(IJsonRoot).IsAssignableFrom(type))
            .ToArray();

        // 防空集退化（标记接口被误删/改名时这里先红）
        Assert.NotEmpty(roots);
        foreach (Type type in roots)
        {
            Assert.NotNull(resolver.GetTypeInfo(type, JsonSharedOptions.Json));
        }
    }

    [Fact]
    public void SubscriptionStoreKeepsIndentedStoreFormat()
    {
        var store = new SubscriptionStore(
            new[] { new SubscriptionInfo("https://s.example/sub", "sub.yaml", new DateTimeOffset(2026, 1, 1, 0, 0, 0, TimeSpan.Zero), null) },
            "sub.yaml");

        string json = JsonSerializer.Serialize(store, SubscriptionStoreJson.Options);

        // 无 naming policy：属性名原样；WriteIndented 生效
        Assert.Contains("\"Url\":", json);
        Assert.Contains("\n", json);
        SubscriptionStore? decoded = JsonSerializer.Deserialize<SubscriptionStore>(json, SubscriptionStoreJson.Options);
        Assert.Equal("sub.yaml", decoded?.SelectedFileName);
        Assert.Equal("https://s.example/sub", decoded?.Subscriptions[0].Url);
        Assert.Null(decoded?.Subscriptions[0].LastSuccessAt);
    }

    [Fact]
    public void RemoteMachineStorageSkipsNullOptionalField()
    {
        var storage = new RemoteMachineStorage(Array.Empty<RemoteMachine>(), null);

        string json = JsonSerializer.Serialize(storage, RemoteMachineStore.JsonOptions);

        // WhenWritingNull 生效：activeTargetId 为 null 时不出现在产物里
        Assert.DoesNotContain("activeTargetId", json);
        RemoteMachineStorage? decoded = JsonSerializer.Deserialize<RemoteMachineStorage>(json, RemoteMachineStore.JsonOptions);
        Assert.Null(decoded?.ActiveTargetId);
        Assert.Empty(decoded!.Machines);
    }

    [Fact]
    public void ServiceCheckEntryKeepsCamelCaseAndUriRoundTrip()
    {
        var entry = new ServiceCheckEntry(Guid.NewGuid(), "Google", new Uri("https://www.google.com"), isEnabled: true);

        string json = JsonSerializer.Serialize(new List<ServiceCheckEntry> { entry }, ServiceCheckStore.JsonOptions);

        // CamelCase 策略生效（对齐 Mac Codable 形态 id/name/url/isEnabled）+ Uri 往返
        Assert.Contains("\"id\":", json);
        Assert.Contains("\"name\":", json);
        Assert.Contains("\"url\":", json);
        Assert.Contains("\"isEnabled\":", json);
        List<ServiceCheckEntry>? decoded = JsonSerializer.Deserialize<List<ServiceCheckEntry>>(json, ServiceCheckStore.JsonOptions);
        Assert.Equal(entry.Id, decoded?[0].Id);
        Assert.Equal(entry.Name, decoded?[0].Name);
        Assert.Equal(entry.Url, decoded?[0].Url);
        Assert.True(decoded?[0].IsEnabled);
    }

    [Fact]
    public void UnregisteredTypeFailsFastInsteadOfSilentFallback()
    {
        // 共享 options 只挂 source-gen、无反射兜底：未注册类型在 JIT 测试期即抛
        // NotSupportedException（与 NativeAOT 行为一致，本批即靠它暴露 Traffic/MemorySnapshot
        // 等漏登记类型），这是「漏登记在测试期暴露」的机制钉子
        var options = new JsonSerializerOptions(JsonSharedOptions.Json);
        Assert.Throws<NotSupportedException>(
            () => JsonSerializer.Serialize(new UnregisteredPayload(1), options));
    }

    private sealed record UnregisteredPayload(int Value);
}
