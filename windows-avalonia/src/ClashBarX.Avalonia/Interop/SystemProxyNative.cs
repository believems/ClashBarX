using System.Runtime.InteropServices;
using Microsoft.Win32;

namespace ClashBarX.Avalonia.Interop;

/// <summary>
/// 系统代理：wininet InternetSetOption + HKCU Internet Settings 三值写入
/// （WPF 版 WindowsSystemProxyController 的 P/Invoke 与键路径逐字同源，POC SystemProxyProbe
/// 直搬为正式 API + 隔离键自检双形态）。壳阶段不自动调用真实键路径，仅提供能力；
/// 自检走隔离子键，广播对真实系统为 no-op（未改真实键值，广播仅触发重读），
/// 与运行中的 WPF 实例零冲突。
/// </summary>
internal static partial class SystemProxyNative
{
    private const int InternetOptionSettingsChanged = 39;
    private const int InternetOptionRefresh = 37;

    private const string SettingsKeyPath = @"Software\Microsoft\Windows\CurrentVersion\Internet Settings";
    private const string IsolatedKeyPath = @"Software\ClashBarX.Avalonia.SelfTest\InternetSettings";

    public static void SetProxy(string server, string bypass)
    {
        using RegistryKey key = Registry.CurrentUser.CreateSubKey(SettingsKeyPath, writable: true);
        key.SetValue("ProxyServer", server, RegistryValueKind.String);
        key.SetValue("ProxyOverride", bypass, RegistryValueKind.String);
        key.SetValue("ProxyEnable", 1, RegistryValueKind.DWord);
        BroadcastSettingsChanged();
    }

    public static void ClearProxy()
    {
        using RegistryKey key = Registry.CurrentUser.CreateSubKey(SettingsKeyPath, writable: true);
        key.SetValue("ProxyEnable", 0, RegistryValueKind.DWord);
        BroadcastSettingsChanged();
    }

    /// <summary>隔离键路径自检（写三值 + 广播 + 读回 + 翻开关 + 清理，不动真实系统状态）。</summary>
    public static (bool ok, string detail) RunSelfTest()
    {
        try
        {
            Registry.CurrentUser.DeleteSubKeyTree(IsolatedKeyPath, throwOnMissingSubKey: false);

            using (RegistryKey key = Registry.CurrentUser.CreateSubKey(IsolatedKeyPath, writable: true))
            {
                key.SetValue("ProxyServer", "127.0.0.1:18080", RegistryValueKind.String);
                key.SetValue("ProxyOverride", "localhost;127.*;192.168.*", RegistryValueKind.String);
                key.SetValue("ProxyEnable", 1, RegistryValueKind.DWord);
            }

            _ = InternetSetOption(IntPtr.Zero, InternetOptionSettingsChanged, IntPtr.Zero, 0);
            _ = InternetSetOption(IntPtr.Zero, InternetOptionRefresh, IntPtr.Zero, 0);

            bool enableRead;
            string serverRead;
            using (RegistryKey? key = Registry.CurrentUser.OpenSubKey(IsolatedKeyPath))
            {
                enableRead = key?.GetValue("ProxyEnable") is int value && value != 0;
                serverRead = key?.GetValue("ProxyServer") as string ?? string.Empty;
            }

            using (RegistryKey key = Registry.CurrentUser.CreateSubKey(IsolatedKeyPath, writable: true))
            {
                key.SetValue("ProxyEnable", 0, RegistryValueKind.DWord);
            }

            bool disableRead;
            using (RegistryKey? key = Registry.CurrentUser.OpenSubKey(IsolatedKeyPath))
            {
                disableRead = key?.GetValue("ProxyEnable") is int value && value != 0;
            }

            Registry.CurrentUser.DeleteSubKeyTree(IsolatedKeyPath, throwOnMissingSubKey: false);

            bool pass = enableRead && serverRead == "127.0.0.1:18080" && !disableRead;
            return (pass,
                $"系统代理自检{(pass ? "通过" : "失败")}：写三值+InternetSetOption(39/37)广播 ok / 读回 ProxyServer={serverRead} ProxyEnable=1→0 / 隔离键已清");
        }
        catch (Exception ex)
        {
            Registry.CurrentUser.DeleteSubKeyTree(IsolatedKeyPath, throwOnMissingSubKey: false);
            return (false, $"系统代理自检异常: {ex.GetType().Name}: {ex.Message}");
        }
    }

    private static void BroadcastSettingsChanged()
    {
        _ = InternetSetOption(IntPtr.Zero, InternetOptionSettingsChanged, IntPtr.Zero, 0);
        _ = InternetSetOption(IntPtr.Zero, InternetOptionRefresh, IntPtr.Zero, 0);
    }

    // 与 WPF 版 WindowsSystemProxyController 逐字同源的 P/Invoke 声明
    [LibraryImport("wininet.dll", SetLastError = true, EntryPoint = "InternetSetOptionW")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool InternetSetOption(IntPtr hInternet, int dwOption, IntPtr lpBuffer, int dwBufferLength);
}
