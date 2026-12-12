using Avalonia;
using System;

namespace ThemeShell;

internal static class Program
{
    // 判据⑤冷启动标记：进程入口时间戳（早于 Main，首帧时差值写入 perf 文件）
    internal static readonly long EntryTimestamp = System.Diagnostics.Stopwatch.GetTimestamp();

    [STAThread]
    public static void Main(string[] args) => BuildAvaloniaApp()
        .StartWithClassicDesktopLifetime(args);

    public static AppBuilder BuildAvaloniaApp()
        => AppBuilder.Configure<App>()
            .UsePlatformDetect()
            .LogToTrace();
}
