using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;

namespace Win32Shell;

/// <summary>
/// 判据③托盘：裸 Win32 Shell_NotifyIcon P/Invoke（NativeAOT 最稳路径——[UnmanagedCallersOnly]
/// 函数指针回调 + DllImport 结构体封送，全程无反射）。对齐生产版 H.NotifyIcon 的行为面：
/// 建图标（NIM_ADD）→ 气泡通知 → 驻留期间消息回调计数 → 撤图标（NIM_DELETE）。
/// 窗口与图标必须在 UI 线程建（消息泵在 UI 线程），驻留用 await 让泵继续跑。
/// </summary>
internal static class TrayIconNative
{
    private const uint NIM_ADD = 0x0;
    private const uint NIM_MODIFY = 0x1;
    private const uint NIM_DELETE = 0x2;

    private const uint NIF_MESSAGE = 0x1;
    private const uint NIF_ICON = 0x2;
    private const uint NIF_TIP = 0x4;
    private const uint NIF_INFO = 0x10;

    private const uint WM_APP = 0x8000;

    private const uint LR_LOADFROMFILE = 0x10;
    private const uint IMAGE_ICON = 1;

    private static IntPtr _hwnd;
    private static IntPtr _hIcon;
    private static long _callbackCount;
    private static bool _wndProcThrew;

    public static async Task<(bool ok, string detail)> ShowAndRemoveAsync(string icoPath, int visibleMs)
    {
        string className = "ClashBarXAvaloniaPocTrayWnd";
        try
        {
            Interlocked.Exchange(ref _callbackCount, 0);
            _wndProcThrew = false;
            _hIcon = LoadImageW(IntPtr.Zero, icoPath, IMAGE_ICON, 0, 0, LR_LOADFROMFILE);
            if (_hIcon == IntPtr.Zero)
            {
                return (false, $"LoadImageW 失败 Win32Error={Marshal.GetLastWin32Error()}");
            }

            _hwnd = CreateMessageWindow(className);
            if (_hwnd == IntPtr.Zero)
            {
                return (false, $"CreateWindowExW 失败 Win32Error={Marshal.GetLastWin32Error()}");
            }

            var data = new NOTIFYICONDATAW
            {
                cbSize = (uint)Marshal.SizeOf<NOTIFYICONDATAW>(),
                hWnd = _hwnd,
                uID = 1,
                uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP,
                uCallbackMessage = WM_APP + 1,
                hIcon = _hIcon,
                szTip = "ClashBarX Avalonia POC",
            };
            if (!Shell_NotifyIconW(NIM_ADD, in data))
            {
                return (false, $"NIM_ADD 失败 Win32Error={Marshal.GetLastWin32Error()}");
            }

            // 气泡通知：行为正确性的可视证据（Win10 表现为系统通知 toast）
            data.uFlags = NIF_INFO;
            data.szInfo = "Avalonia+NativeAOT 托盘气泡 OK";
            data.szInfoTitle = "ClashBarX POC";
            data.dwInfoFlags = 0x1; // NIIF_INFO
            _ = Shell_NotifyIconW(NIM_MODIFY, in data);

            // 驻留：UI 线程 await，消息泵继续分发，WndProc 统计托盘回调
            await Task.Delay(visibleMs).ConfigureAwait(true);

            bool removed = Shell_NotifyIconW(NIM_DELETE, in data);
            _ = DestroyWindow(_hwnd);
            _ = UnregisterClassW(className, IntPtr.Zero);
            _ = DestroyIcon(_hIcon);
            _hwnd = IntPtr.Zero;
            _hIcon = IntPtr.Zero;

            long callbacks = Interlocked.Read(ref _callbackCount);
            return (removed && !_wndProcThrew,
                $"NIM_ADD ok / 气泡已发 / {visibleMs}ms 内托盘回调 {callbacks} 条 / NIM_DELETE {(removed ? "ok" : "FAIL")} / WndProc 异常 {(_wndProcThrew ? "有" : "无")}");
        }
        catch (Exception ex)
        {
            return (false, $"托盘探针异常: {ex.GetType().Name}: {ex.Message}");
        }
        finally
        {
            if (_hIcon != IntPtr.Zero)
            {
                _ = DestroyIcon(_hIcon);
                _hIcon = IntPtr.Zero;
            }
        }
    }

    private static unsafe IntPtr CreateMessageWindow(string className)
    {
        var wndClass = new WNDCLASSEXW
        {
            cbSize = (uint)Marshal.SizeOf<WNDCLASSEXW>(),
            lpfnWndProc = WndProcPointer,
            hInstance = GetModuleHandleW(null),
            lpszClassName = className,
        };
        ushort atom = RegisterClassExW(in wndClass);
        if (atom == 0)
        {
            return IntPtr.Zero;
        }

        return CreateWindowExW(
            0, className, "ClashBarX POC Tray", 0, // WS_OVERLAPPED 且不可见
            0, 0, 0, 0, IntPtr.Zero, IntPtr.Zero, wndClass.hInstance, IntPtr.Zero);
    }

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvStdcall)])]
    private static IntPtr WndProc(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam)
    {
        try
        {
            if (msg == WM_APP + 1)
            {
                Interlocked.Increment(ref _callbackCount);
            }
        }
        catch
        {
            _wndProcThrew = true;
        }

        return DefWindowProcW(hWnd, msg, wParam, lParam);
    }

    private static unsafe delegate* unmanaged[Stdcall]<IntPtr, uint, IntPtr, IntPtr, IntPtr> WndProcPointer =>
        &WndProc;

    // ---- 互操作定义（DllImport：含字符串的结构体封送走经典封送器，NativeAOT 全支持） ----

    [DllImport("shell32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "Shell_NotifyIconW")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool Shell_NotifyIconW(uint dwMessage, in NOTIFYICONDATAW lpData);

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "RegisterClassExW")]
    private static extern ushort RegisterClassExW(in WNDCLASSEXW lpWndClass);

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "CreateWindowExW")]
    private static extern IntPtr CreateWindowExW(
        uint dwExStyle, string lpClassName, string lpWindowName, uint dwStyle,
        int x, int y, int nWidth, int nHeight, IntPtr hWndParent, IntPtr hMenu,
        IntPtr hInstance, IntPtr lpParam);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool DestroyWindow(IntPtr hWnd);

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "UnregisterClassW")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool UnregisterClassW(string lpClassName, IntPtr hInstance);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern IntPtr DefWindowProcW(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "LoadImageW")]
    private static extern IntPtr LoadImageW(
        IntPtr hInstance, string lpFileName, uint type, int cx, int cy, uint fuLoad);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool DestroyIcon(IntPtr hIcon);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "GetModuleHandleW")]
    private static extern IntPtr GetModuleHandleW(string? lpModuleName);

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct NOTIFYICONDATAW
    {
        public uint cbSize;
        public IntPtr hWnd;
        public uint uID;
        public uint uFlags;
        public uint uCallbackMessage;
        public IntPtr hIcon;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string szTip;
        public uint dwState;
        public uint dwStateMask;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)] public string szInfo;
        public uint uVersion;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)] public string szInfoTitle;
        public uint dwInfoFlags;
        public Guid guidItem;
        public IntPtr hBalloonIcon;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private unsafe struct WNDCLASSEXW
    {
        public uint cbSize;
        public uint style;
        public unsafe delegate* unmanaged[Stdcall]<IntPtr, uint, IntPtr, IntPtr, IntPtr> lpfnWndProc;
        public int cbClsExtra;
        public int cbWndExtra;
        public IntPtr hInstance;
        public IntPtr hIcon;
        public IntPtr hCursor;
        public IntPtr hbrBackground;
        [MarshalAs(UnmanagedType.LPWStr)] public string? lpszMenuName;
        [MarshalAs(UnmanagedType.LPWStr)] public string lpszClassName;
        public IntPtr hIconSm;
    }
}
