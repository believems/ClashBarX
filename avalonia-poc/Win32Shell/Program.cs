using Avalonia;
using System;

namespace Win32Shell;

internal static class Program
{
    internal const string MutexName = @"Global\ClashBarX.AvaloniaPoc.Mutex";
    internal static Mutex? SingleInstanceMutex;

    [STAThread]
    public static int Main(string[] args)
    {
        SingleInstanceMutex = new Mutex(initiallyOwned: true, MutexName, out bool createdNew);
        if (!createdNew)
        {
            // 判据③防双开：第二实例必须立即退出且带可识别退出码
            File.WriteAllText(MutexResultPath, "SECOND_INSTANCE_BLOCKED");
            return 2;
        }

        BuildAvaloniaApp().StartWithClassicDesktopLifetime(args);
        SingleInstanceMutex.Dispose();
        return 0;
    }

    internal static string MutexResultPath =>
        Path.Combine(Path.GetTempPath(), "win32shell-mutex-result.txt");

    public static AppBuilder BuildAvaloniaApp()
        => AppBuilder.Configure<App>()
            .UsePlatformDetect()
            .LogToTrace();
}
