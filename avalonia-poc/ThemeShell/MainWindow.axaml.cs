using System.Diagnostics;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Interactivity;
using Avalonia.Threading;
using Avalonia.VisualTree;

namespace ThemeShell;

public partial class MainWindow : Window
{
    public MainWindow()
    {
        InitializeComponent();
        DemoComboBox.DropDownOpened += (_, _) => WriteThemeProbe("dropdown-opened");
        DemoComboBox.DropDownClosed += (_, _) => File.AppendAllText(
            Path.Combine(Path.GetTempPath(), "themeshell-theme.log"),
            $"[{DateTime.Now:HH:mm:ss.fff}] dropdown-closed\n");
        DemoComboBox.SelectionChanged += (_, _) =>
            File.AppendAllText(
                Path.Combine(Path.GetTempPath(), "themeshell-theme.log"),
                $"[{DateTime.Now:HH:mm:ss.fff}] selected={DemoComboBox.SelectedItem}\n");
    }

    /// <summary>程序化开下拉（绕开 UIA 映射疑点，走真实应用代码路径）。</summary>
    private void OnOpenDropdown(object? sender, RoutedEventArgs e) =>
        DemoComboBox.IsDropDownOpen = true;

    /// <summary>程序化选「区域四：新加坡」。</summary>
    private void OnSelectItem(object? sender, RoutedEventArgs e) =>
        DemoComboBox.SelectedIndex = 7;

    /// <summary>全链路验证：开下拉→读模板内 Popup 实况→选行→再读。</summary>
    private async void OnFullVerify(object? sender, RoutedEventArgs e)
    {
        string path = Path.Combine(Path.GetTempPath(), "themeshell-theme.log");
        DemoComboBox.IsDropDownOpen = true;
        await Task.Delay(300);
        string openState = DescribePopup();
        File.AppendAllText(path, $"[{DateTime.Now:HH:mm:ss.fff}] full-verify open: IsDropDownOpen={DemoComboBox.IsDropDownOpen} {openState}\n");
        DemoComboBox.SelectedIndex = 3;
        await Task.Delay(200);
        string closedState = DescribePopup();
        File.AppendAllText(path,
            $"[{DateTime.Now:HH:mm:ss.fff}] full-verify select: selected={((DemoComboBox.SelectedItem as ComboBoxItem)?.Content ?? "?")} {closedState}\n");
    }

    private string DescribePopup()
    {
        var popup = DemoComboBox.GetVisualDescendants().OfType<Avalonia.Controls.Primitives.Popup>().FirstOrDefault();
        if (popup is null)
        {
            return "popup=(未在视觉树找到)";
        }

        var items = popup.GetVisualDescendants().OfType<ComboBoxItem>().ToList();
        var scroll = popup.GetVisualDescendants().OfType<ScrollViewer>().FirstOrDefault();
        return $"popup.IsOpen={popup.IsOpen} 下拉项可见数={items.Count} "
            + $"scrollViewer={(scroll is null ? "无" : "有(Extent=" + scroll.Extent.Height.ToString("0") + ")")}";
    }

    protected override void OnOpened(EventArgs e)
    {
        base.OnOpened(e);

        WriteThemeProbe("opened");

        // 判据⑤冷启动标记：Render 优先级投递，执行时≈首帧已呈现
        Dispatcher.UIThread.Post(async () =>
        {
            double ms = Stopwatch.GetElapsedTime(Program.EntryTimestamp).TotalMilliseconds;
            string line = $"process-entry→first-frame {ms:F1}ms "
                + $"AOT={!System.Runtime.CompilerServices.RuntimeFeature.IsDynamicCodeSupported}";
            string path = Path.Combine(Path.GetTempPath(), "themeshell-perf.txt");
            await File.AppendAllTextAsync(path, line + "\n");
        }, DispatcherPriority.Render);
    }

    private void OnToggleTheme(object? sender, RoutedEventArgs e)
    {
        var current = Application.Current?.ActualThemeVariant ?? Avalonia.Styling.ThemeVariant.Dark;
        Application.Current!.RequestedThemeVariant = current == Avalonia.Styling.ThemeVariant.Dark
            ? Avalonia.Styling.ThemeVariant.Light
            : Avalonia.Styling.ThemeVariant.Dark;
        WriteThemeProbe("toggled→" + Application.Current.ActualThemeVariant);
    }

    /// <summary>判据④程序化取证：读控件实际渲染色落盘（截图不可用时的主题切换证据）。</summary>
    private void WriteThemeProbe(string tag)
    {
        string windowColor = (Background as Avalonia.Media.ISolidColorBrush)?.Color.ToString() ?? "?";
        string boxColor = (DemoTextBox.Background as Avalonia.Media.ISolidColorBrush)?.Color.ToString() ?? "?";
        string comboColor = (DemoComboBox.Background as Avalonia.Media.ISolidColorBrush)?.Color.ToString() ?? "?";
        string line = $"[{DateTime.Now:HH:mm:ss.fff}] {tag}: variant={Application.Current?.ActualThemeVariant} "
            + $"window={windowColor} textbox={boxColor} combobox={comboColor}";
        string path = Path.Combine(Path.GetTempPath(), "themeshell-theme.log");
        File.AppendAllText(path, line + "\n");
    }
}
