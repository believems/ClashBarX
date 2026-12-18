using System.IO;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;

namespace ClashBarX.Avalonia.Interop;

/// <summary>
/// 防双开（Global\ 互斥体）+ 二次实例唤窗。第二实例发现互斥体已占时，通过系统级
/// 注册消息广播唤窗请求后立即退出（可识别退出码 2）；主实例的托盘消息窗 WndProc
/// 识别同一消息 ID 并唤起主窗（RegisterWindowMessage 双进程返回同 ID）。
/// </summary>
internal static class SingleInstanceGuard
{
    private const string MutexNameBase = @"Global\ClashBarX.Avalonia.Mutex";
    private const string ShowWindowMessageNameBase = "ClashBarX.Avalonia.ShowMainWindow";

    /// <summary>数据根被重定向时名称追加路径短哈希——取证实例与日常实例并存、互不唤窗；
    /// 未重定向时逐字不变（VISUAL_ALIGN_PLAN §4.1-1）。</summary>
    internal static string MutexName => AppendDataRootSuffix(MutexNameBase);

    internal static string ShowWindowMessageName => AppendDataRootSuffix(ShowWindowMessageNameBase);

    /// <summary>数据根后缀（CliChannels 新通道复用同形态，D5：防跨轨/跨数据根误触发；勿另写一套）。</summary>
    internal static string AppendDataRootSuffix(string baseName)
    {
        string? root = Environment.GetEnvironmentVariable(Persistence.ClashBarXPaths.DataRootEnvironmentVariable);
        return root is { Length: > 0 } ? baseName + "." + ShortPathHash(root) : baseName;
    }

    /// <summary>路径短哈希（SHA256 前 4 字节 hex；大小写与斜杠归一，同目录同后缀）。</summary>
    internal static string ShortPathHash(string path)
    {
        byte[] hash = SHA256.HashData(Encoding.UTF8.GetBytes(
            Path.GetFullPath(path).Replace('\\', '/').ToLowerInvariant()));
        return Convert.ToHexString(hash.AsSpan(0, 4)).ToLowerInvariant();
    }

    internal const int SecondInstanceExitCode = 2;

    private static Mutex? _mutex;
    private static uint _showWindowMessageId;

    public static bool TryAcquire()
    {
        _mutex = new Mutex(initiallyOwned: true, MutexName, out bool createdNew);
        if (!createdNew)
        {
            _mutex.Dispose();
            _mutex = null;
        }

        return createdNew;
    }

    /// <summary>系统级注册消息 ID（主实例 WndProc 识别唤窗请求用；惰性求值）。</summary>
    public static uint ShowWindowMessageId =>
        _showWindowMessageId != 0 ? _showWindowMessageId : _showWindowMessageId = RegisterWindowMessageW(ShowWindowMessageName);

    /// <summary>第二实例：广播唤窗请求（主实例不在也无害，广播被丢弃）。</summary>
    public static void NotifyFirstInstance()
    {
        uint msg = ShowWindowMessageId;
        if (msg != 0)
        {
            _ = PostMessageW(HWND_BROADCAST, msg, IntPtr.Zero, IntPtr.Zero);
        }
    }

    /// <summary>
    /// 拆除单实例锁（TUN 提权换位「先启新再退旧」用，源：WPF TUN 提权路径的互斥体 Dispose 时序；
    /// 只关句柄不 ReleaseMutex——进程退出由内核回收，期间他人按崩溃残留当首实例，语义正确）。
    /// </summary>
    public static void Release()
    {
        _mutex?.Dispose();
        _mutex = null;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "RegisterWindowMessageW")]
    private static extern uint RegisterWindowMessageW(string lpMessage);

    [DllImport("user32.dll", SetLastError = true, EntryPoint = "PostMessageW")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool PostMessageW(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);

    private static readonly IntPtr HWND_BROADCAST = new(0xFFFF);
}
