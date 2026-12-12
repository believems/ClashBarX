using Microsoft.Win32;

namespace ClashBarX.Avalonia.Interop;

/// <summary>
/// HKCU Run 自启（与 WPF 版 LaunchAtLoginService 同键路径；值名带 .Avalonia 后缀，
/// 双轨并存期与 WPF 版互不抢自启项）。壳阶段不自动启用，仅提供能力 + 自检值名
/// 写读删（瞬时、无残留）。
/// </summary>
internal static class AutostartService
{
    private const string RunKeyPath = @"Software\Microsoft\Windows\CurrentVersion\Run";
    private const string ValueName = "ClashBarX.Avalonia";
    private const string SelfTestValueName = "ClashBarX.Avalonia.SelfTest";

    public static bool IsEnabled()
    {
        using RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: false);
        return key?.GetValue(ValueName) is string;
    }

    public static void Enable()
    {
        string exePath = Environment.ProcessPath ?? string.Empty;
        using RegistryKey key = Registry.CurrentUser.CreateSubKey(RunKeyPath, writable: true);
        key.SetValue(ValueName, exePath, RegistryValueKind.String);
    }

    public static void Disable()
    {
        using RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: true);
        key?.DeleteValue(ValueName, throwOnMissingValue: false);
    }

    /// <summary>自检值名写→读→删（不动正式值名，测试值无残留）。</summary>
    public static (bool ok, string detail) RunSelfTest()
    {
        try
        {
            string exePath = Environment.ProcessPath ?? string.Empty;

            using (RegistryKey key = Registry.CurrentUser.CreateSubKey(RunKeyPath, writable: true))
            {
                key.SetValue(SelfTestValueName, exePath, RegistryValueKind.String);
            }

            string? readBack;
            using (RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: false))
            {
                readBack = key?.GetValue(SelfTestValueName) as string;
            }

            using (RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: true))
            {
                key?.DeleteValue(SelfTestValueName, throwOnMissingValue: false);
            }

            string? afterDelete;
            using (RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: false))
            {
                afterDelete = key?.GetValue(SelfTestValueName) as string;
            }

            bool pass = readBack == exePath && afterDelete is null;
            return (pass, $"自启自检{(pass ? "通过" : "失败")}：写 Run\\{SelfTestValueName} ok / 读回一致 / 删除后值为 null（无残留）");
        }
        catch (Exception ex)
        {
            using (RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: true))
            {
                key?.DeleteValue(SelfTestValueName, throwOnMissingValue: false);
            }

            return (false, $"自启自检异常: {ex.GetType().Name}: {ex.Message}");
        }
    }
}
