using Microsoft.Win32;

namespace Win32Shell;

/// <summary>判据③注册表自启：HKCU Run 值写→读→删（与生产版 LaunchAtLoginService 同键路径）。</summary>
internal static class AutostartProbe
{
    private const string RunKeyPath = @"Software\Microsoft\Windows\CurrentVersion\Run";
    private const string ValueName = "ClashBarX.AvaloniaPoc";

    public static (bool ok, string detail) Run()
    {
        try
        {
            string exePath = Environment.ProcessPath ?? string.Empty;

            using (RegistryKey key = Registry.CurrentUser.CreateSubKey(RunKeyPath, writable: true))
            {
                key.SetValue(ValueName, exePath, RegistryValueKind.String);
            }

            string? readBack;
            using (RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: false))
            {
                readBack = key?.GetValue(ValueName) as string;
            }

            using (RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: true))
            {
                key?.DeleteValue(ValueName, throwOnMissingValue: false);
            }

            string? afterDelete;
            using (RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: false))
            {
                afterDelete = key?.GetValue(ValueName) as string;
            }

            bool pass = readBack == exePath && afterDelete is null;
            return (pass, $"写 Run\\{ValueName} ok / 读回一致 / 删除后值为 null（残留已清）");
        }
        catch (Exception ex)
        {
            using (RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: true))
            {
                key?.DeleteValue(ValueName, throwOnMissingValue: false);
            }

            return (false, $"自启探针异常: {ex.GetType().Name}: {ex.Message}");
        }
    }
}
