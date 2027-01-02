using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;

namespace ClashBarX.Interop;

/// <summary>托盘图标四态（源：WPF Core TrayIconService 同名枚举——macOS BrandLogo/Run/Sleep/Tun 对应物）。</summary>
internal enum TrayIconKind
{
    Logo,
    Running,
    Sleeping,
    Tun,
}

/// <summary>
/// 托盘：裸 Win32 Shell_NotifyIcon P/Invoke（NativeAOT 最稳路径——[UnmanagedCallersOnly]
/// 函数指针回调 + DllImport 结构体封送，全程无反射；POC Win32Shell 探针直搬为常驻形态）。
/// 消息窗必须建在 UI 线程（消息泵 = Avalonia UI 线程），WndProc 里的回调因此天然在
/// UI 线程执行，事件处理器可直接操作窗口。旧版回调协议（不设 NOTIFYICON_VERSION）：
/// lParam 低字为鼠标消息，左键单击唤窗、右键出菜单。
/// </summary>
internal sealed class TrayIconNative : IDisposable
{
    private const uint NIM_ADD = 0x0;
    private const uint NIM_MODIFY = 0x1;
    private const uint NIM_DELETE = 0x2;

    private const uint NIF_MESSAGE = 0x1;
    private const uint NIF_ICON = 0x2;
    private const uint NIF_TIP = 0x4;
    private const uint NIF_INFO = 0x10;

    private const uint WM_APP = 0x8000;
    private const uint WM_LBUTTONUP = 0x0202;
    private const uint WM_LBUTTONDBLCLK = 0x0203;
    private const uint WM_RBUTTONUP = 0x0205;
    private const uint CS_DBLCLKS = 0x0008;

    private const uint LR_DEFAULTCOLOR = 0x0;

    private const int SM_CXSMICON = 0x0D;
    private const int SM_CYSMICON = 0x0E;

    private const string WindowClassName = "ClashBarX.TrayWnd";

    private static TrayIconNative? _active; // WndProc 是 unmanaged 静态回调，经此路由到实例
    private IntPtr _hwnd;
    private IntPtr _hIcon;
    private readonly Dictionary<TrayIconKind, IntPtr> _iconCache = new();
    private TrayIconKind _kind = TrayIconKind.Logo;
    private string _tooltip = string.Empty;

    /// <summary>explorer（重）创建任务栏时广播；收到即重发 NIM_ADD——否则 explorer 崩溃重启后
    /// 通知区重建而本进程图标不重注册，图标永久消失、托盘菜单不可达（2026-12-20 实机现象）。</summary>
    private static readonly uint TaskbarCreatedMessage = RegisterWindowMessageW("TaskbarCreated");

    /// <summary>左键单击（唤窗；也是第二实例唤窗请求的出口之一）。</summary>
    public event Action? LeftClick;

    /// <summary>左键双击（唤主窗；须窗类带 CS_DBLCLKS 方收 WM_LBUTTONDBLCLK，否则双击拆成两次单击）。</summary>
    public event Action? DoubleClick;

    /// <summary>右键单击（托盘菜单），参数为当前光标屏幕坐标（旧版回调协议不带坐标，须现取）。</summary>
    public event Action<int, int>? RightClick;

    /// <summary>第二实例唤窗请求（注册消息到达）。带屏幕坐标场景与左键同路。</summary>
    public event Action? ShowRequested;

    /// <summary>当前光标物理屏幕坐标（托盘点击场景≈托盘图标所在屏；flyout 多屏锚定取屏用）。</summary>
    internal static (int X, int Y)? TryGetCursorPos() => GetCursorPos(out POINT point) ? (point.X, point.Y) : null;

    /// <summary>tooltip 状态化（FR-T13：内核状态行+实时速率；NIM_MODIFY NIF_TIP，128 字符截断）。
    /// 截断后值留 _tooltip 供 TaskbarCreated 重注册复用。</summary>
    public bool UpdateTooltip(string tooltip)
    {
        if (_hwnd == IntPtr.Zero)
        {
            return false;
        }

        _tooltip = tooltip.Length > 127 ? tooltip[..127] : tooltip;
        var data = new NOTIFYICONDATAW
        {
            cbSize = (uint)Marshal.SizeOf<NOTIFYICONDATAW>(),
            hWnd = _hwnd,
            uID = 1,
            uFlags = NIF_TIP,
            szTip = _tooltip,
        };
        return Shell_NotifyIconW(NIM_MODIFY, in data);
    }

    /// <summary>
    /// 托盘图标四态（源：WPF TrayIconService.SetKind——TUN 开启用 TUN 品牌图、运行健康=Running、
    /// 运行但 API 未就绪=Logo、未运行=Sleeping）。去重后懒加载换句柄走 NIM_MODIFY NIF_ICON，
    /// 加载失败保旧图标不炸。
    /// </summary>
    public bool SetKind(TrayIconKind kind)
    {
        if (_hwnd == IntPtr.Zero || kind == _kind)
        {
            return true;
        }

        if (!_iconCache.TryGetValue(kind, out IntPtr icon))
        {
            icon = LoadIconHandle(kind);
            if (icon == IntPtr.Zero)
            {
                FatalLog.Report("TrayIcon", new InvalidOperationException(
                    $"SetKind 加载嵌入图标失败 kind={kind}"));
                return false;
            }

            _iconCache[kind] = icon;
        }

        var data = new NOTIFYICONDATAW
        {
            cbSize = (uint)Marshal.SizeOf<NOTIFYICONDATAW>(),
            hWnd = _hwnd,
            uID = 1,
            uFlags = NIF_ICON,
            hIcon = icon,
        };
        if (!Shell_NotifyIconW(NIM_MODIFY, in data))
        {
            return false;
        }

        _kind = kind;
        return true;
    }

    private static string IconFile(TrayIconKind kind) => kind switch
    {
        TrayIconKind.Running => "tray-run.ico",
        TrayIconKind.Sleeping => "tray-sleep.ico",
        TrayIconKind.Tun => "tray-tun.ico",
        _ => "tray.ico",
    };

    /// <summary>从程序集嵌入资源造 HICON（图标不随发布目录散落）。选帧尺寸取托盘实际大小
    /// GetSystemMetrics(SM_CXSMICON/SM_CYSMICON)：100% 取 16 帧、125% 及以上取 32 帧，只让系统缩小不放大
    /// （原 LoadImage 传 0/0 恒选最小帧，高 DPI 下 16 帧被放大发虚）。</summary>
    internal static IntPtr LoadIconHandle(TrayIconKind kind)
    {
        var assembly = typeof(TrayIconNative).Assembly;
        using Stream? stream = assembly.GetManifestResourceStream($"{assembly.GetName().Name}.Assets.{IconFile(kind)}");
        if (stream is null)
        {
            return IntPtr.Zero;
        }

        var ico = new byte[stream.Length];
        stream.ReadExactly(ico);
        int desired = Math.Max(GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON));
        return CreateIconFromIco(ico, desired);
    }

    /// <summary>ico 文件 = 6 字节 ICONDIR 头 + 每帧 16 字节 ICONDIRENTRY（宽高各 1 字节，256 记 0）+ 各帧位图数据。
    /// 选帧：不小于 desired 的最小帧，没有则最大帧。不走系统 LookupIconIdFromDirectoryEx——它带约 75% 容差，
    /// 托盘 20px（125% 缩放）时会选 16 帧再放大。</summary>
    private static unsafe IntPtr CreateIconFromIco(byte[] ico, int desired)
    {
        int count = ico.Length >= 6 ? BitConverter.ToUInt16(ico, 4) : 0;
        int dirEnd = 6 + 16 * count;
        if (count == 0 || dirEnd > ico.Length)
        {
            return IntPtr.Zero;
        }

        int fit = -1;
        int fitWidth = int.MaxValue;
        int largest = 0;
        int largestWidth = 0;
        for (int i = 0; i < count; i++)
        {
            int entry = 6 + 16 * i;
            int width = ico[entry] == 0 ? 256 : ico[entry];
            int height = ico[entry + 1] == 0 ? 256 : ico[entry + 1];
            if (width >= desired && height >= desired && width < fitWidth)
            {
                fit = i;
                fitWidth = width;
            }

            if (width > largestWidth)
            {
                largest = i;
                largestWidth = width;
            }
        }

        int pick = fit >= 0 ? fit : largest;
        int size = BitConverter.ToInt32(ico, 6 + 16 * pick + 8);
        int offset = BitConverter.ToInt32(ico, 6 + 16 * pick + 12);
        if (size <= 0 || offset < dirEnd || offset + size > ico.Length)
        {
            return IntPtr.Zero;
        }

        fixed (byte* icoBits = ico)
        {
            return CreateIconFromResourceEx(
                icoBits + offset, (uint)size, true, 0x00030000, 0, 0, LR_DEFAULTCOLOR);
        }
    }

    public bool ShowBalloon(string title, string text)
    {
        if (_hwnd == IntPtr.Zero)
        {
            return false;
        }

        var data = new NOTIFYICONDATAW
        {
            cbSize = (uint)Marshal.SizeOf<NOTIFYICONDATAW>(),
            hWnd = _hwnd,
            uID = 1,
            uFlags = NIF_INFO,
            szInfo = text,
            szInfoTitle = title,
            dwInfoFlags = 0x1, // NIIF_INFO
        };
        return Shell_NotifyIconW(NIM_MODIFY, in data);
    }

    public bool Initialize(string tooltip)
    {
        try
        {
            _hIcon = LoadIconHandle(TrayIconKind.Logo);
            if (_hIcon == IntPtr.Zero)
            {
                FatalLog.Report("TrayIcon", new InvalidOperationException("Initialize 加载嵌入图标失败"));
                return false;
            }

            _iconCache[TrayIconKind.Logo] = _hIcon; // 先入缓存：后续任一失败路径经 Dispose 统一销毁
            _hwnd = CreateMessageWindow();
            if (_hwnd == IntPtr.Zero)
            {
                FatalLog.Report("TrayIcon", new InvalidOperationException(
                    $"CreateWindowExW 失败 Win32Error={Marshal.GetLastWin32Error()}"));
                Dispose();
                return false;
            }

            _active = this;
            _tooltip = tooltip.Length > 127 ? tooltip[..127] : tooltip;
            var data = new NOTIFYICONDATAW
            {
                cbSize = (uint)Marshal.SizeOf<NOTIFYICONDATAW>(),
                hWnd = _hwnd,
                uID = 1,
                uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP,
                uCallbackMessage = WM_APP + 1,
                hIcon = _hIcon,
                szTip = _tooltip,
            };
            if (!Shell_NotifyIconW(NIM_ADD, in data))
            {
                FatalLog.Report("TrayIcon", new InvalidOperationException(
                    $"NIM_ADD 失败 Win32Error={Marshal.GetLastWin32Error()}"));
                Dispose();
                return false;
            }

            return true;
        }
        catch (Exception ex)
        {
            FatalLog.Report("TrayIcon", ex);
            Dispose();
            return false;
        }
    }

    public void Dispose()
    {
        if (_hwnd != IntPtr.Zero)
        {
            var data = new NOTIFYICONDATAW
            {
                cbSize = (uint)Marshal.SizeOf<NOTIFYICONDATAW>(),
                hWnd = _hwnd,
                uID = 1,
            };
            _ = Shell_NotifyIconW(NIM_DELETE, in data);
            _ = DestroyWindow(_hwnd);
            _ = UnregisterClassW(WindowClassName, IntPtr.Zero);
            _hwnd = IntPtr.Zero;
        }

        // 四态句柄统一销毁（含当前 _hIcon——它必在缓存里，防双重 DestroyIcon）
        foreach (IntPtr icon in _iconCache.Values)
        {
            if (icon != IntPtr.Zero)
            {
                _ = DestroyIcon(icon);
            }
        }

        _iconCache.Clear();
        _hIcon = IntPtr.Zero;
        _kind = TrayIconKind.Logo;

        if (ReferenceEquals(_active, this))
        {
            _active = null;
        }
    }

    /// <summary>TaskbarCreated 广播到达：explorer 重启后通知区为空表。实机矩阵：
    /// 新窗＋注册＝交互通（冷启动常态），旧窗（跨 explorer 世代）＋NIM_ADD/DELETE+ADD/MODIFY 重触
    /// ＝图标与 tooltip 可见但鼠标回调分发不达——须销毁旧消息窗整窗重建后全新注册。</summary>
    private void RebuildForNewShell()
    {
        if (_hwnd == IntPtr.Zero)
        {
            return;
        }

        if (!_iconCache.TryGetValue(_kind, out IntPtr icon) || icon == IntPtr.Zero)
        {
            icon = _hIcon;
        }

        _ = DestroyWindow(_hwnd);
        _hwnd = CreateMessageWindow();
        if (_hwnd == IntPtr.Zero)
        {
            FatalLog.Report("TrayIcon", new InvalidOperationException(
                $"TaskbarCreated 重建消息窗失败 Win32Error={Marshal.GetLastWin32Error()}"));
            return;
        }

        var data = new NOTIFYICONDATAW
        {
            cbSize = (uint)Marshal.SizeOf<NOTIFYICONDATAW>(),
            hWnd = _hwnd,
            uID = 1,
            uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP,
            uCallbackMessage = WM_APP + 1,
            hIcon = icon,
            szTip = _tooltip,
        };
        bool ok = Shell_NotifyIconW(NIM_ADD, in data);
        FatalLog.Info(ok ? "托盘图标 TaskbarCreated 整窗重建重注册 ok" : "托盘图标 TaskbarCreated 整窗重建重注册失败");
    }

    private unsafe IntPtr CreateMessageWindow()
    {
        var wndClass = new WNDCLASSEXW
        {
            cbSize = (uint)Marshal.SizeOf<WNDCLASSEXW>(),
            style = CS_DBLCLKS,
            lpfnWndProc = &WndProc,
            hInstance = GetModuleHandleW(null),
            lpszClassName = WindowClassName,
        };
        ushort atom = RegisterClassExW(in wndClass);
        if (atom == 0 && Marshal.GetLastWin32Error() != 1410) // ERROR_CLASS_ALREADY_EXISTS：重建复用已注册类
        {
            return IntPtr.Zero;
        }

        return CreateWindowExW(
            0, WindowClassName, "ClashBarX Tray", 0, // WS_OVERLAPPED 且不可见
            0, 0, 0, 0, IntPtr.Zero, IntPtr.Zero, wndClass.hInstance, IntPtr.Zero);
    }

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvStdcall)])]
    private static IntPtr WndProc(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam)
    {
        try
        {
            var self = _active;
            if (self is null)
            {
                return DefWindowProcW(hWnd, msg, wParam, lParam);
            }

            if (msg == TaskbarCreatedMessage)
            {
                // 延后一轮：脱离当前消息的 WndProc 调用栈再销毁重建（DestroyWindow 自窗消息内不安全）
                global::Avalonia.Threading.Dispatcher.UIThread.Post(self.RebuildForNewShell);
            }
            else if (msg == SingleInstanceGuard.ShowWindowMessageId)
            {
                self.ShowRequested?.Invoke();
            }
            else if (msg == WM_APP + 1)
            {
                uint mouse = unchecked((uint)lParam.ToInt64() & 0xFFFF);
                if (mouse == WM_LBUTTONUP)
                {
                    self.LeftClick?.Invoke();
                }
                else if (mouse == WM_LBUTTONDBLCLK)
                {
                    self.DoubleClick?.Invoke();
                }
                else if (mouse == WM_RBUTTONUP)
                {
                    GetCursorPos(out POINT pt);
                    self.RightClick?.Invoke(pt.X, pt.Y);
                }
            }
        }
        catch (Exception ex)
        {
            // WndProc 抛异常会击穿 unmanaged 边界：兜住并落日志（POC 探针同款防御）
            FatalLog.Report("TrayWndProc", ex);
        }

        return DefWindowProcW(hWnd, msg, wParam, lParam);
    }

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

    [DllImport("user32.dll", SetLastError = true)]
    private static extern int GetSystemMetrics(int nIndex);

    [DllImport("user32.dll", SetLastError = true)]
    private static unsafe extern IntPtr CreateIconFromResourceEx(
        byte* pbIconBits, uint cbIconBits, [MarshalAs(UnmanagedType.Bool)] bool fIcon,
        int dwVersion, int cxDesired, int cyDesired, uint uFlags);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool DestroyIcon(IntPtr hIcon);

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "RegisterWindowMessageW")]
    private static extern uint RegisterWindowMessageW(string lpString);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "GetModuleHandleW")]
    private static extern IntPtr GetModuleHandleW(string? lpModuleName);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetCursorPos(out POINT lpPoint);

    [StructLayout(LayoutKind.Sequential)]
    private struct POINT
    {
        public int X;
        public int Y;
    }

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
        public delegate* unmanaged[Stdcall]<IntPtr, uint, IntPtr, IntPtr, IntPtr> lpfnWndProc;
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
