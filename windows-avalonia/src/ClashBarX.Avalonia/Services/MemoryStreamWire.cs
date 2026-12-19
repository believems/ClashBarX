using System.Text.Json;
using ClashBarX.Avalonia.ViewModels;
using ClashBarX.Core.Json;
using ClashBarX.Core.Models;

namespace ClashBarX.Avalonia.Services;

/// <summary>
/// memory WS payload → UpdateMemory 转发接线（IL3QGX：UpdateMemory 产品侧零调用方，
/// _memoryInuse 永远 null，TrafficSummary/状态栏内存段永不显示）。
/// 提取为 internal 可测方法（稿 D9）：单测直接驱动接线本身，无需构造 AppHost、
/// 无需替换 sealed 的 StreamCoordinator。解码复用 Core 已登记的 MemorySnapshot
/// （ClashBarJsonContext [JsonSerializable]），经 GetTypeInfo 走 JsonTypeInfo 重载——
/// AOT 安全且无需压制特性（options 泛型重载会报 IL2026/IL3050）。
/// proxyPage 取 getter 晚绑定（SetupProxyPage 装配序内流启动时 VM 已就位，
/// 与 ProcessLogWire 同形态）；post 统一 Dispatcher.UIThread.Post（稿 §6.7）；
/// refreshStatusMisc 刷新状态栏连接+内存段（对齐 WPF SetStatusMisc）。
/// </summary>
internal static class MemoryStreamWire
{
    /// <summary>解码一帧 memory payload 并投递 UpdateMemory；噪声/半包按 JsonException 丢弃（WPF 同口径）。
    /// onSample（IL3QHI）：同 post 编组内喂内存守护样本（UI 线程单线程喂入状态机）。</summary>
    internal static Task HandleMemoryPayload(
        ReadOnlyMemory<byte> payload,
        Func<ProxyPageViewModel?> proxyPage,
        Action<Action> post,
        Action? refreshStatusMisc = null,
        Action<long>? onSample = null)
    {
        try
        {
            MemorySnapshot? snapshot = JsonSerializer.Deserialize(
                payload.Span, JsonSharedOptions.Json.GetTypeInfo(typeof(MemorySnapshot))) as MemorySnapshot;
            if (snapshot != null)
            {
                post(() =>
                {
                    proxyPage()?.UpdateMemory(snapshot.Inuse);
                    refreshStatusMisc?.Invoke();
                    onSample?.Invoke(snapshot.Inuse);
                });
            }
        }
        catch (JsonException)
        {
            // 噪声/半包 payload 丢弃（traffic/logs 同族；WPF memory 流亦仅捕 JsonException）
        }

        return Task.CompletedTask;
    }
}
