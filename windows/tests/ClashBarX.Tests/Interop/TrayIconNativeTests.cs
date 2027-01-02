using System.Runtime.InteropServices;
using ClashBarX.Interop;

namespace ClashBarX.Tests.Interop;

/// <summary>托盘四态图标嵌入加载回归（防改造后托盘丢图/高 DPI 发虚；仅 Windows 跑）：
/// 嵌入路径须能造出 HICON，且选帧规则为「不小于托盘尺寸的最小帧，没有则最大帧」。</summary>
public class TrayIconNativeTests
{
    private const int SM_CXSMICON = 0x0D;
    private const int SM_CYSMICON = 0x0E;

    private static readonly (TrayIconKind Kind, string File)[] Icons =
    [
        (TrayIconKind.Logo, "tray.ico"),
        (TrayIconKind.Running, "tray-run.ico"),
        (TrayIconKind.Sleeping, "tray-sleep.ico"),
        (TrayIconKind.Tun, "tray-tun.ico"),
    ];

    [Fact]
    public void LoadIconHandle_四态嵌入资源均可造出HICON()
    {
        if (!OperatingSystem.IsWindows())
        {
            return;
        }

        foreach (var (kind, _) in Icons)
        {
            IntPtr hIcon = TrayIconNative.LoadIconHandle(kind);
            try
            {
                Assert.NotEqual(IntPtr.Zero, hIcon);
            }
            finally
            {
                if (hIcon != IntPtr.Zero)
                {
                    _ = DestroyIcon(hIcon);
                }
            }
        }
    }

    [Fact]
    public void LoadIconHandle_按托盘尺寸选帧且只缩不放()
    {
        if (!OperatingSystem.IsWindows())
        {
            return;
        }

        int tray = Math.Max(GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON));
        foreach (var (kind, file) in Icons)
        {
            int[] widths = FrameWidths(ReadEmbeddedIcon(file));
            int expected = widths.Where(w => w >= tray).DefaultIfEmpty(widths.Max()).Min();
            IntPtr hIcon = TrayIconNative.LoadIconHandle(kind);
            try
            {
                Assert.NotEqual(IntPtr.Zero, hIcon);
                (int W, int H) = Dimensions(hIcon);
                Assert.Equal((expected, expected), (W, H));
            }
            finally
            {
                if (hIcon != IntPtr.Zero)
                {
                    _ = DestroyIcon(hIcon);
                }
            }
        }
    }

    private static byte[] ReadEmbeddedIcon(string file)
    {
        Stream? stream = typeof(TrayIconNative).Assembly.GetManifestResourceStream($"ClashBarX.Assets.{file}");
        Assert.NotNull(stream);
        using Stream source = stream!;
        var ico = new byte[source.Length];
        source.ReadExactly(ico);
        return ico;
    }

    private static int[] FrameWidths(byte[] ico)
    {
        int count = BitConverter.ToUInt16(ico, 4);
        return Enumerable.Range(0, count)
            .Select(i => ico[6 + 16 * i] == 0 ? 256 : ico[6 + 16 * i])
            .ToArray();
    }

    private static (int W, int H) Dimensions(IntPtr hIcon)
    {
        Assert.True(GetIconInfo(hIcon, out ICONINFO info));
        try
        {
            Assert.NotEqual(IntPtr.Zero, info.hbmColor);
            Assert.NotEqual(0, GetObjectW(info.hbmColor, Marshal.SizeOf<BITMAP>(), out BITMAP bitmap));
            return (bitmap.bmWidth, Math.Abs(bitmap.bmHeight));
        }
        finally
        {
            _ = DeleteObject(info.hbmColor);
            _ = DeleteObject(info.hbmMask);
        }
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct ICONINFO
    {
        public int fIcon;
        public int xHotspot;
        public int yHotspot;
        public IntPtr hbmMask;
        public IntPtr hbmColor;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct BITMAP
    {
        public int bmType;
        public int bmWidth;
        public int bmHeight;
        public int bmWidthBytes;
        public ushort bmPlanes;
        public ushort bmBitsPixel;
        public IntPtr bmBits;
    }

    [DllImport("user32.dll", SetLastError = true)]
    private static extern int GetSystemMetrics(int nIndex);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool DestroyIcon(IntPtr hIcon);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetIconInfo(IntPtr hIcon, out ICONINFO piconinfo);

    [DllImport("gdi32.dll", SetLastError = true)]
    private static extern int GetObjectW(IntPtr h, int c, out BITMAP pv);

    [DllImport("gdi32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool DeleteObject(IntPtr ho);
}
