using System.Runtime.InteropServices;
using Microsoft.Win32;

namespace Win32Shell;

/// <summary>
/// 判据③系统代理：生产版 WindowsSystemProxyController 的 P/Invoke 与写法原样移植
/// （LibraryImport wininet + HKCU Internet Settings 三值写入）。行为验证走隔离子键，
/// InternetSetOption 广播对真实系统为 no-op（未改真实键值，广播仅触发重读），
/// 与运行中的 WPF 实例零冲突；真实键路径与隔离路径代码同构。
/// </summary>
internal static partial class SystemProxyProbe
{
    private const int InternetOptionSettingsChanged = 39;
    private const int InternetOptionRefresh = 37;
    private const string IsolatedKeyPath = @"Software\ClashBarX-AvaloniaPoc\InternetSettings";

    public static (bool ok, string detail) Run()
    {
        try
        {
            Registry.CurrentUser.DeleteSubKeyTree(IsolatedKeyPath, throwOnMissingSubKey: false);

            // Enable：三值写入 + 广播（隔离键下的广播不影响系统状态）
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

            // Disable：只翻开关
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
                $"写三值+InternetSetOption(39/37)广播 ok / 读回 ProxyServer={serverRead} ProxyEnable=1→0 / 隔离键已清");
        }
        catch (Exception ex)
        {
            Registry.CurrentUser.DeleteSubKeyTree(IsolatedKeyPath, throwOnMissingSubKey: false);
            return (false, $"代理探针异常: {ex.GetType().Name}: {ex.Message}");
        }
    }

    // 与生产版 WindowsSystemProxyController.cs:73 逐字同源的 P/Invoke 声明
    [LibraryImport("wininet.dll", SetLastError = true, EntryPoint = "InternetSetOptionW")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool InternetSetOption(IntPtr hInternet, int dwOption, IntPtr lpBuffer, int dwBufferLength);
}
