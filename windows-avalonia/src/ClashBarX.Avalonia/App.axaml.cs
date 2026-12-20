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
            // IL4G7G：不在此处给 desktop.MainWindow 赋值——lifetime 启动（StartCore 进主循环前）
            // 会无条件 MainWindow?.Show()，提前赋值即架空静默判定；显式形态改由 AppHost 判定
            // 通过后再挂 lifetime＋Show，静默形态零闪现。
            var mainWindow = new MainWindow();
            // 托盘常驻语义钉死：关窗恒被 MainWindow 拦成 hide、退出只走显式链（托盘退出/CLI
            // --exit→TryShutdown）；OnExplicitShutdown 同时堵静默形态主窗未 Opened 时
            // _windows 清零误触 OnLastWindowClose 退出（IL4G7G 延后赋值的衍生面）
            desktop.ShutdownMode = ShutdownMode.OnExplicitShutdown;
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
