using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Markup.Xaml;
using Avalonia.Threading;
using ClashBarX.Avalonia.Interop;

namespace ClashBarX.Avalonia;

public partial class App : Application
{
    private TrayIconNative? _tray;
    private TrayMenuController? _trayMenu;

    public override void Initialize()
    {
        AvaloniaXamlLoader.Load(this);
    }

    public override void OnFrameworkInitializationCompleted()
    {
        FatalLog.AttachAvaloniaDispatcher();

        if (ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop)
        {
            // 主窗默认显示（壳阶段冷启动外测口径需要可见主窗）；关窗走隐藏常驻语义
            var mainWindow = new MainWindow();
            desktop.MainWindow = mainWindow;
            desktop.ShutdownRequested += OnShutdownRequested;

            // 托盘装配延后到首帧之后（不挡冷启动口径）
            Dispatcher.UIThread.Post(() => SetupTray(mainWindow), DispatcherPriority.Background);
        }

        base.OnFrameworkInitializationCompleted();
    }

    private void SetupTray(MainWindow mainWindow)
    {
        try
        {
            _tray = new TrayIconNative();
            string icoPath = Path.Combine(AppContext.BaseDirectory, "Assets", "tray.ico");
            bool ok = _tray.Initialize(icoPath, "ClashBarX（Avalonia）");
            FatalLog.Info($"托盘初始化 {(ok ? "ok" : "FAIL")} path={icoPath}");

            if (ok)
            {
                _trayMenu = new TrayMenuController(
                    showMainWindow: mainWindow.ShowAndActivate,
                    runSelfTest: RunSelfTest,
                    exitApp: () => Dispatcher.UIThread.Post(mainWindow.RequestExit, DispatcherPriority.Normal));
                _tray.LeftClick += mainWindow.ShowAndActivate;
                _tray.ShowRequested += mainWindow.ShowAndActivate;
                _tray.RightClick += (x, y) => _trayMenu.ShowAt(x, y);
            }
        }
        catch (Exception ex)
        {
            FatalLog.Report("SetupTray", ex);
        }
    }

    /// <summary>诊断自检（托盘菜单入口）：Win32 四件套中系统代理/自启两条链的隔离路径验证。</summary>
    private void RunSelfTest()
    {
        var proxy = SystemProxyNative.RunSelfTest();
        var autostart = AutostartService.RunSelfTest();
        FatalLog.Info(proxy.detail);
        FatalLog.Info(autostart.detail);
        _tray?.ShowBalloon(
            "ClashBarX 诊断自检",
            $"系统代理 {(proxy.ok ? "通过" : "失败")}；自启 {(autostart.ok ? "通过" : "失败")}（详见 shell-fatal.log）");
    }

    private void OnShutdownRequested(object? sender, ShutdownRequestedEventArgs e)
    {
        try
        {
            _tray?.Dispose();
            _tray = null;
        }
        catch (Exception ex)
        {
            FatalLog.Report("Shutdown", ex);
        }
    }
}
