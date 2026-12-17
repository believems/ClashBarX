using Microsoft.Win32;
using ClashBarX.Avalonia.Interop;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>HKCU Run 自启规格测试（源：WPF LaunchAtLoginServiceTests 4 例平移——C 类注入化后
/// 以随机值名 clashbarx-test-{GUID} 隔离，禁写正式 ClashBarX.Avalonia；每例 finally 清理无残留）。</summary>
public class AutostartServiceTests
{
    private const string RunKeyPath = @"Software\Microsoft\Windows\CurrentVersion\Run";
    private readonly string _valueName = $"clashbarx-test-{Guid.NewGuid():N}";

    private string? ReadValue()
    {
        using RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: false);
        return key?.GetValue(_valueName) as string;
    }

    private void Cleanup()
    {
        using RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: true);
        key?.DeleteValue(_valueName, throwOnMissingValue: false);
    }

    [Fact]
    public void 写入与移除()
    {
        string exePath = Environment.ProcessPath ?? "C:\\app.exe";
        try
        {
            Assert.False(AutostartService.IsEnabled(_valueName));

            AutostartService.Apply(true, exePath, _valueName);
            Assert.True(AutostartService.IsEnabled(_valueName));

            AutostartService.Apply(false, exePath, _valueName);
            Assert.False(AutostartService.IsEnabled(_valueName));
        }
        finally
        {
            Cleanup();
        }
    }

    [Fact]
    public void 路径含空格时引号包裹()
    {
        string exePath = "C:\\Program Files\\ClashBarX\\ClashBarX.exe";
        try
        {
            AutostartService.SetEnabled(true, exePath, _valueName);
            Assert.True(AutostartService.IsEnabled(_valueName));
            // 补强（稿 §4）：原例只断 IsEnabled 未读回断引号（弱）——读回精确串钉死引号包裹＋默认参数
            Assert.Equal("\"C:\\Program Files\\ClashBarX\\ClashBarX.exe\" --minimized", ReadValue());
        }
        finally
        {
            Cleanup();
        }
    }

    [Fact]
    public void 开启时命令携带静默启动参数()
    {
        // 自启命令带 --minimized：开机只进托盘不弹主窗（手动双击才开窗）
        try
        {
            AutostartService.SetEnabled(true, "D:\\Software\\ClashBarX\\ClashBarX.App.exe", _valueName);

            Assert.Equal("\"D:\\Software\\ClashBarX\\ClashBarX.App.exe\" --minimized", ReadValue());
        }
        finally
        {
            Cleanup();
        }
    }

    [Fact]
    public void 注入空参数时只写路径()
    {
        try
        {
            AutostartService.SetEnabled(true, "D:\\App\\ClashBarX.App.exe", _valueName, launchArguments: "");

            Assert.Equal("\"D:\\App\\ClashBarX.App.exe\"", ReadValue());
        }
        finally
        {
            Cleanup();
        }
    }
}
