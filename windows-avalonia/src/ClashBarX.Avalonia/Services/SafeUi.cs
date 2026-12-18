using Avalonia.Threading;

namespace ClashBarX.Avalonia.Services;

/// <summary>
/// 异步异常处置共用原语（IL3HVE）。纪律来自 WPF IL3HFP 返工：catch 内的日志/反馈自身
/// 必须永不抛，否则把「未观察不崩」改成「日志抛则崩」。非 UI 源编组到 UI 线程时，
/// lambda 自身包 catch，且 catch 内只走 FatalLog 文件通道、不得再调任何 UI 对象——
/// 否则 catch 自身抛会再次触发 Dispatcher 钩子，在新调用栈上形成重入。
/// </summary>
internal static class SafeUi
{
    /// <summary>永不抛日志：日志通道自身抛时吞掉（文件通道由 FatalLog 兜）。</summary>
    internal static void Log(Action<string> log, string message)
    {
        try
        {
            log(message);
        }
        catch
        {
            // 日志通道自身失败不得二次逃逸
        }
    }

    /// <summary>永不抛执行：work 抛 → 记日志，异常不逃逸出本调用栈。</summary>
    internal static void Run(Action work, string name, Action<string> log)
    {
        try
        {
            work();
        }
        catch (Exception error)
        {
            Log(log, $"[{name}] {error.Message}");
        }
    }

    /// <summary>失败语义反馈：日志页 + Error toast，两通道各自永不抛（成功文案不得走此路）。</summary>
    internal static void Fail(string message, Action<string> log, Action<string, InfoBarSeverity>? toast)
    {
        Log(log, message);
        if (toast is null)
        {
            return;
        }

        try
        {
            toast(message, InfoBarSeverity.Error);
        }
        catch
        {
            // 反馈通道自身失败不得二次逃逸；日志通道已记
        }
    }

    /// <summary>
    /// 编组到 UI 线程执行（线程判定用 CheckAccess，不靠猜）。UI 源同步执行；非 UI 源 Post，
    /// lambda 自身包 catch，catch 内只走文件通道。关停期框架拒入队并静默 Aborted（天然免疫）。
    /// </summary>
    internal static void Post(Action work, string name)
    {
        try
        {
            // E4（IL3HVN）：关停期框架拒入队同效注入（双重门内，门闭逐字不变）——
            // 验「调完不抛/不崩＋无投递副作用」黑盒口径，不依赖真实 Dispatcher 关停。
            AsyncFaultInjector.Throw("post-shutdown");
            if (Dispatcher.UIThread.CheckAccess())
            {
                Run(work, name, FatalLog.Note);
                return;
            }

            Dispatcher.UIThread.Post(() =>
            {
                try
                {
                    work();
                }
                catch (Exception error)
                {
                    FatalLog.Note($"[ui-post:{name}] {error.Message}");
                }
            });
        }
        catch (Exception error)
        {
            FatalLog.Note($"[ui-post-dispatch:{name}] {error.Message}");
        }
    }
}
