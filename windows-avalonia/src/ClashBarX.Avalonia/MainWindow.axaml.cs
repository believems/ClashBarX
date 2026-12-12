using System.Diagnostics;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Interactivity;
using Avalonia.Threading;
using Avalonia.VisualTree;
using ClashBarX.Avalonia.Interop;
// 根命名空间 ClashBarX.Avalonia 与框架 Avalonia 撞名：命名空间内相对限定
// “Avalonia.Xxx”会被解析到 ClashBarX.Avalonia.Xxx，故以别名/全局限定引用框架类型
using ThemeVariant = global::Avalonia.Styling.ThemeVariant;

namespace ClashBarX.Avalonia;

public partial class MainWindow : Window
{
    private bool _allowExit;

    public MainWindow()
    {
        InitializeComponent();
        DemoComboBox.DropDownOpened += (_, _) => WriteThemeProbe("dropdown-opened");
        DemoComboBox.DropDownClosed += (_, _) => WriteThemeProbe("dropdown-closed");
    }

    /// <summary>托盘左键/第二实例唤窗出口。</summary>
    public void ShowAndActivate()
    {
        Show();
        if (WindowState == WindowState.Minimized)
        {
            WindowState = WindowState.Normal;
        }

        Activate();
        WriteThemeProbe("show-and-activate");
    }

    /// <summary>托盘菜单「退出」：放行 Closing 后走 Shutdown（关窗=隐藏常驻语义的例外路径）。</summary>
    public void RequestExit()
    {
        _allowExit = true;
        if (Application.Current?.ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop)
        {
            desktop.Shutdown();
        }
    }

    protected override void OnClosing(WindowClosingEventArgs e)
    {
        // 关窗＝隐藏到托盘（对齐 WPF 版常驻语义），托盘菜单「退出」或 ShutdownRequested 才真正退出
        if (!_allowExit)
        {
            e.Cancel = true;
            Hide();
            WriteThemeProbe("hide-to-tray");
        }

        base.OnClosing(e);
    }

    protected override void OnOpened(EventArgs e)
    {
        base.OnOpened(e);
        WriteThemeProbe("opened");

        // 冷启动辅助标记（外测口径 spawn→主窗可见为准，此行仅供对照）：Render 优先级投递，
        // 执行时≈首帧已呈现
        Dispatcher.UIThread.Post(() =>
        {
            double ms = Stopwatch.GetElapsedTime(Program.EntryTimestamp).TotalMilliseconds;
            FatalLog.Info($"process-entry→first-frame {ms:F1}ms "
                + $"AOT={!System.Runtime.CompilerServices.RuntimeFeature.IsDynamicCodeSupported}");
        }, DispatcherPriority.Render);
    }

    private void OnToggleTheme(object? sender, RoutedEventArgs e)
    {
        var current = Application.Current?.ActualThemeVariant ?? ThemeVariant.Dark;
        Application.Current!.RequestedThemeVariant = current == ThemeVariant.Dark
            ? ThemeVariant.Light
            : ThemeVariant.Dark;
        WriteThemeProbe("toggled→" + Application.Current.ActualThemeVariant);
    }

    /// <summary>程序化开下拉（真实应用代码路径，绕开 UIA 映射疑点）。</summary>
    private void OnOpenDropdown(object? sender, RoutedEventArgs e) =>
        DemoComboBox.IsDropDownOpen = true;

    /// <summary>程序化选「区域四：新加坡」。</summary>
    private void OnSelectItem(object? sender, RoutedEventArgs e) =>
        DemoComboBox.SelectedIndex = 7;

    private void OnSampleButtonClick(object? sender, RoutedEventArgs e) =>
        WriteThemeProbe("button-clicked");

    /// <summary>顶栏诊断自检：托盘菜单同名入口的 UIA 可达等价（Avalonia MenuItem peer
    /// 不实现 InvokeProvider，程序化取证走 Button；两入口跑同一套链路）。</summary>
    private void OnSelfTest(object? sender, RoutedEventArgs e)
    {
        (bool proxyOk, string proxyDetail) = SystemProxyNative.RunSelfTest();
        (bool autostartOk, string autostartDetail) = AutostartService.RunSelfTest();
        FatalLog.Info(proxyDetail);
        FatalLog.Info(autostartDetail);
        WriteThemeProbe($"self-test proxy={proxyOk} autostart={autostartOk}");
    }

    private void OnDemoTextBoxChanged(object? sender, TextChangedEventArgs e)
    {
        // TextPresenter TwoWay 回写链路的证据行（有输入才落日志，避免初始化噪声）
        if (sender is TextBox { Text: { Length: > 0 } text })
        {
            FatalLog.Info($"TextBox 回写 ok text={text}");
        }
    }

    /// <summary>程序化取证：读控件实际渲染色落日志（锁定会话截图不可用时的主题切换证据）。</summary>
    private void WriteThemeProbe(string tag)
    {
        try
        {
            string windowColor = (Background as global::Avalonia.Media.ISolidColorBrush)?.Color.ToString() ?? "?";
            string boxColor = (DemoTextBox.Background as global::Avalonia.Media.ISolidColorBrush)?.Color.ToString() ?? "?";
            string comboColor = (DemoComboBox.Background as global::Avalonia.Media.ISolidColorBrush)?.Color.ToString() ?? "?";
            FatalLog.Info($"{tag}: variant={Application.Current?.ActualThemeVariant} "
                + $"window={windowColor} textbox={boxColor} combobox={comboColor}");
        }
        catch
        {
            // 取证行失败不影响功能
        }
    }
}
