using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Markup.Xaml;
using Avalonia.Threading;
using ClashBarX.Avalonia.Interop;

namespace ClashBarX.Avalonia;

public partial class App : Application
{
    private AppHost? _host;

    public override void Initialize()
    {
        AvaloniaXamlLoader.Load(this);
    }

    public override void OnFrameworkInitializationCompleted()
    {
        FatalLog.AttachAvaloniaDispatcher();

        if (ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop)
        {
            // 主窗默认显示（壳阶段冷启动外测口径需要可见主窗）；静默启动开关在 AppHost 内判定
            var mainWindow = new MainWindow();
            desktop.MainWindow = mainWindow;
            desktop.ShutdownRequested += OnShutdownRequested;

            // 装配根：全部服务链与两页 VM（AppHost 内部判定主窗显隐——静默开关/ --minimized）
            _host = new AppHost(mainWindow);
            _host.Initialize();

            // 托盘装配延后到首帧之后（不挡冷启动口径）
            Dispatcher.UIThread.Post(() => _host.SetupTray(), DispatcherPriority.Background);
        }

        base.OnFrameworkInitializationCompleted();
    }

    private void OnShutdownRequested(object? sender, ShutdownRequestedEventArgs e)
    {
        try
        {
            _host?.Dispose();
            _host = null;
        }
        catch (Exception ex)
        {
            FatalLog.Report("Shutdown", ex);
        }
    }
}
