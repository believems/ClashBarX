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
            int exit = BuildAvaloniaApp().StartWithClassicDesktopLifetime(args);
            if (exit != 0)
            {
                return exit;
            }
        }
        catch (Exception ex)
        {
            FatalLog.Report("Main", ex);
            return 1;
        }

        // 取证运行以非 0 退出码报告失败面（VisualDumpRunner 设置）；正常路径恒 0
        return Environment.ExitCode;
    }

    public static AppBuilder BuildAvaloniaApp()
    {
        AppBuilder builder = AppBuilder.Configure<App>()
            .UsePlatformDetect()
            .LogToTrace();
        // 取证实例固定软件渲染：锁屏会话显卡上下文可用性无实证，CPU 渲染不依赖显卡
        // （VISUAL_ALIGN_PLAN §4.1；几何与颜色与真机一致）
        if (Services.ForensicMode.IsVisualDump)
        {
            builder = builder.With(new global::Avalonia.Win32PlatformOptions
            {
                RenderingMode = new[] { global::Avalonia.Win32RenderingMode.Software },
            });
        }

        return builder;
    }
}
