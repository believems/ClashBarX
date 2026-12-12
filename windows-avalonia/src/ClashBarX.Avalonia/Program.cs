using Avalonia;
using ClashBarX.Avalonia.Interop;

namespace ClashBarX.Avalonia;

internal static class Program
{
    /// <summary>冷启动外测口径的辅助标记（spawn→主窗可见由 measure-coldstart.ps1 外测，
    /// 此处进程入口→首帧供对照参考）。</summary>
    internal static readonly long EntryTimestamp = System.Diagnostics.Stopwatch.GetTimestamp();

    [STAThread]
    public static int Main(string[] args)
    {
        // 第一件事：全局异常钩子先于任何 UI 装配（AOT 未处理异常无对话框无栈）
        FatalLog.Attach();

        if (!SingleInstanceGuard.TryAcquire())
        {
            // 防双开：第二实例广播唤窗请求后带可识别退出码立即退出
            SingleInstanceGuard.NotifyFirstInstance();
            return SingleInstanceGuard.SecondInstanceExitCode;
        }

        try
        {
            BuildAvaloniaApp().StartWithClassicDesktopLifetime(args);
        }
        catch (Exception ex)
        {
            FatalLog.Report("Main", ex);
            return 1;
        }

        return 0;
    }

    public static AppBuilder BuildAvaloniaApp()
        => AppBuilder.Configure<App>()
            .UsePlatformDetect()
            .LogToTrace();
}
