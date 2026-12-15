namespace ClashBarX.Core.Json;

/// <summary>
/// 标记接口：经 Mihomo API 反序列化的响应根类型。RequestAsync&lt;T&gt; 以此约束做编译期
/// 强制枚举——新响应类型漏注册 source-gen 上下文时先因缺标记编译不过；JsonContextCoverageTests
/// 反射核对全部实现均已登记 ClashBarJsonContext。持久化根类型（具体类型调用点）不适用此接口。
/// </summary>
public interface IJsonRoot
{
}
