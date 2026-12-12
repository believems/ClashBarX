using Avalonia;
using Avalonia.Controls;
using Avalonia.Interactivity;
using Avalonia.Styling;
// 根命名空间 ClashBarX.Avalonia 与框架 Avalonia 撞名，ThemeVariant 走全局限定别名
using ThemeVariant = global::Avalonia.Styling.ThemeVariant;

namespace ClashBarX.Avalonia;

/// <summary>
/// 托盘右键菜单控制器：ContextMenu + 隐藏宿主窗。托盘点击发生在本进程 Avalonia
/// 视觉树之外（裸 Shell_NotifyIcon 回调），ContextMenu 需要一个可见的 PlacementTarget
/// 才能定位（弹层 PlacementTarget 坑，见 Themes/TrayMenu.axaml 头注），故把一个
/// 1×1 透明无边框窗移到光标处作为锚点，菜单关闭即隐藏宿主窗。
/// 批3a 增系统代理勾选项（WPF 版托盘核心面之一；完整托盘菜单对齐归 3c）。
/// </summary>
internal sealed class TrayMenuController
{
    private readonly Window _host;
    private readonly ContextMenu _menu;
    private MenuItem? _systemProxyItem;

    /// <summary>系统代理菜单项开关请求（AppHost 走与网络页同链路）。</summary>
    public event Action<bool>? SystemProxyToggled;

    public TrayMenuController(Action showMainWindow, Action runSelfTest, Action exitApp)
    {
        _host = new Window
        {
            SystemDecorations = SystemDecorations.None,
            ShowInTaskbar = false,
            ShowActivated = false,
            Background = null,
            Width = 1,
            Height = 1,
            Title = "ClashBarX.Avalonia.TrayMenuHost",
        };

        _menu = BuildMenu(showMainWindow, runSelfTest, exitApp);
        _menu.Closed += (_, _) => _host.Hide();
    }

    /// <summary>系统代理菜单项勾选态外部同步（App 层状态回推，抑制回环）。</summary>
    public void SetSystemProxyChecked(bool enabled)
    {
        if (_systemProxyItem is { } item)
        {
            _suppressProxyToggle = true;
            try
            {
                item.IsChecked = enabled;
            }
            finally
            {
                _suppressProxyToggle = false;
            }
        }
    }

    private bool _suppressProxyToggle;

    public void ShowAt(int screenX, int screenY)
    {
        try
        {
            _host.Position = new PixelPoint(screenX, screenY - 1);
            _host.Show();
            _menu.Open(_host);
        }
        catch (Exception ex)
        {
            FatalLog.Report("TrayMenu", ex);
            _host.Hide();
        }
    }

    private ContextMenu BuildMenu(Action showMainWindow, Action runSelfTest, Action exitApp)
    {
        var show = new MenuItem { Header = "显示主窗" };
        show.Click += (_, _) => showMainWindow();

        // 主题子菜单（ToggleType=Radio 走 TrayMenu 模板勾选列；.hassubmenu 显子菜单箭头）
        var dark = new MenuItem { Header = "深色", ToggleType = MenuItemToggleType.Radio, IsChecked = true };
        var light = new MenuItem { Header = "浅色", ToggleType = MenuItemToggleType.Radio };
        dark.Click += (_, _) => SetTheme(ThemeVariant.Dark);
        light.Click += (_, _) => SetTheme(ThemeVariant.Light);
        var themeMenu = new MenuItem { Header = "主题" };
        themeMenu.Classes.Add("hassubmenu");
        themeMenu.Items.Add(dark);
        themeMenu.Items.Add(light);

        // 系统代理开关（批3a：与网络页开关同链路；勾选态由 AppHost 回推同步）
        var proxy = new MenuItem { Header = "系统代理", ToggleType = MenuItemToggleType.CheckBox };
        proxy.Click += (_, _) =>
        {
            if (!_suppressProxyToggle)
            {
                SystemProxyToggled?.Invoke(proxy.IsChecked == true);
            }
        };
        _systemProxyItem = proxy;

        var diag = new MenuItem { Header = "诊断自检" };
        diag.Click += (_, _) => runSelfTest();

        var exit = new MenuItem { Header = "退出" };
        exit.Click += (_, _) => exitApp();

        var menu = new ContextMenu();
        menu.Items.Add(show);
        menu.Items.Add(new Separator());
        menu.Items.Add(proxy);
        menu.Items.Add(themeMenu);
        menu.Items.Add(diag);
        menu.Items.Add(new Separator());
        menu.Items.Add(exit);
        return menu;
    }

    private void SetTheme(ThemeVariant variant)
    {
        if (Application.Current is null)
        {
            return;
        }

        Application.Current.RequestedThemeVariant = variant;
        foreach (var item in _menu.Items.OfType<MenuItem>())
        {
            foreach (var child in item.Items.OfType<MenuItem>())
            {
                child.IsChecked = child.Header as string == (variant == ThemeVariant.Dark ? "深色" : "浅色");
            }
        }
    }
}
