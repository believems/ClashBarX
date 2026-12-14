using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using ClashBarX.Core.L10n;

namespace ClashBarX.Avalonia;

/// <summary>
/// 托盘右键菜单控制器（批3 E 重做：FR-T02-T12 逐字全量 + spec §5）：
/// 状态 head → 模式三单选 → 系统代理 → TUN 二级（关闭+四 stack，mips 门槛）→
/// 复制代理命令二级 → 内核互斥组（远程整组置灰）→ 打开主窗/设置…/检查更新…/退出。
/// 文案走 CoreL10n tray.menu.*（WPF 同源）；设置…/检查更新…两键走 Avalonia Strings。
/// </summary>
internal sealed class TrayMenuController
{
    private const string MipsMinVersion = "1.19.31";

    private readonly Window _host;
    private readonly ContextMenu _menu;
    private readonly MenuItem _headItem;
    private readonly MenuItem _modeRule;
    private readonly MenuItem _modeGlobal;
    private readonly MenuItem _modeDirect;
    private readonly MenuItem _systemProxyItem;
    private readonly MenuItem _tunOff;
    private readonly MenuItem _tunSystem;
    private readonly MenuItem _tunGvisor;
    private readonly MenuItem _tunMixed;
    private readonly MenuItem _tunMips;
    private readonly MenuItem _coreStart;
    private readonly MenuItem _coreStop;
    private readonly MenuItem _coreRestart;
    private readonly List<MenuItem> _coreItems;

    /// <summary>系统代理菜单项开关请求（AppHost 走与网络页同链路）。</summary>
    public event Action<bool>? SystemProxyToggled;

    /// <summary>分流模式切换请求（rule/global/direct）。</summary>
    public event Action<string>? ModeRequested;

    /// <summary>TUN 请求（off=true 关闭；否则 stack=system/gvisor/mixed/mips）。</summary>
    public event Action<bool, string?>? TunRequested;

    /// <summary>复制代理命令（cmd / powershell / bash）。</summary>
    public event Action<string>? CopyCommandRequested;

    /// <summary>内核三钮（启动/停止/重启；互斥组由 SetCoreMenuState 切换）。</summary>
    public event Action? CoreStartRequested;
    public event Action? CoreStopRequested;
    public event Action? CoreRestartRequested;

    /// <summary>打开设置页（主窗+设置 tab）。</summary>
    public event Action? OpenSettingsRequested;

    /// <summary>检查更新（跳设置页维护卡执行，应用菜单同链）。</summary>
    public event Action? CheckUpdateRequested;

    public TrayMenuController(
        Action showMainWindow,
        Action exitApp,
        string? settingsLabel,
        string? checkUpdateLabel)
    {
        _host = new Window
        {
            SystemDecorations = SystemDecorations.None,
            ShowInTaskbar = false,
            // TL-07：host 须激活，点别处失焦才能触发 Deactivated 关菜单（light-dismiss）
            ShowActivated = true,
            Background = null,
            Width = 1,
            Height = 1,
            Title = "ClashBarX.Avalonia.TrayMenuHost",
        };

        // 状态 head（FR-T13 摘要：运行态·当前节点·延迟；SetTrayHead 刷新）
        _headItem = new MenuItem { IsEnabled = false };
        _headItem.Classes.Add("ctxhead");

        _modeRule = ModeItem("tray.menu.mode_rule", "rule", Geo.Rules, () => ModeRequested?.Invoke("rule"));
        _modeGlobal = ModeItem("tray.menu.mode_global", "global", Geo.Globe, () => ModeRequested?.Invoke("global"));
        _modeDirect = ModeItem("tray.menu.mode_direct", "direct", Geo.Unlink, () => ModeRequested?.Invoke("direct"));

        // 系统代理（FR-T03：CheckBox 勾选态程序化同步）
        _systemProxyItem = new MenuItem
        {
            Header = L("tray.menu.system_proxy"),
            ToggleType = MenuItemToggleType.CheckBox,
            Icon = MenuIcon.Create(Geo.Shield),
        };
        _systemProxyItem.Click += (_, _) =>
        {
            if (!_suppressProxyToggle)
            {
                SystemProxyToggled?.Invoke(_systemProxyItem.IsChecked == true);
            }
        };

        // TUN 二级（FR-T04/T05：关闭 + system/gvisor/mixed/mips 四单选；
        // mips 门槛 ≥ v1.19.31 置灰——SetTunMenuState 按内核版本放行）
        _tunOff = TunItem(L("tray.menu.tun_off"), isMips: false, Geo.Power, () => TunRequested?.Invoke(true, null));
        _tunSystem = TunItem("system", false, Geo.Chip, () => TunRequested?.Invoke(false, "system"));
        _tunGvisor = TunItem("gvisor", false, Geo.Shield, () => TunRequested?.Invoke(false, "gvisor"));
        _tunMixed = TunItem("mixed", false, Geo.Layers, () => TunRequested?.Invoke(false, "mixed"));
        // TL-26（BOSS 定值）：去掉「· ≥ v1.19.31」尾注（BOSS：「最下面是个啥玩意儿」），门槛置灰逻辑保留
        _tunMips = TunItem("mips", true, Geo.DotsFilled, () => TunRequested?.Invoke(false, "mips"), filled: true);
        // mips 门槛尾注（原型 kbd 形态：Header 拼接近似——MenuItem.InputGesture 是 KeyGesture 类型）
        var tunMenu = new MenuItem { Header = L("tray.menu.tun"), Icon = MenuIcon.Create(Geo.Network) };
        tunMenu.Classes.Add("hassubmenu");
        tunMenu.Items.Add(_tunOff);
        tunMenu.Items.Add(_tunSystem);
        tunMenu.Items.Add(_tunGvisor);
        tunMenu.Items.Add(_tunMixed);
        tunMenu.Items.Add(_tunMips);

        // 复制代理命令二级（FR-T07：CMD/PowerShell/Bash）
        var cmdMenu = new MenuItem { Header = L("tray.menu.copy_proxy_command"), Icon = MenuIcon.Create(Geo.Copy) };
        cmdMenu.Classes.Add("hassubmenu");
        foreach ((string label, string variant, string geo) in new[]
                 {
                     ("CMD", "cmd", Geo.TermCmd),
                     ("PowerShell", "powershell", Geo.TermPs),
                     ("Bash", "bash", Geo.TermBash),
                 })
        {
            var item = new MenuItem { Header = label, Icon = MenuIcon.Create(geo) };
            string captured = variant;
            item.Click += (_, _) => CopyCommandRequested?.Invoke(captured);
            cmdMenu.Items.Add(item);
        }

        // 内核互斥组（FR-T08/T09/T10/T11：未运行=启动；运行中=停止+重启；远程整组置灰）
        _coreStart = new MenuItem { Header = L("tray.menu.core_start"), Icon = MenuIcon.Create(Geo.PlayFilled, filled: true) };
        _coreStart.Click += (_, _) => CoreStartRequested?.Invoke();
        _coreStop = new MenuItem { Header = L("tray.menu.core_stop"), Icon = MenuIcon.Create(Geo.StopFilled, filled: true) };
        _coreStop.Click += (_, _) => CoreStopRequested?.Invoke();
        _coreRestart = new MenuItem { Header = L("tray.menu.core_restart"), Icon = MenuIcon.Create(Geo.Refresh) };
        _coreRestart.Click += (_, _) => CoreRestartRequested?.Invoke();
        _coreItems = new List<MenuItem> { _coreStart, _coreStop, _coreRestart };

        var show = new MenuItem { Header = L("tray.menu.show_window"), Icon = MenuIcon.Create(Geo.Max) };
        show.Click += (_, _) => showMainWindow();
        // TL-09（BOSS 定值）：托盘菜单统一不带快捷键提示（原仅设置项带 Ctrl+, 显别扭），去掉 InputGesture
        var settings = new MenuItem
        {
            Header = settingsLabel ?? "设置…",
            Icon = MenuIcon.Create(Geo.Settings),
        };
        settings.Click += (_, _) => OpenSettingsRequested?.Invoke();
        var checkUpdate = new MenuItem { Header = checkUpdateLabel ?? "检查更新…", Icon = MenuIcon.Create(Geo.Download) };
        checkUpdate.Click += (_, _) => CheckUpdateRequested?.Invoke();
        var exit = new MenuItem { Header = L("tray.menu.exit"), Icon = MenuIcon.Create(Geo.Exit) };
        exit.Click += (_, _) => exitApp();

        _menu = new ContextMenu();
        _menu.Items.Add(_headItem);
        _menu.Items.Add(_modeRule);
        _menu.Items.Add(_modeGlobal);
        _menu.Items.Add(_modeDirect);
        _menu.Items.Add(new Separator());
        _menu.Items.Add(_systemProxyItem);
        _menu.Items.Add(tunMenu);
        _menu.Items.Add(cmdMenu);
        _menu.Items.Add(new Separator());
        _menu.Items.Add(_coreStart);
        _menu.Items.Add(_coreStop);
        _menu.Items.Add(_coreRestart);
        _menu.Items.Add(new Separator());
        _menu.Items.Add(show);
        _menu.Items.Add(settings);
        _menu.Items.Add(checkUpdate);
        _menu.Items.Add(new Separator());
        _menu.Items.Add(exit);
        _menu.Closed += (_, _) => _host.Hide();
        // TL-06：任务栏在底，菜单须向上弹、右缘对齐托盘图标（默认向下会弹出屏幕外/错位）
        _menu.Placement = PlacementMode.TopEdgeAlignedRight;
        // TL-07：host 失焦（点别处/切窗）即关菜单
        _host.Deactivated += (_, _) => _menu.Close();
    }

    /// <summary>取证入口：托盘菜单本体（真实打开状态下取弹出层根，VISUAL_ALIGN_PLAN §4.1）。</summary>
    internal ContextMenu DumpMenu => _menu;

    /// <summary>R3：优先查 Avalonia Strings（托盘菜单文案键，无 WPF 访问键残留），缺失回退 CoreL10n。
    /// 仅 5 个目标键 + tun_off 在 Avalonia 字典；其余 6 键（模式三 / 内核三）照旧走回退。</summary>
    private static string L(string key)
    {
        if (global::Avalonia.Application.Current is { } app
            && global::Avalonia.Controls.ResourceNodeExtensions.TryFindResource(app, key, null, out object? value)
            && value is string s)
        {
            return s;
        }

        return CoreL10n.T(key);
    }

    private static MenuItem ModeItem(string key, string tag, string geo, Action onClick)
    {
        var item = new MenuItem { Header = L(key), Tag = tag, ToggleType = MenuItemToggleType.Radio, Icon = MenuIcon.Create(geo) };
        item.Click += (_, _) => onClick();
        return item;
    }

    private static MenuItem TunItem(string label, bool isMips, string geo, Action onClick, bool filled = false)
    {
        var item = new MenuItem { Header = label, ToggleType = MenuItemToggleType.Radio, Icon = MenuIcon.Create(geo, filled) };
        if (isMips)
        {
            item.Classes.Add("mips-gate");
        }

        item.Click += (_, _) =>
        {
            if (item.IsEnabled)
            {
                onClick();
            }
        };
        return item;
    }

    /// <summary>系统代理菜单项勾选态外部同步（App 层状态回推，抑制回环）。</summary>
    public void SetSystemProxyChecked(bool enabled)
    {
        _suppressProxyToggle = true;
        try
        {
            _systemProxyItem.IsChecked = enabled;
        }
        finally
        {
            _suppressProxyToggle = false;
        }
    }

    private bool _suppressProxyToggle;

    /// <summary>状态 head 行（spec §5：运行中 · 当前节点 · 延迟；Avalonia Strings 两键）。</summary>
    public void SetTrayHead(bool isRunning, string nodeAndLatency, string runningLabel, string stoppedLabel) =>
        _headItem.Header = isRunning
            ? (nodeAndLatency.Length > 0 ? $"{runningLabel} · {nodeAndLatency}" : runningLabel)
            : stoppedLabel;

    /// <summary>模式三单选勾选同步（AppHost：模式变化回推；抑制回环走 Tag 比对）。</summary>
    public void SetModeChecked(string mode)
    {
        _modeRule.IsChecked = mode == "rule";
        _modeGlobal.IsChecked = mode == "global";
        _modeDirect.IsChecked = mode == "direct";
    }

    /// <summary>TUN 二级勾选与 mips 门槛（tunOn=false 时勾「关闭 TUN」；mips 按内核版本置灰）。</summary>
    public void SetTunMenuState(bool tunOn, string? stack, string? coreVersion)
    {
        bool mipsAllowed = Version.TryParse(coreVersion?.TrimStart('v', 'V'), out Version? parsed)
            && parsed is not null
            && parsed >= Version.Parse(MipsMinVersion);
        _tunMips.IsEnabled = mipsAllowed;
        _tunMips.IsVisible = !mipsAllowed;   // TL-30（BOSS 定值）：内核满足门槛时隐藏 mips，不满足才显示
        _tunOff.IsChecked = !tunOn;
        _tunSystem.IsChecked = tunOn && stack == "system";
        _tunGvisor.IsChecked = tunOn && stack == "gvisor";
        _tunMixed.IsChecked = tunOn && stack == "mixed";
        _tunMips.IsChecked = tunOn && stack == "mips";
    }

    /// <summary>内核互斥组（未运行=启动；运行中=停止+重启；远程目标整组置灰 FR-T11）。</summary>
    public void SetCoreMenuState(bool running, bool remoteDisabled)
    {
        _coreStart.IsVisible = !running;
        _coreStop.IsVisible = running;
        _coreRestart.IsVisible = running;
        foreach (MenuItem item in _coreItems)
        {
            item.IsEnabled = !remoteDisabled;
        }
    }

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
}

