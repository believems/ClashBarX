using Microsoft.Win32;

namespace ClashBarX.Avalonia.Interop;

/// <summary>
/// HKCU Run 自启（源：WPF 版 LaunchAtLoginService 平移——批2 壳能力升格）。
/// 与 WPF 版同键路径但值名带 .Avalonia 后缀，双轨并存期互不抢自启项；
/// 自启命令携带 --minimized（开机启动只进托盘不弹主窗）；SetEnabled 写后复核
/// （源：WPF 版 Apply 的失败回滚语义由设置页 LaunchAtLoginFailed 行内提示承接）。
/// </summary>
internal static class AutostartService
{
    private const string RunKeyPath = @"Software\Microsoft\Windows\CurrentVersion\Run";
    private const string ValueName = "ClashBarX.Avalonia";
    private const string SelfTestValueName = "ClashBarX.Avalonia.SelfTest";

    /// <summary>自启命令的静默启动参数（开机进托盘不弹窗）。</summary>
    public const string MinimizedArgument = "--minimized";

    /// <summary>键名（测试与诊断用）。</summary>
    public static string RegistryLocation => $@"HKEY_CURRENT_USER\{RunKeyPath}\{ValueName}";

    public static bool IsEnabled(string? valueName = null)
    {
        using RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: false);
        return key?.GetValue(valueName ?? ValueName) is string value && value.Length > 0;
    }

    /// <summary>写入/移除自启项（引号包裹防路径含空格；带 --minimized 静默进托盘）。
    /// valueName/launchArguments 为 C 类注入点（测试随机值名隔离）：null 回落正式默认，
    /// launchArguments 显式 "" 表示「无参数」只写引号路径（?? 即 is null 判据，不得用 IsNullOrEmpty）。</summary>
    public static void SetEnabled(bool enabled, string exePath, string? valueName = null, string? launchArguments = null)
    {
        string name = valueName ?? ValueName;
        string arguments = launchArguments ?? MinimizedArgument;
        using RegistryKey key = Registry.CurrentUser.CreateSubKey(RunKeyPath);
        if (enabled)
        {
            key.SetValue(name, arguments.Length > 0 ? $"\"{exePath}\" {arguments}" : $"\"{exePath}\"", RegistryValueKind.String);
        }
        else if (key.GetValue(name) is not null)
        {
            key.DeleteValue(name);
        }
    }

    /// <summary>开关并复核（源：WPF 版 Apply——写后未生效抛错供调用方回滚反馈）。</summary>
    public static void Apply(bool enabled, string exePath, string? valueName = null, string? launchArguments = null)
    {
        SetEnabled(enabled, exePath, valueName, launchArguments);
        if (IsEnabled(valueName) != enabled)
        {
            throw new InvalidOperationException(enabled ? "自启写入后未生效" : "自启移除后仍未清除");
        }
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
