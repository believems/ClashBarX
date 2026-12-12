using System.Diagnostics;
using System.Text;
using Avalonia.Controls;
using Avalonia.Interactivity;

namespace Win32Shell;

public partial class MainWindow : Window
{
    private readonly StringBuilder _log = new();

    public MainWindow()
    {
        InitializeComponent();
        Log($"启动完成；互斥体 {Program.MutexName} 由本实例持有。AOT={IsAot()}");
    }

    private static bool IsAot() =>
        !System.Runtime.CompilerServices.RuntimeFeature.IsDynamicCodeSupported;

    private void Log(string line)
    {
        _log.AppendLine($"[{DateTime.Now:HH:mm:ss.fff}] {line}");
        LogBox.Text = _log.ToString();
        LogBox.CaretIndex = LogBox.Text.Length;
    }

    private async void OnTrayTest(object? sender, RoutedEventArgs e)
    {
        Log("托盘探针开始（建图标→气泡→驻留 5s→撤图标）……");
        string icoPath = Path.Combine(AppContext.BaseDirectory, "Assets", "tray.ico");
        var (ok, detail) = await TrayIconNative.ShowAndRemoveAsync(icoPath, 5000);
        Log($"托盘[{(ok ? "PASS" : "FAIL")}] {detail}");
    }

    private void OnProxyTest(object? sender, RoutedEventArgs e)
    {
        var (ok, detail) = SystemProxyProbe.Run();
        Log($"系统代理[{(ok ? "PASS" : "FAIL")}] {detail}");
    }

    private void OnAutostartTest(object? sender, RoutedEventArgs e)
    {
        var (ok, detail) = AutostartProbe.Run();
        Log($"自启[{(ok ? "PASS" : "FAIL")}] {detail}");
    }

    private async void OnMutexTest(object? sender, RoutedEventArgs e)
    {
        try
        {
            File.Delete(Program.MutexResultPath);
            string exe = Environment.ProcessPath ?? string.Empty;
            using var process = Process.Start(new ProcessStartInfo(exe) { UseShellExecute = true });
            if (process is null)
            {
                Log("互斥体[FAIL] 第二实例未拉起");
                return;
            }

            using var cts = new CancellationTokenSource(TimeSpan.FromSeconds(15));
            while (!process.HasExited && !cts.IsCancellationRequested)
            {
                await Task.Delay(100);
            }

            string result = File.Exists(Program.MutexResultPath)
                ? await File.ReadAllTextAsync(Program.MutexResultPath)
                : "(无结果文件)";
            Log($"互斥体[{(process.HasExited && process.ExitCode == 2 && result == "SECOND_INSTANCE_BLOCKED" ? "PASS" : "FAIL")}] "
                + $"第二实例退出码={process.ExitCode} 结果={result}");
        }
        catch (Exception ex)
        {
            Log($"互斥体[FAIL] {ex.GetType().Name}: {ex.Message}");
        }
    }
}
