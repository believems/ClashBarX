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
