using System.Runtime.InteropServices;
using System.Text;

namespace ClashBarX.Avalonia;

/// <summary>
/// 全局异常日志钩子（文件 + Windows 事件日志双通道）。必须先于任何 UI 装配挂上：
/// NativeAOT 下未处理异常无对话框、事件日志无栈（POC 实证 25 分钟排查教训），
/// 文件通道必达，事件日志尽力而为。
/// </summary>
internal static class FatalLog
{
    private static readonly object Gate = new();
    private const string LogFileName = "shell-fatal.log";

    /// <summary>日志目录惰性求值（static readonly 一次求值会固化重定向前的值）：
    /// 数据根被重定向时随数据根走，未重定向时逐字不变（VISUAL_ALIGN_PLAN §4.1-2）。</summary>
    private static string LogDir => Persistence.ClashBarXPaths.IsDataRootRedirected
        ? Path.Combine(Persistence.ClashBarXPaths.AppDataRoot(), "logs")
        : Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "ClashBarX", "logs");

    /// <summary>日志目录（单测口径：未设=原值；设了=重定向）。</summary>
    internal static string LogDirectory => LogDir;

    private const ushort EventLogErrorType = 0x0001;
    private const ushort EventLogInfoType = 0x0004;

    /// <summary>日志页转写回调（AppHost 装配日志页时注入；未注入＝日志页尚未可用，只落文件）。</summary>
    private static Action<string>? _uiSink;

    // 三层防重入之③：进程级深度计数 + 时间窗上限（风暴/重入兜底，超限只走文件通道）。
    // 简单 [ThreadStatic] 标志挡不住主重入路径：TaskScheduler 钩子在 GC finalizer 线程触发 →
    // 转写须 Post 跨线程 → UI 线程执行转写 lambda 时抛 → Dispatcher 钩子在新调用栈上触发
    // （原槽位早已复位）→ 再转写 → 无限循环。故用进程级计数而非线程局部标志。
    private static int _transferDepth;
    private static long _transferWindowStartMs;
    private static int _transferWindowCount;
    private const int TransferWindowMs = 10_000;
    private const int MaxTransfersPerWindow = 8;
    private const int MaxTransferDepth = 2;

    /// <summary>注入/摘除日志页转写回调（传 null 摘除；钩子内调用它不得抛）。
    /// 回调换装即新会话：节流窗与在途深度一并复位（旧窗残留槽位不得卡死新日志页）。</summary>
    internal static void SetUiSink(Action<string>? sink)
    {
        _uiSink = sink;
        Interlocked.Exchange(ref _transferWindowStartMs, 0);
        Interlocked.Exchange(ref _transferWindowCount, 0);
        Interlocked.Exchange(ref _transferDepth, 0);
    }

    /// <summary>永不抛的文件通道标记（供 catch 内使用：只落文件，不触 UI、不触转写）。</summary>
    internal static void Note(string message) =>
        Write($"[{DateTime.Now:yyyy-MM-dd HH:mm:ss.fff}] NOTE  {message}\n");

    /// <summary>挂非 Avalonia 域钩子（AppDomain / TaskScheduler）。必须在 Main 最前调用，
    /// 但切记不可在此触碰 Dispatcher.UIThread：它是惰性静态，UsePlatformDetect 之前访问会
    /// 以空 Locator 固化 NullDispatcherImpl，之后 MainLoop 即抛 PlatformNotSupportedException。</summary>
    public static void Attach()
    {
        AppDomain.CurrentDomain.UnhandledException += (_, e) =>
            Report("AppDomain", e.ExceptionObject as Exception);
        TaskScheduler.UnobservedTaskException += (_, e) =>
            Report("TaskScheduler", e.Exception);
    }

    /// <summary>挂 Avalonia UI 线程钩子——时机在 OnFrameworkInitializationCompleted（平台
    /// 已初始化，Dispatcher 已带真实 impl），早于此同样会固化 NullDispatcherImpl。</summary>
    public static void AttachAvaloniaDispatcher()
    {
        global::Avalonia.Threading.Dispatcher.UIThread.UnhandledException += (_, e) =>
        {
            Report("Dispatcher", e.Exception);
            e.Handled = true;
        };
    }

    public static void Report(string source, Exception? ex)
    {
        string body = ex is null ? "(no exception object)" : ex.ToString();
        Write($"[{DateTime.Now:yyyy-MM-dd HH:mm:ss.fff}] FATAL {source}\n{body}\n");
        WriteEventLog(source + ": " + (ex?.GetType().Name ?? "null") + ": " + (ex?.Message ?? body), EventLogErrorType);
        TransferToUi($"FATAL {source}: {ex?.GetType().Name ?? "null"}: {ex?.Message ?? body}");
    }

    /// <summary>
    /// 钩子异常转写日志页（全局兜底此前只落文件/事件日志，用户以为操作成功）。三层防线：
    /// ①UI 源同步转写 + catch（不经 Post）②非 UI 源 Post 的 lambda 自身包 catch，catch 内
    /// 只走文件通道 ③进程级深度计数 + 时间窗上限，超限只走文件通道。本方法自身永不抛。
    /// </summary>
    private static void TransferToUi(string line)
    {
        try
        {
            Action<string>? sink = _uiSink;
            if (sink is null)
            {
                // 日志页尚未可用（装配前窗口期）：只落文件属预期，不是漏修。
                // 亦在此早退以免平台初始化前触碰 Dispatcher.UIThread 固化 NullDispatcherImpl。
                Note("ui-transfer skipped: log page not ready (sink unregistered); file channel only");
                return;
            }

            if (!TryEnterTransferGate())
            {
                Note("ui-transfer throttled (reentrancy/storm gate); file channel only: " + line);
                return;
            }

            bool handedOff = false;
            try
            {
                if (global::Avalonia.Threading.Dispatcher.UIThread.CheckAccess())
                {
                    try
                    {
                        sink(line);
                    }
                    catch (Exception error)
                    {
                        Note("ui-sink failed (ui source): " + error.Message);
                    }
                }
                else
                {
                    global::Avalonia.Threading.Dispatcher.UIThread.Post(() =>
                    {
                        try
                        {
                            sink(line);
                        }
                        catch (Exception error)
                        {
                            // 只走文件通道：再调 UI 对象会二次触发钩子形成重入
                            Note("ui-sink failed (posted): " + error.Message);
                        }
                        finally
                        {
                            Interlocked.Decrement(ref _transferDepth);
                        }
                    });
                    handedOff = true;   // 深度槽由 lambda 释放（跨线程在途）
                }
            }
            catch (Exception error)
            {
                Note("ui-transfer dispatch failed: " + error.Message);
            }
            finally
            {
                if (!handedOff)
                {
                    Interlocked.Decrement(ref _transferDepth);
                }
            }
        }
        catch
        {
            // 转写自身失败不得逃出钩子（Report 永不抛纪律）
        }
    }

    /// <summary>③节流闸：时间窗内次数上限 + 在途深度上限。窗口滚动时重置深度，
    /// 使关停期被框架 Abort 的 Post 留下的槽位自愈，不永久卡死转写。</summary>
    private static bool TryEnterTransferGate()
    {
        long now = Environment.TickCount64;
        long start = Volatile.Read(ref _transferWindowStartMs);
        if (start == 0 || now - start >= TransferWindowMs)
        {
            Interlocked.Exchange(ref _transferWindowStartMs, now);
            Interlocked.Exchange(ref _transferWindowCount, 0);
            Interlocked.Exchange(ref _transferDepth, 0);
        }

        if (Interlocked.Increment(ref _transferWindowCount) > MaxTransfersPerWindow)
        {
            return false;
        }

        if (Interlocked.Increment(ref _transferDepth) > MaxTransferDepth)
        {
            Interlocked.Decrement(ref _transferDepth);
            return false;
        }

        return true;
    }

    public static void Info(string message)
    {
        Write($"[{DateTime.Now:yyyy-MM-dd HH:mm:ss.fff}] INFO  {message}\n");
        WriteEventLog(message, EventLogInfoType);
    }

    private static void Write(string line)
    {
        try
        {
            lock (Gate)
            {
                Directory.CreateDirectory(LogDir);
                File.AppendAllText(Path.Combine(LogDir, LogFileName), line, Encoding.UTF8);
            }
        }
        catch
        {
            // 文件通道自身失败（磁盘/权限）时静默：事件日志通道仍会尝试
        }
    }

    /// <summary>事件日志通道：RegisterEventSourceW 对未注册 source 回落到 Application log，
    /// 无需管理员预建 source；封送失败或服务不可用则放弃（双通道里的尽力而为臂）。</summary>
    private static void WriteEventLog(string message, ushort type)
    {
        try
        {
            IntPtr handle = RegisterEventSourceW(null, "ClashBarX.Avalonia");
            if (handle == IntPtr.Zero)
            {
                return;
            }

            try
            {
                _ = ReportEventW(handle, type, 0, 9001, IntPtr.Zero, 1, 0, new[] { message }, IntPtr.Zero);
            }
            finally
            {
                _ = DeregisterEventSource(handle);
            }
        }
        catch
        {
            // 事件日志是第二通道，失败不影响文件通道
        }
    }

    [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "RegisterEventSourceW")]
    private static extern IntPtr RegisterEventSourceW(string? lpUNCServerName, string lpSourceName);

    [DllImport("advapi32.dll", SetLastError = true, EntryPoint = "DeregisterEventSource")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool DeregisterEventSource(IntPtr hEventLog);

    [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "ReportEventW")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool ReportEventW(
        IntPtr hEventLog, ushort wType, ushort wCategory, uint dwEventID, IntPtr lpUserSid,
        ushort wNumStrings, uint dwDataSize, string[] lpStrings, IntPtr lpRawData);
}
