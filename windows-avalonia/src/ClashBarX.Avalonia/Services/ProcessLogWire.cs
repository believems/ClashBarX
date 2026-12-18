using ClashBarX.Avalonia.ViewModels;
using ClashBarX.Core.Logging;

namespace ClashBarX.Avalonia.Services;

/// <summary>
/// 进程日志转发接线（IL3QKV-1：OnLog 产品侧零订阅，内核启动失败/秒退时 mihomo 自身
/// stderr 不进日志页——此时 API logs WS 流也无产出，最该看日志时日志页空白）。
/// 提取为 internal 可测方法（稿 D9）：单测直接驱动接线本身，无需构造 AppHost。
/// logsPage 取 getter 晚绑定：Initialize 接线点日志页尚未装配（SetupLogsPage 在后），
/// getter 在 post 回调内求值（UI 线程消费时装配已完成），对齐 WPF PostUi＋字段读语义；
/// 直接传实例会把 null 永久捕获进闭包。等级归一用 NormalizeLevel（进程日志口径），
/// 与 WS 流的 TryDecode 是两条来源不同的 API，勿混用。
/// 产出端已过 LogFloodGate，消费端不再套防洪门（D4：重复闸会误杀）。
/// </summary>
internal static class ProcessLogWire
{
    /// <summary>把 manager.OnLog 接到日志页队列（post 传 Dispatcher.UIThread.Post）。</summary>
    internal static void WireProcessLogForwarding(
        MihomoProcessManager manager, Func<LogsPageViewModel?> logsPage, Action<Action> post)
    {
        manager.OnLog += line => post(() => logsPage()?.QueueMihomoLog(MihomoLogDecoder.NormalizeLevel(line), line));
    }
}
