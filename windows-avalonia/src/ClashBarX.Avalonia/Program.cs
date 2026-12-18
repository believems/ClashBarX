using Avalonia;
using ClashBarX.Avalonia.Interop;
using ClashBarX.Core.ProxyGuard;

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

        // 三个 CLI 动作都在单实例守卫之前处理（稿 §6.11：短命 CLI 进程会被守卫挡掉；
        // --exit/--proxy-guard 是「通知既有实例后即退」语义，先过守卫会把激活语义错安在
        // 卸载/守护触发头上——WPF OnStartup 同序）。不建窗/托盘/内核，避免抢 9090/7890。
        if (args.Contains(CliChannels.ExitArgument, StringComparer.OrdinalIgnoreCase))
        {
            CliChannels.TrySignal(CliChannels.ExitEventName);   // 无实例时静默（WPF TryNotifyExitToRunningInstance 语义）
            return 0;
        }

        if (args.Contains(CliChannels.CleanupProxyArgument, StringComparer.OrdinalIgnoreCase))
        {
            Services.SystemProxyCleanup.Run();
            return 0;
        }

        // --proxy-guard：已有实例 → 通知其立即探测后自身退出；首实例 → 随启动触发
        //（SetupProxyGuard 读同一参数传 probeImmediately: true，Core 零改动）
        if (args.Contains(ProxyGuardService.CliTriggerArgument, StringComparer.OrdinalIgnoreCase)
            && CliChannels.TrySignal(CliChannels.GuardTriggerEventName))
        {
            return 0;
        }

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
