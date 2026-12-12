using System.IO;
using System.Windows;
using System.Windows.Controls;

namespace WpfShell;

public partial class MainWindow : Window
{
    public MainWindow()
    {
        InitializeComponent();

        // 冷启动内部标记（进程入口→内容首渲染，外测口径为主时的交叉校验）
        long entry = Program.EntryTimestamp;
        ContentRendered += (_, _) =>
        {
            double ms = System.Diagnostics.Stopwatch.GetElapsedTime(entry).TotalMilliseconds;
            File.AppendAllText(
                Path.Combine(Path.GetTempPath(), "wpfshell-perf.txt"),
                $"entry→ContentRendered {ms:F1}ms\n");
        };
    }

    private void OnOpen(object sender, RoutedEventArgs e) =>
        DemoComboBox.IsDropDownOpen = true;
}

internal static class Program
{
    internal static readonly long EntryTimestamp = System.Diagnostics.Stopwatch.GetTimestamp();
}
