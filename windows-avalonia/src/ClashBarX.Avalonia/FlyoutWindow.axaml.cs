using Avalonia;
using Avalonia.Controls;
using Avalonia.Interactivity;
using Avalonia.Threading;
using ClashBarX.Avalonia.Interop;
using ClashBarX.Avalonia.ViewModels;

namespace ClashBarX.Avalonia;

/// <summary>
/// 托盘快速面板窗（spec §4 D1：360×520 无边框圆角置顶、右下角锚定、
/// light-dismiss 点外收起 + 图钉固定、重开防抖约 320ms——关闭后立即点开不闪跳）。
/// 数据与命令全部在 FlyoutViewModel；窗体只管锚定/显隐/交互事件。
/// </summary>
public partial class FlyoutWindow : Window
{
    private const int ReopenDebounceMs = 320;
    private static readonly TimeSpan CloseOnBlurDelay = TimeSpan.FromMilliseconds(220);

    private DateTime _closedAtUtc = DateTime.MinValue;
    private bool _suppressCloseOnBlur;

    public FlyoutWindow()
    {
        InitializeComponent();
        Deactivated += OnFlyoutDeactivated;
        PositionChanged += (_, _) => { };
    }

    private FlyoutViewModel? Model => DataContext as FlyoutViewModel;

    /// <summary>取证入口：面板壳根（fly-shell Border）。</summary>
    internal Border DumpShell => FlyShell;

    /// <summary>锚定屏幕右下（工作区右-24、底-70——原型 fixed right/bottom；var 推导屏类型免命名空间解析）。
    /// 多屏：取光标所在屏（托盘左键点击时光标≈托盘图标所在屏）——按窗口自身 Position 取屏在
    /// 首显（初始位置在主屏）与屏幕切换后会锚错屏。</summary>
    public void AnchorToWorkArea()
    {
        var screen = (TrayIconNative.TryGetCursorPos() is { } cursor
            ? Screens.ScreenFromPoint(new PixelPoint(cursor.X, cursor.Y))
            : null) ?? Screens.ScreenFromPoint(Position) ?? Screens.Primary;
        if (screen is null)
        {
            return;
        }

        PixelRect work = screen.WorkingArea;
        double scale = screen.Scaling;
        // TL-62（BOSS）：左键时光标即在托盘图标上→以光标锚定（右缘贴图标、底在图标上方 8），
        // 不再贴屏幕右缘（离图标远）。无光标时回退工作区右下。Position/WorkingArea 物理、Width/Height 逻辑×scale。
        int x;
        int y;
        if (TrayIconNative.TryGetCursorPos() is { } c)
        {
            x = (int)(c.X + 8 * scale - Width * scale);
            y = (int)(c.Y - (Height + 8) * scale);
        }
        else
        {
            x = (int)(work.Right - (Width + 8) * scale);
            y = (int)(work.Bottom - (Height + 8) * scale);
        }

        x = Math.Clamp(x, work.Left, Math.Max(work.Left, work.Right - (int)(Width * scale)));
        y = Math.Clamp(y, work.Top, Math.Max(work.Top, work.Bottom - (int)(Height * scale)));
        Position = new PixelPoint(x, y);
    }

    /// <summary>托盘左键 toggle 入口（含重开防抖：刚关闭后的立即点开视为误触，忽略）。</summary>
    public void ToggleFromTray()
    {
        if (IsVisible)
        {
            HideFlyout();
        }
        else if ((DateTime.UtcNow - _closedAtUtc).TotalMilliseconds < ReopenDebounceMs)
        {
            // 防抖窗内：不重开（避免关-开闪跳；spec 行为要求）
        }
        else
        {
            ShowFlyout();
        }
    }

    /// <summary>显示（每次重锚定右下角，防屏幕切换后飘走）。</summary>
    public void ShowFlyout()
    {
        FatalLog.Info("flyout: show begin");
        AnchorToWorkArea();
        Show();
        Activate();
        // TL-28：首显布局完成后按实际尺寸再锚定一次，避免尺寸未就绪致位置偏出一大块
        Dispatcher.UIThread.Post(AnchorToWorkArea, DispatcherPriority.Background);
        FatalLog.Info("flyout: shown");
    }

    /// <summary>隐藏（记录防抖时间戳；悬停 blur 定时器清掉）。</summary>
    public void HideFlyout()
    {
        _closedAtUtc = DateTime.UtcNow;
        Hide();
    }

    /// <summary>图钉切换（固定=点外不收起；图标随状态换 Pinned/Pin）。</summary>
    private void OnPinClick(object? sender, RoutedEventArgs e)
    {
        _suppressCloseOnBlur = true;
        if (Model is { } model)
        {
            model.IsPinned = !model.IsPinned;
        }

        if (sender is Button btn)
        {
            var pin = MenuIcon.Create(Geo.Pin);
            if (Model?.IsPinned == true)
            {
                pin.Classes.Add("acc");   // 原型 pinBtn.on 固定态主题色
            }

            btn.Content = pin;
        }

        Dispatcher.UIThread.Post(() => _suppressCloseOnBlur = false, DispatcherPriority.Input);
    }

    /// <summary>「切换」链接：滚到快切列表当前选中行并高亮 tab。</summary>
    private void OnSwitchListClick(object? sender, RoutedEventArgs e)
    {
        if (Model is { } model)
        {
            model.IsNodesPane = true;
        }
    }

    private void OnQuickNodeSelectionChanged(object? sender, SelectionChangedEventArgs e)
    {
        if (e.AddedItems.Count == 0 || Model is not { QuickNodeInvoked: { } invoke } model)
        {
            return;
        }

        if (e.AddedItems[0] is QuickNodeViewModel node)
        {
            // 切换后 4s 周期刷新会重建行集并回写选中；反选事件由 AddedItems 空过滤（主窗同款）
            invoke(node);
            _ = Task.Run(async () =>
            {
                await Task.Delay(50);
                await Dispatcher.UIThread.InvokeAsync(() => SyncQuickSelection(model, node.Name));
            });
        }
    }

    private void SyncQuickSelection(FlyoutViewModel model, string nodeName)
    {
        foreach (QuickNodeViewModel item in model.QuickNodes)
        {
            item.IsSelected = item.Name == nodeName;
        }
    }

    /// <summary>light-dismiss：失活后短延迟复核收起（豁免图钉固定与切换瞬间的失活脉冲）。</summary>
    private void OnFlyoutDeactivated(object? sender, EventArgs e)
    {
        if (Model is not { IsPinned: false })
        {
            return;   // 未装配或已固定：不收
        }

        _ = Task.Run(async () =>
        {
            await Task.Delay(CloseOnBlurDelay);
            await Dispatcher.UIThread.InvokeAsync(() =>
            {
                if (!IsActive && IsVisible && !_suppressCloseOnBlur)
                {
                    HideFlyout();
                }
            });
        });
    }
}
