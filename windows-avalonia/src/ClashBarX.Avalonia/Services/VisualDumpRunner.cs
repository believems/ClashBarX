using System.Diagnostics;
using System.IO;
using System.Text.Json;
using System.Text.Json.Nodes;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Controls.Documents;
using Avalonia.Controls.Presenters;
using Avalonia.Controls.Primitives;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Threading;
using Avalonia.VisualTree;
using ClashBarX.Avalonia.ViewModels;

namespace ClashBarX.Avalonia.Services;

/// <summary>
/// 应用内离屏取证入口（VISUAL_ALIGN_PLAN §4.1/§5.1）：CLASHBARX_VISUAL_DUMP 触发。
/// 遍历可视化树读渲染有效值（字号/字重/颜色取 TextElement 附加属性生效值，盒取 Bounds），
/// RenderTargetBitmap 逐面渲染（取证实例固定软件渲染，锁屏可用）。菜单在真实打开状态下
/// 取弹出层根。序列化走 Utf8JsonWriter/JsonNode.WriteTo（零反射，NativeAOT 可运行）。
/// 样式数据不依赖位图：某面渲染失败如实记录并继续。
/// </summary>
internal sealed class VisualDumpRunner
{
    private readonly AppHost _host;
    private readonly MainWindow _main;
    private readonly string _outDir;
    private readonly double _scale;
    private readonly string[] _themes;
    private readonly HashSet<string>? _filter;
    private readonly List<JsonObject> _surfaceRecords = new();
    private readonly List<string> _errors = new();
    private readonly List<JsonObject> _settleEvents = new();
    private DispatcherTimer? _readyTimer;
    private int _warmTick;
    private int _warmPhase = 5;   // 首个 tick 进 0（代理页）
    private bool _groupsOk, _rulesOk, _connOk, _logsOk, _quickOk;
    private int _peakConn, _peakLogs;
    private DateTimeOffset _startedUtc;
    private int _readyWaitMs;
    private bool _historySeeded;
    private ContextMenu? _openMenu;
    private MenuItem? _openSubmenu;
    private AboutWindow? _dumpAboutWindow;
    private SubscriptionMergeEditorWindow? _dumpMergeWindow;
    private List<ScrollViewer>? _fullPageExpanded;

    public VisualDumpRunner(AppHost host, MainWindow main)
    {
        _host = host;
        _main = main;
        _outDir = ForensicMode.DumpOutputDirectory!;
        _scale = ForensicMode.Scale;
        _themes = ForensicMode.Themes;
        _filter = ForensicMode.Surfaces is { } surfaces ? new HashSet<string>(surfaces) : null;
    }

    /// <summary>面清单（与原型 extract-styles.js 的 SURFACES 同名同原点口径；win-*-full 为整页长图）。</summary>
    private static readonly string[] AllSurfaces =
    {
        "titlebar", "tabs", "statusbar",
        "page-proxy", "page-rules", "page-conn", "page-logs", "page-net", "page-settings",
        "win-proxy", "win-rules", "win-conn", "win-logs", "win-net", "win-settings",
        "win-proxy-full", "win-net-full", "win-settings-full",
        "flyout-nodes", "flyout-hist",
        "menu-tray", "menu-tray-tun", "menu-tray-copy",
        "menu-node", "menu-sub", "menu-conn", "menu-log",
        "menu-copycmd", "menu-machine", "menu-app",
        "modal-about", "modal-merge",
    };

    public void Start()
    {
        _startedUtc = DateTimeOffset.UtcNow;
        Directory.CreateDirectory(_outDir);
        // 启动器清理残留取证实例的凭据（只认数据根内的 pidfile，不碰其他进程）
        try
        {
            File.WriteAllText(
                Path.Combine(Persistence.ClashBarXPaths.AppDataRoot(), "instance.pid"),
                Environment.ProcessId.ToString());
        }
        catch (IOException)
        {
        }

        FatalLog.Info($"visual-dump start out={_outDir} scale={_scale} themes={string.Join(",", _themes)}");
        _readyTimer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(500) };
        _readyTimer.Tick += (_, _) => CheckReady();
        _readyTimer.Start();
    }

    private void CheckReady()
    {
        _readyWaitMs += 500;
        _warmTick++;
        // 各页数据懒加载（tab 激活才刷新；快切列表仅弹层可见时同步）：就绪等待期轮巡六页
        // 每页驻留 2s，门项达标即锁存；快切列表走取证专用同步入口主动喂。
        if (_warmTick % 4 == 1)
        {
            _warmPhase = (_warmPhase + 1) % 6;
            _main.DumpTabs.SelectedIndex = _warmPhase;
        }

        if (_warmTick % 4 == 0)
        {
            _ = _host.DumpSyncFlyoutQuickNodesAsync();
        }

        _groupsOk |= (_host.DumpProxyPage?.Groups.Count ?? 0) > 0;
        _rulesOk |= (_host.DumpRulesPage?.Rows.Count ?? 0) > 0;
        int conn = _host.DumpConnectionsPage?.Connections.Count ?? 0;
        int logs = _host.DumpLogsPage?.DumpTotalLogCount ?? 0;
        _peakConn = Math.Max(_peakConn, conn);
        _peakLogs = Math.Max(_peakLogs, logs);
        _connOk |= conn >= 4;
        // §4.3/§14.8：logsPeak 稳定 ≥200（原 100 门过早锁存致 dump 时样本不足、峰值波动）
        _logsOk |= logs >= 200;
        _quickOk |= (_host.DumpFlyout?.QuickNodes.Count ?? 0) > 0;
        bool ready = _main.IsVisible
            && _host.DumpCoreReady
            && _host.DumpTrayMenu is not null
            && _groupsOk && _rulesOk && _connOk && _logsOk && _quickOk;
        if (ready)
        {
            _readyTimer!.Stop();
            _main.DumpTabs.SelectedIndex = 0;
            _ = RunAsync();
        }
        else if (_readyWaitMs >= 180_000)
        {
            _readyTimer!.Stop();
            _errors.Add($"ready-timeout: core={_host.DumpCoreReady} groups={_groupsOk} rules={_rulesOk} conn={_connOk}(peak={_peakConn}) logs={_logsOk}(peak={_peakLogs}) quick={_quickOk}");
            _main.DumpTabs.SelectedIndex = 0;
            _ = RunAsync();
        }
    }

    private async Task RunAsync()
    {
        try
        {
            // 测速一次：各分组延迟回填（占位节点测不通时如实显示）；整体封顶 60s
            if (_host.DumpProxyPage is { } page && page.TestAllGroupsCommand.CanExecute(null))
            {
                page.TestAllGroupsCommand.Execute(null);
                var sw = Stopwatch.StartNew();
                while (page.IsTestingAllGroupLatencies && sw.Elapsed.TotalSeconds < 60)
                {
                    await Task.Delay(300);
                }
            }

            await Task.Delay(800);
            SeedFlyoutHistory();

            // 原型默认态：首组展开、其余折叠（页卡数量由 fixture 组数决定，形态对齐原型）。
            // TL-70 应用默认改全收起后，取证须显式展开首组以对齐基线 group-card 形态。
            if (_host.DumpProxyPage is { } board)
            {
                if (board.Groups.Count > 0)
                {
                    board.Groups[0].IsExpanded = true;
                }
                for (int i = 1; i < board.Groups.Count; i++)
                {
                    board.Groups[i].IsExpanded = false;
                }
            }

            // E1/取证保真：采集期冻结 UI 数据刷新——连接/代理/规则轮询重建会回收行容器，
            // 把已打开的行右键菜单顶关（menu-conn/menu-log 整幅透明根因），亦破坏滚动/数据态稳定。
            _host.DumpFreezeUiRefresh = true;
            if (Environment.GetEnvironmentVariable("CLASHBARX_SETTLE_SELFTEST") == "1")
            {
                SelfTestPredicates();
            }

            // IL3HVE H6：toast 像素级取证（门内）——①日志页源过滤切 ClashBar 滤掉流量日志
            // ②触发 A 组失败后连拍 100ms×20 覆盖 toast 4s 存活期。产品路径零改动。
            if (AsyncFaultInjector.Has("toast-burst"))
            {
                if (_host.DumpLogsPage is { } logsPage)
                {
                    logsPage.IsClashBarSourceSelected = true;
                }

                await _host.TriggerAsyncFaultsForForensicAsync();
                for (int frame = 0; frame < 20; frame++)
                {
                    TryRender(_main, _themes[0], $"toast-burst-{frame:D2}");
                    await Task.Delay(100);
                }
            }

            // IL3K8F 真机判据（门内：ForensicMode 且 CLASHBARX_ASYNC_FAULT 含 mode-bind）：
            // 在跑 app 内走真实绑定回写路径——RadioButton TwoWay 写的就是 IsModeGlobal（经 Mode
            // setter），随后 dump 面看代理列表是否即时出现 GLOBAL。产品路径零改动。
            if (ForensicMode.IsVisualDump
                && (Environment.GetEnvironmentVariable("CLASHBARX_ASYNC_FAULT") ?? string.Empty)
                    .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                    .Contains("mode-bind", StringComparer.Ordinal)
                && _host.DumpProxyPage is { } modePage)
            {
                modePage.IsModeGlobal = true;
                await Task.Delay(300);
                // 触发当下即渲染＋留痕：轮询每 4s 以核心快照 ApplyMode 可能刷回，故不等主题采集时点
                FatalLog.Info($"[mode-bind] mode={modePage.Mode} groups={modePage.Groups.Count} "
                    + $"global={modePage.Groups.Any(g => g.Name == "GLOBAL")}");
                TryRender(_main, _themes[0], "mode-bind-proxy");
            }

            foreach (string theme in _themes)
            {
                await CaptureThemeAsync(theme);
            }
        }
        catch (Exception ex)
        {
            _errors.Add("run: " + ex);
            FatalLog.Report("VisualDump", ex);
        }
        finally
        {
            _host.DumpFreezeUiRefresh = false;
            FatalLog.Info("dump-finalize begin");
            WriteManifest();
            FatalLog.Info("dump-finalize manifest written");
            WriteSettleSummary();
            FatalLog.Info("dump-finalize settle-summary written");
            FatalLog.Info($"visual-dump done errors={_errors.Count}");
            if (Application.Current?.ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop)
            {
                Environment.ExitCode = _errors.Count > 0 ? 1 : 0;
                desktop.Shutdown();
                FatalLog.Info("dump-finalize shutdown called");
            }
        }
    }

    /// <summary>历史页签数据态：离线制造四条代表事件（切换/守护/测速优选），与原型四行同构。</summary>
    private void SeedFlyoutHistory()
    {
        if (_historySeeded || _host.DumpFlyout is not { } flyout || flyout.HistoryItems.Count >= 4)
        {
            return;
        }

        _historySeeded = true;
        flyout.PushHistory(new FlyHistoryItemViewModel(Geo.Gauge, "测速优选 · 香港 aw2", "延迟 120ms · 全组 12 节点", "12:31"));
        flyout.PushHistory(new FlyHistoryItemViewModel(Geo.Shield, "日本东京 IPLC ← 香港 aw2", "守护自愈 · 52 秒恢复", "12:26"));
        flyout.PushHistory(new FlyHistoryItemViewModel(Geo.Swap, "香港 aw2 ← 日本东京 IPLC", "手动切换", "12:14"));
        flyout.PushHistory(new FlyHistoryItemViewModel(Geo.Gauge, "测速优选 · 香港 IEPL 03", "延迟 128ms · 全组 12 节点", "12:02"));
    }

    private async Task CaptureThemeAsync(string theme)
    {
        AppearanceManager.ApplyTheme(theme == "dark" ? AppAppearanceMode.Dark : AppAppearanceMode.Light);
        // TL-111：主题刷过渡（120ms）收敛改条件等待——代表文本色连续两拍稳定且非纯黑，替代固定 450ms。
        Color last = Colors.Black;
        await SettleAsync("theme", () =>
        {
            Color cur = RepresentativeTextColor(_main);
            bool stable = cur == last && cur != Colors.Black;
            last = cur;
            return stable;
        });
        await WaitFramesAsync(2);

        var surfaces = new JsonObject();
        foreach (string key in AllSurfaces)
        {
            if (_filter is not null && !_filter.Contains(key))
            {
                continue;
            }

            var sw = Stopwatch.StartNew();
            string? error = null;
            ScrollState[] scrolls = Array.Empty<ScrollState>();
            try
            {
                (Control? root, Visual? scope) = await PrepareSurfaceAsync(key);
                if (root is null)
                {
                    error = "root not found";
                }
                else
                {
                    Visual scrollScope = scope ?? root;
                    ZeroScrolls(scrollScope);
                    await WaitFramesAsync(2);
                    scrolls = ReadScrolls(scrollScope);
                    // E3：整页面强制把窗框 arrange 到内容全高——取证窗实际高度受平台/屏幕夹取（钉 915），
                    // 显式 _main.Height 不生效致 ScrollViewer 负偏移、内容底被截。手动 arrange 窗框子树
                    // 脱离平台窗尺寸，使 dump 元素坐标与截图同处全高布局（采集/渲染同步无 await，布局不被重排）。
                    if (key.EndsWith("-full", StringComparison.Ordinal))
                    {
                        ForceFullPageArrange(root);
                    }

                    surfaces[key] = CollectSurface(root, OriginFor(key, root));
                    TryRender(root, theme, key);
                }
            }
            catch (Exception ex)
            {
                error = ex.ToString();
                _errors.Add($"{theme}/{key}: {ex.Message}");
                FatalLog.Report($"VisualDump {theme}/{key}", ex);
            }
            finally
            {
                await CleanupSurfaceAsync(key);
            }

            _surfaceRecords.Add(new JsonObject
            {
                ["surface"] = key,
                ["theme"] = theme,
                ["ok"] = error is null,
                ["error"] = error,
                ["elapsedMs"] = (int)sw.ElapsedMilliseconds,
                ["scrolls"] = new JsonArray(scrolls.Select(s => (JsonNode)new JsonObject
                {
                    ["name"] = s.Name,
                    ["offsetX"] = s.OffsetX,
                    ["offsetY"] = s.OffsetY,
                }).ToArray()),
            });
        }

        var doc = new JsonObject
        {
            ["meta"] = BuildMeta(theme),
            ["surfaces"] = surfaces,
        };
        string path = Path.Combine(_outDir, "dump", $"{theme}.json");
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        await using var stream = File.Create(path);
        await using var writer = new Utf8JsonWriter(stream, new JsonWriterOptions { Indented = true });
        doc.WriteTo(writer);
        await writer.FlushAsync();
    }

    private JsonObject BuildMeta(string theme)
    {
        (JsonObject ports, string fixture, string commit) = ReadFixtureMeta();
        return new JsonObject
        {
            ["commit"] = commit,
            ["theme"] = theme,
            ["scale"] = _scale,
            ["window"] = new JsonArray(880, 600),
            ["fixture"] = fixture,
            ["aot"] = !System.Runtime.CompilerServices.RuntimeFeature.IsDynamicCodeSupported,
            ["ports"] = ports,
            ["mutexSuffix"] = Interop.SingleInstanceGuard.ShortPathHash(Persistence.ClashBarXPaths.AppDataRoot()),
            ["dataState"] = new JsonObject
            {
                ["core"] = _host.DumpCoreReady ? "running" : "stopped",
                ["nodes"] = ReadFixtureNodeCount(),
                ["groups"] = _host.DumpProxyPage?.Groups.Count ?? 0,
                ["subscriptions"] = _main.DumpConfigFilesBox.ItemCount,
                ["connections"] = Math.Max(_peakConn, _host.DumpConnectionsPage?.Connections.Count ?? 0),
                ["logs"] = Math.Max(_peakLogs, _host.DumpLogsPage?.DumpTotalLogCount ?? 0),
            },
        };
    }

    /// <summary>配置级节点总数（fixture 物化清单；代理页组内成员有跨组重复，不能当节点数）。</summary>
    private static int ReadFixtureNodeCount()
    {
        try
        {
            string metaPath = Path.Combine(Persistence.ClashBarXPaths.AppDataRoot(), "fixture-meta.json");
            if (File.Exists(metaPath) && JsonNode.Parse(File.ReadAllText(metaPath)) is JsonObject meta
                && meta["counts"]?["nodes"]?.GetValue<int>() is int n)
            {
                return n;
            }
        }
        catch (Exception)
        {
            // 清单缺失时回落 0，如实记录
        }

        return 0;
    }

    private (JsonObject Ports, string Fixture, string Commit) ReadFixtureMeta()
    {
        string commit = Environment.GetEnvironmentVariable("CLASHBARX_VISUAL_COMMIT") is { Length: > 0 } c
            ? c
            : "unknown";
        string fixture = Path.GetFileName(Persistence.ClashBarXPaths.AppDataRoot());
        var ports = new JsonObject();
        try
        {
            string metaPath = Path.Combine(Persistence.ClashBarXPaths.AppDataRoot(), "fixture-meta.json");
            if (File.Exists(metaPath) && JsonNode.Parse(File.ReadAllText(metaPath)) is JsonObject meta)
            {
                if (meta["ports"] is JsonObject p)
                {
                    ports = (JsonObject)p.DeepClone();
                }

                if (meta["fixture"]?.GetValue<string>() is { Length: > 0 } f)
                {
                    fixture = f;
                }
            }
        }
        catch (Exception ex)
        {
            _errors.Add("fixture-meta: " + ex.Message);
        }

        return (ports, fixture, commit);
    }

    // ---- 面状态准备（返回 面根 与 滚动归零作用域） ----

    private async Task<(Control? Root, Visual? Scope)> PrepareSurfaceAsync(string key)
    {
        switch (key)
        {
            case "titlebar":
                await ShowPageAsync(0);
                return (_main.DumpTitleBar, _main);
            case "tabs":
                await ShowPageAsync(0);
                return (FindTabStrip(), _main);
            case "statusbar":
                await ShowPageAsync(0);
                return (_main.DumpStatusBar, _main);
            case "page-proxy":
                await ShowPageAsync(0);
                return (_main.DumpProxyPageRoot, _main);
            case "page-rules":
                await ShowPageAsync(1);
                return (_main.DumpRulesPageRoot, _main);
            case "page-conn":
                await ShowPageAsync(2);
                return (_main.DumpConnectionsPageRoot, _main);
            case "page-logs":
                await ShowPageAsync(3);
                return (_main.DumpLogsPageRoot, _main);
            case "page-net":
                await ShowPageAsync(4);
                return (_main.DumpNetworkPageRoot, _main);
            case "page-settings":
                await ShowPageAsync(5);
                return (_main.DumpSettingsRoot, _main);
            case "win-proxy":
            case "win-rules":
            case "win-conn":
            case "win-logs":
            case "win-net":
            case "win-settings":
                await ShowPageAsync(PageIndex(key["win-".Length..]));
                return (_main.DumpWindowFrame, _main);
            case "win-proxy-full":
            case "win-net-full":
            case "win-settings-full":
                return await PrepareFullPageAsync(key);
            case "flyout-nodes":
            case "flyout-hist":
                return await PrepareFlyoutAsync(key == "flyout-nodes");
            case "menu-tray":
                return await PrepareTrayMenuAsync(submenu: null);
            case "menu-tray-tun":
                return await PrepareTrayMenuAsync(submenu: 0);
            case "menu-tray-copy":
                return await PrepareTrayMenuAsync(submenu: 1);
            case "menu-node":
                return await PrepareRowMenuAsync(0);
            case "menu-sub":
                return await PrepareSubmenuAsync();
            case "menu-conn":
                return await PrepareRowMenuAsync(2);
            case "menu-log":
                return await PrepareRowMenuAsync(3);
            case "menu-copycmd":
                await ShowPageAsync(0);   // 按钮须在当前页可视化树内，ContextMenu.Open 才认附着控件
                _main.PrepareCopyCommandMenuForDump();   // E5：执行与点击同款的三项 Header 赋值
                return await OpenButtonMenuAsync(_main.DumpCopyCommandButton);
            case "menu-machine":
                await ShowPageAsync(0);
                return await OpenButtonMenuAsync(_main.DumpMachineBtn);
            case "menu-app":
                await ShowPageAsync(0);
                return await OpenButtonMenuAsync(_main.DumpAppMenuButton);
            case "modal-about":
                return await PrepareAboutAsync();
            case "modal-merge":
                return await PrepareMergeAsync();
            default:
                return (null, null);
        }
    }

    private static int PageIndex(string page) => page switch
    {
        "proxy" => 0,
        "rules" => 1,
        "conn" => 2,
        "logs" => 3,
        "net" => 4,
        "settings" => 5,
        _ => 0,
    };

    /// <summary>主窗内各面原点=主窗（原型 origin=#mainWin）；独立弹层/窗原点=自身根。</summary>
    private Visual OriginFor(string key, Control root) =>
        key.StartsWith("page-", StringComparison.Ordinal)
        || key is "titlebar" or "tabs" or "statusbar"
        || (key.StartsWith("win-", StringComparison.Ordinal) && !key.EndsWith("-full", StringComparison.Ordinal))
            ? _main
            : root;

    private async Task ShowPageAsync(int index)
    {
        if (_main.DumpTabs.SelectedIndex != index)
        {
            _main.DumpTabs.SelectedIndex = index;
        }

        await WaitFramesAsync(2);
    }

    private Border? FindTabStrip()
    {
        // TabControl 模板：DockPanel 顶部 Border 承载 PART_ItemsPresenter（页签条）
        ItemsPresenter? presenter = _main.DumpTabs.GetVisualDescendants()
            .OfType<ItemsPresenter>().FirstOrDefault(p => p.Name == "PART_ItemsPresenter");
        return presenter?.GetVisualAncestors().OfType<Border>().FirstOrDefault();
    }

    private ScrollViewer? FindContentScroll() =>
        _main.DumpTabs.GetVisualDescendants().OfType<ScrollViewer>()
            .FirstOrDefault(s => s.GetVisualDescendants().OfType<ContentPresenter>()
                .Any(p => p.Name == "PART_SelectedContentHost"));

    /// <summary>整页长图（原型 win-*&full=1 同语义：整窗高度随内容）：内容 ScrollViewer 临时
    /// 展开到页根期望高、主窗临时增高，渲染整窗根（渲染后恢复；不脱离可视化树）。</summary>
    private async Task<(Control? Root, Visual? Scope)> PrepareFullPageAsync(string key)
    {
        string page = key["win-".Length..^"-full".Length];
        await ShowPageAsync(PageIndex(page));
        Control pageRoot = page switch
        {
            "proxy" => _main.DumpProxyPageRoot,
            "net" => _main.DumpNetworkPageRoot,
            _ => _main.DumpSettingsRoot,
        };

        var expanded = new List<ScrollViewer>();
        ScrollViewer? outer = FindContentScroll();
        if (outer is not null)
        {
            expanded.Add(outer);
        }

        // 网络/设置页自带页级 ScrollViewer（页根是其内容）
        ScrollViewer? inner = pageRoot.GetVisualAncestors().OfType<ScrollViewer>().FirstOrDefault();
        if (inner is not null && inner != outer)
        {
            expanded.Add(inner);
        }

        foreach (ScrollViewer sv in expanded)
        {
            sv.VerticalScrollBarVisibility = ScrollBarVisibility.Disabled;
        }

        await WaitFramesAsync(2);
        double width = pageRoot.Bounds.Width > 0 ? pageRoot.Bounds.Width : 838;
        pageRoot.Measure(new Size(width, double.PositiveInfinity));
        // E3：整页全高不能只信 DesiredSize（虚拟化/约束会少报）——取期望高与子树实际延展底的较大者，
        // 保证 rootBox 高 ≥ 元素最低缘。先按期望高展开 ScrollViewer，再读回实际延展补差。
        double height = Math.Ceiling(pageRoot.DesiredSize.Height) + 60;
        foreach (ScrollViewer sv in expanded)
        {
            sv.Height = height;
        }

        _fullPageExpanded = expanded;
        _fullPageOriginalHeight = _main.Height;
        _main.Height = 44 + 41 + height + 32 + 2;
        await WaitFramesAsync(4);
        // E3①：迭代展开补差（超大视口 probe 方案经 after 实证坐标换算异常产负 Height，弃用；
        // 迭代版不报错但可能少报致底部截断，截断残余项如实列回执）。
        for (int i = 0; i < 4; i++)
        {
            double extent = ContentExtent(pageRoot);
            if (extent + 60 <= height)
            {
                break;
            }

            height = Math.Ceiling(extent) + 60;
            foreach (ScrollViewer sv in expanded)
            {
                sv.Height = height;
            }

            _main.Height = 44 + 41 + height + 32 + 2;
            await WaitFramesAsync(4);
        }

        return (_main.DumpWindowFrame, _main);
    }

    /// <summary>E3：把窗框强制 Measure/Arrange 到期望全高（脱离平台窗被夹取的实际尺寸）。
    /// 须在 CollectSurface/TryRender 前紧邻调用，其间无 await——否则布局被调度器按实际窗高重排回截断态。</summary>
    private static void ForceFullPageArrange(Control frame)
    {
        double w = frame.Bounds.Width > 0 ? frame.Bounds.Width : 880;
        frame.Measure(new Size(w, double.PositiveInfinity));
        double h = Math.Ceiling(frame.DesiredSize.Height);
        frame.Arrange(new Rect(0, 0, w, h));
    }

    private double _fullPageOriginalHeight = 600;

    private async Task<(Control? Root, Visual? Scope)> PrepareFlyoutAsync(bool nodesPane)
    {
        if (_host.DumpFlyoutWindow is not { } window || _host.DumpFlyout is not { } vm)
        {
            return (null, null);
        }

        vm.IsNodesPane = nodesPane;
        window.ShowFlyout();
        await SettleAsync("flyout", () => OpenAndResolved(window.DumpShell));
        return (window.DumpShell, window);
    }

    private async Task<(Control? Root, Visual? Scope)> PrepareTrayMenuAsync(int? submenu)
    {
        if (_host.DumpTrayMenu is not { } tray)
        {
            return (null, null);
        }

        tray.ShowAt(300, 300);
        await SettleAsync("tray-menu", () => OpenAndResolved(tray.DumpMenu));
        _openMenu = tray.DumpMenu;
        if (submenu is not { } index)
        {
            return (tray.DumpMenu, tray.DumpMenu);
        }

        MenuItem? parent = tray.DumpMenu.Items.OfType<MenuItem>().Where(m => m.Items.Count > 0).ElementAtOrDefault(index);
        if (parent is null)
        {
            return (null, null);
        }

        parent.IsSubMenuOpen = true;
        _openSubmenu = parent;
        await SettleAsync("tray-submenu", () =>
        {
            Popup? p = parent.GetVisualDescendants().OfType<Popup>().FirstOrDefault(x => x.Name == "PART_Popup");
            return p?.Child is Control c && OpenAndResolved(c);
        });
        Popup? popup = parent.GetVisualDescendants().OfType<Popup>().FirstOrDefault(p => p.Name == "PART_Popup");
        Control? subRoot = popup?.Child as Control;
        return (subRoot, subRoot);
    }

    private async Task<(Control? Root, Visual? Scope)> PrepareRowMenuAsync(int pageIndex)
    {
        await ShowPageAsync(pageIndex);
        await WaitFramesAsync(2);
        Control? container = pageIndex switch
        {
            0 => _main.DumpProxyPageRoot.GetVisualDescendants().OfType<ListBoxItem>()
                .FirstOrDefault(i => i.DataContext is ProxyNodeViewModel && i.ContextMenu is not null && i.IsVisible),
            2 => _main.DumpConnectionsPageRoot.GetVisualDescendants().OfType<ContentPresenter>()
                .FirstOrDefault(i => i.DataContext is ConnectionRowViewModel && i.ContextMenu is not null && i.IsVisible),
            _ => _main.DumpLogsPageRoot.GetVisualDescendants().OfType<ContentPresenter>()
                .FirstOrDefault(i => i.DataContext is LogEntryViewModel && i.ContextMenu is not null && i.IsVisible),
        };
        if (container?.ContextMenu is not { } menu)
        {
            return (null, null);
        }

        menu.Open(container);
        _openMenu = menu;
        await WaitMenuBoundsAsync(menu);
        return (menu, menu);
    }

    private async Task<(Control? Root, Visual? Scope)> PrepareSubmenuAsync()
    {
        await ShowPageAsync(4);   // 订阅列表在网络页；容器须在树内菜单才认附着控件
        await WaitFramesAsync(2);
        if (_main.DumpConfigFilesBox.ItemCount == 0
            || _main.DumpConfigFilesBox.Items[0] is not ListBoxItem item
            || item.ContextMenu is not { } menu)
        {
            return (null, null);
        }

        menu.Open(item);
        _openMenu = menu;
        await WaitMenuBoundsAsync(menu);
        return (menu, menu);
    }

    private async Task<(Control? Root, Visual? Scope)> OpenButtonMenuAsync(Button button)
    {
        if (button.ContextMenu is not { } menu)
        {
            return (null, null);
        }

        menu.Open(button);
        _openMenu = menu;
        await WaitMenuBoundsAsync(menu);
        return (menu, menu);
    }

    /// <summary>弹出层布局收敛等待：Bounds 非空才算开成；一次重开重试（主题切换后模板重建偶发空窗）。</summary>
    private async Task WaitMenuBoundsAsync(ContextMenu menu)
    {
        for (int attempt = 0; attempt < 2; attempt++)
        {
            // TL-112：首开偶发空窗（主题切换后模板重建）由重开重试兜底——attempt0 超时仅遥测不记 fatal，
            // 末次 attempt 仍超时才记错→门禁 FAIL；先让两帧布局再判，减少首开误超时。
            await WaitFramesAsync(2);
            await SettleAsync($"menu-bounds#{attempt}", () => OpenAndResolved(menu), failOnTimeout: attempt == 1);
            if (menu.Bounds.Width > 0)
            {
                return;
            }

            menu.Close();
            await WaitFramesAsync(2);
            menu.Open();
        }
    }

    private async Task<(Control? Root, Visual? Scope)> PrepareAboutAsync()
    {
        AboutWindow window = AboutWindow.CreateForDump(
            typeof(AppHost).Assembly.GetName().Version?.ToString(3) ?? "0.0.1",
            _host.DumpCoreVersion,
            _host.DumpSelectedConfigName ?? string.Empty,
            Persistence.ClashBarXPaths.AppDataRoot());
        window.Show(_main);
        await SettleAsync("about", () => OpenAndResolved(window.DumpRoot));
        _dumpAboutWindow = window;
        return (window.DumpRoot, window);
    }

    private async Task<(Control? Root, Visual? Scope)> PrepareMergeAsync()
    {
        if (_host.DumpMergeEditor is not { } editor
            || _host.DumpSelectedConfigName is not { Length: > 0 } configName
            || !editor.OpenFor(configName))
        {
            return (null, null);
        }

        var window = new SubscriptionMergeEditorWindow();
        window.Closed += (_, _) => editor.Close();
        window.OpenFor(editor, configName);   // OpenFor 内含 Show+Activate
        // TL-111：条件等待编辑区文本资源解析（治本，替代 TL-110 固定加大延时）；超时显式记错→门禁 FAIL。
        await SettleAsync("merge", () => OpenAndResolved(window.DumpRoot));
        _dumpMergeWindow = window;
        return (window.DumpRoot, window);
    }

    private async Task CleanupSurfaceAsync(string key)
    {
        try
        {
            if (_openSubmenu is { } submenu)
            {
                submenu.IsSubMenuOpen = false;
                _openSubmenu = null;
            }

            if (_openMenu is { } menu)
            {
                menu.Close();
                _openMenu = null;
            }

            switch (key)
            {
                case "flyout-nodes":
                case "flyout-hist":
                    _host.DumpFlyoutWindow?.HideFlyout();
                    break;
                case "modal-about":
                    _dumpAboutWindow?.Close();
                    _dumpAboutWindow = null;
                    break;
                case "modal-merge":
                    _dumpMergeWindow?.Close();
                    _dumpMergeWindow = null;
                    break;
            }

            if (_fullPageExpanded is { } expanded)
            {
                foreach (ScrollViewer sv in expanded)
                {
                    sv.Height = double.NaN;
                    sv.VerticalScrollBarVisibility = ScrollBarVisibility.Auto;
                }

                _fullPageExpanded = null;
                _main.Height = _fullPageOriginalHeight;
            }

            await WaitFramesAsync(1);
        }
        catch (Exception ex)
        {
            _errors.Add($"cleanup {key}: {ex.Message}");
        }
    }

    // ---- 滚动归零与读回校验 ----

    private readonly record struct ScrollState(string Name, double OffsetX, double OffsetY);

    private static void ZeroScrolls(Visual root)
    {
        foreach (ScrollViewer sv in root.GetVisualDescendants().OfType<ScrollViewer>())
        {
            sv.Offset = new Vector(0, 0);
        }
    }

    private static ScrollState[] ReadScrolls(Visual root) =>
        root.GetVisualDescendants().OfType<ScrollViewer>()
            .Select(sv => new ScrollState(sv.Name ?? sv.GetType().Name, sv.Offset.X, sv.Offset.Y))
            .ToArray();

    private static async Task WaitFramesAsync(int frames)
    {
        for (int i = 0; i < frames; i++)
        {
            await Dispatcher.UIThread.InvokeAsync(() => { }, DispatcherPriority.Render);
        }
    }

    /// <summary>TL-111 治本／TL-112 遥测入库：条件等待——轮询可观测终值判据直到成立，超时上限 3s；
    /// 超时显式记错（_errors→ExitCode1→门禁 FAIL），不得静默继续、不得以加大固定延时为唯一手段。
    /// 每次等待（含超时）记入 _settleEvents→settle-summary.json 入库＋console→collect-log，供离线复核。</summary>
    private async Task SettleAsync(string what, Func<bool> ready, int timeoutMs = 3000, bool failOnTimeout = true)
    {
        var sw = Stopwatch.StartNew();
        bool initial = ready();
        while (!ready())
        {
            if (sw.ElapsedMilliseconds >= timeoutMs)
            {
                RecordSettle(what, initial, timeoutMs, true);
                if (failOnTimeout)
                {
                    _errors.Add($"{what}: settle-timeout {timeoutMs}ms (observable terminal value not reached)");
                    FatalLog.Report($"VisualDump settle {what}", new TimeoutException($"{what} not settled within {timeoutMs}ms"));
                }

                return;
            }

            await WaitFramesAsync(1);
            await Task.Delay(25);
        }

        RecordSettle(what, initial, sw.ElapsedMilliseconds, false);
    }

    private void RecordSettle(string what, bool initial, long ms, bool timeout)
    {
        _settleEvents.Add(new JsonObject
        {
            ["what"] = what,
            ["initial"] = initial,
            ["ms"] = ms,
            ["timeout"] = timeout,
        });
        string line = $"settle {what}: initial={initial} ms={ms} timeout={timeout}";
        FatalLog.Info(line);
        Console.WriteLine(line);
    }

    /// <summary>TL-112 遥测入库：每等待点汇总（count/initialFalse/maxMs/timeouts）＋原始事件，
    /// 写 _outDir/settle-summary.json（collect 复制入 runs/after）。</summary>
    private void WriteSettleSummary()
    {
        try
        {
            var byWhat = new JsonObject();
            foreach (JsonObject e in _settleEvents)
            {
                string what = e["what"]!.GetValue<string>();
                if (byWhat[what] is not JsonObject agg)
                {
                    // TL-112 根因修：maxMs 须 0L（long）——JsonValue<int>.GetValue<long>() 抛
                    // InvalidOperationException 曾中断 finally 致 Shutdown 未执行、app 不退出。
                    agg = new JsonObject { ["count"] = 0, ["initialFalse"] = 0, ["maxMs"] = 0L, ["timeouts"] = 0 };
                    byWhat[what] = agg;
                }

                agg["count"] = agg["count"]!.GetValue<int>() + 1;
                if (!e["initial"]!.GetValue<bool>())
                {
                    agg["initialFalse"] = agg["initialFalse"]!.GetValue<int>() + 1;
                }

                long ms = e["ms"]!.GetValue<long>();
                if (ms > agg["maxMs"]!.GetValue<long>())
                {
                    agg["maxMs"] = ms;
                }

                if (e["timeout"]!.GetValue<bool>())
                {
                    agg["timeouts"] = agg["timeouts"]!.GetValue<int>() + 1;
                }
            }

            var events = new JsonArray();
            foreach (JsonObject e in _settleEvents)
            {
                events.Add((JsonNode)e);   // 非泛型重载，避 IL3050/IL2026（AOT/trim）
            }

            var summary = new JsonObject { ["byWhat"] = byWhat, ["events"] = events };
            File.WriteAllText(Path.Combine(_outDir, "settle-summary.json"), summary.ToJsonString());
        }
        catch (Exception ex)
        {
            // 遥测失败不阻断 dump 退出（记错→门禁 FAIL），避免 finally 中断致 app 滞留
            _errors.Add("settle-summary: " + ex.Message);
            FatalLog.Report("VisualDump settle-summary", ex);
        }
    }

    /// <summary>TL-112 边界①：有效可见性沿祖先链（局部 IsVisible 不含折叠祖先）；折叠子树不计入判据。</summary>
    private static bool IsEffectivelyVisible(Visual v)
    {
        for (Visual? cur = v; cur is not null; cur = cur.GetVisualParent())
        {
            if (cur is Control c && !c.IsVisible)
            {
                return false;
            }
        }

        return true;
    }

    /// <summary>TL-112 边界④：未解析回落值语义判定（可配置例外 LegitimatePureBlack），非绝对 Colors.Black。</summary>
    private static readonly Color UnresolvedFallbackColor = Colors.Black;
    private static readonly HashSet<Color> LegitimatePureBlack = new();

    /// <summary>TL-112 边界③：判「已解析」而非「必须 Solid」——非 Solid 合法画刷（渐变/图刷）放行。</summary>
    private static bool BrushResolved(IBrush? brush)
    {
        if (brush is null)
        {
            return false;
        }

        if (brush is SolidColorBrush sb && sb.Color == UnresolvedFallbackColor && !LegitimatePureBlack.Contains(sb.Color))
        {
            return false;
        }

        return true;
    }

    /// <summary>TL-112 边界②：可见文本控件 Foreground 全部已解析即真；无可见文本控件亦真
    /// （无文本面由 OpenAndResolved 的 Bounds+附着 等价终值兜底，不因 n==0 超时）。</summary>
    private static bool TextBrushesResolved(Visual root)
    {
        foreach (Visual v in root.GetVisualDescendants())
        {
            if (v is not (TextBlock or TextBox or MenuItem))
            {
                continue;
            }

            if (!IsEffectivelyVisible(v))
            {
                continue;
            }

            IBrush? fg = v switch
            {
                TextBlock tb => tb.Foreground,
                TextBox tx => tx.Foreground,
                MenuItem mi => mi.Foreground,
                _ => null,
            };
            if (!BrushResolved(fg))
            {
                return false;
            }
        }

        return true;
    }

    /// <summary>TL-112：开成＝Bounds 非空＋视觉树已附着/模板就绪；有文本面再要求文本资源解析，
    /// 无文本面以 Bounds+附着 为等价可观测终值（边界②）。</summary>
    private static bool OpenAndResolved(Control root) =>
        root.Bounds.Width > 0 && root.Bounds.Height > 0
        && root.GetVisualDescendants().Any()
        && TextBrushesResolved(root);

    /// <summary>TL-112 边界证据自测（CLASHBARX_SETTLE_SELFTEST=1）：折叠容器内文本/无文本面/非 Solid 画刷
    /// 三边界＋未解析对照，构造真实控件验证判据不误超时；结果 console→collect-log 入库。</summary>
    private void SelfTestPredicates()
    {
        var collapsedChild = new TextBlock { Foreground = new SolidColorBrush(Colors.Black) };
        var collapsedParent = new StackPanel { IsVisible = false, Children = { collapsedChild } };
        var visibleOk = new TextBlock { Foreground = new SolidColorBrush(Color.FromRgb(27, 27, 27)) };
        var root1 = new StackPanel { Children = { collapsedParent, visibleOk } };
        bool collapsedIgnored = TextBrushesResolved(root1);

        var root2 = new Border { Width = 10, Height = 10, Child = new global::Avalonia.Controls.Shapes.Path() };
        root2.Measure(new Size(10, 10));
        root2.Arrange(new Rect(0, 0, 10, 10));
        bool textlessOk = OpenAndResolved(root2);

        var grad = new TextBlock
        {
            Foreground = new LinearGradientBrush
            {
                StartPoint = new RelativePoint(0, 0, RelativeUnit.Relative),
                EndPoint = new RelativePoint(1, 0, RelativeUnit.Relative),
                GradientStops = { new GradientStop(Colors.Red, 0), new GradientStop(Colors.Blue, 1) },
            },
        };
        var root3 = new StackPanel { Children = { grad } };
        bool nonsolidOk = TextBrushesResolved(root3);

        var root4 = new StackPanel { Children = { new TextBlock { Foreground = new SolidColorBrush(Colors.Black) } } };
        bool unresolvedDetected = !TextBrushesResolved(root4);

        bool pass = collapsedIgnored && textlessOk && nonsolidOk && unresolvedDetected;
        string line = $"settle-selftest collapsed-ignored={collapsedIgnored} textless-ok={textlessOk} nonsolid-ok={nonsolidOk} unresolved-detected={unresolvedDetected} => {(pass ? "PASS" : "FAIL")}";
        Console.WriteLine(line);
        FatalLog.Info(line);
        if (!pass)
        {
            _errors.Add("settle-selftest: boundary predicate FAIL");
        }
    }

    /// <summary>TL-111：代表文本色（首个有效可见 TextBlock 解析色），供主题刷过渡收敛判据。</summary>
    private static Color RepresentativeTextColor(Visual root)
    {
        foreach (Visual v in root.GetVisualDescendants())
        {
            if (v is TextBlock tb && IsEffectivelyVisible(v) && tb.Foreground is SolidColorBrush sb)
            {
                return sb.Color;
            }
        }

        return Colors.Black;
    }

    // ---- 有效值采集 ----

    private JsonObject CollectSurface(Control root, Visual origin)
    {
        var elements = new JsonArray();
        Collect(root, origin, elements);
        Point rootPos = root.TranslatePoint(new Point(0, 0), origin) ?? default;
        double h = root.Bounds.Height;
        // E3 自检①：rootBox 高 ≥ 该面元素最低缘（整页按无限高测量后的全高）；不足则补到内容延展。
        // 与 TryRender 同口径（ContentExtent + 20 渲染余量），保证截图高 = rootBox 高×倍率（E3②）。
        double extent = ContentExtent(root);
        if (extent + 20 > h)
        {
            h = Math.Ceiling(extent) + 20;
        }

        return new JsonObject
        {
            ["origin"] = origin is MainWindow ? "MainWindow" : origin.GetType().Name,
            ["rootBox"] = new JsonArray(R05(rootPos.X), R05(rootPos.Y), R05(root.Bounds.Width), R05(h)),
            ["elements"] = elements,
        };
    }

    /// <summary>E3：子树实际内容延展底（相对 root），取可见控件最低缘的最大值。</summary>
    private static double ContentExtent(Control root)
    {
        double max = 0;
        foreach (Control d in root.GetVisualDescendants().OfType<Control>())
        {
            if (!d.IsVisible || d.Bounds.Height <= 0)
            {
                continue;
            }

            Point p = d.TranslatePoint(new Point(0, d.Bounds.Height), root) ?? default;
            if (p.Y > max)
            {
                max = p.Y;
            }
        }

        return max;
    }

    private static void Collect(Visual visual, Visual origin, JsonArray elements)
    {
        if (visual is Control c)
        {
            if (!c.IsVisible || c.Opacity <= 0 || (c.Bounds.Width <= 0 && c.Bounds.Height <= 0))
            {
                return;
            }

            elements.Add((JsonNode)Record(c, origin));
        }

        foreach (Visual child in visual.GetVisualChildren())
        {
            Collect(child, origin, elements);
        }
    }

    private static JsonObject Record(Control c, Visual origin)
    {
        Point pos = c.TranslatePoint(new Point(0, 0), origin) ?? default;
        var classes = c.Classes.Where(x => !x.StartsWith(':')).ToList();
        var state = c.Classes.Where(x => x.StartsWith(':')).Select(x => x[1..]).ToList();
        if (!c.IsEnabled)
        {
            state.Add("disabled");
        }

        return new JsonObject
        {
            ["id"] = c.Name ?? string.Empty,
            ["aid"] = AutomationProperties.GetAutomationId(c) ?? string.Empty,
            ["type"] = c.GetType().Name,
            ["classes"] = string.Join(' ', classes),
            ["b"] = new JsonArray(R05(pos.X), R05(pos.Y), R05(c.Bounds.Width), R05(c.Bounds.Height)),
            ["size"] = new JsonObject
            {
                ["w"] = double.IsNaN(c.Width) ? null : (JsonNode)c.Width,
                ["h"] = double.IsNaN(c.Height) ? null : (JsonNode)c.Height,
            },
            ["font"] = new JsonObject
            {
                ["family"] = FamilyString(TextElement.GetFontFamily(c)),
                ["size"] = TextElement.GetFontSize(c),
                ["weight"] = TextElement.GetFontWeight(c).ToString(),
                ["color"] = BrushHex(TextElement.GetForeground(c)),
                ["lineHeight"] = c is TextBlock tb && !double.IsNaN(tb.LineHeight) ? (JsonNode)tb.LineHeight : null,
            },
            ["box"] = BoxOf(c),
            ["layout"] = new JsonObject
            {
                ["pad"] = ThicknessOf(c is TemplatedControl tc ? tc.Padding : c is Border bd ? bd.Padding : default),
                ["margin"] = ThicknessOf(c.Margin),
            },
            ["text"] = TextOf(c),
            ["state"] = string.Join(' ', state),
        };
    }

    private static JsonObject BoxOf(Control c)
    {
        IBrush? background = c switch
        {
            Border b => b.Background,
            TemplatedControl tc => tc.Background,
            Panel p => p.Background,
            _ => null,
        };
        IBrush? borderBrush = c switch
        {
            Border b => b.BorderBrush,
            TemplatedControl tc => tc.BorderBrush,
            _ => null,
        };
        Thickness border = c switch
        {
            Border b => b.BorderThickness,
            TemplatedControl tc => tc.BorderThickness,
            _ => default,
        };
        CornerRadius radius = c switch
        {
            Border b => b.CornerRadius,
            TemplatedControl tc => tc.CornerRadius,
            _ => default,
        };

        var box = new JsonObject
        {
            ["bg"] = BrushHex(background),
            ["radius"] = new JsonArray(radius.TopLeft, radius.TopRight, radius.BottomRight, radius.BottomLeft),
        };
        if (borderBrush is not null && (border.Left > 0 || border.Top > 0 || border.Right > 0 || border.Bottom > 0))
        {
            bool uniform = border.Left == border.Top && border.Top == border.Right && border.Right == border.Bottom;
            box["border"] = new JsonArray(
                uniform ? (JsonNode)border.Left : new JsonArray(border.Left, border.Top, border.Right, border.Bottom),
                BrushHex(borderBrush));
        }

        if (c is global::Avalonia.Controls.Shapes.Shape shape)
        {
            box["stroke"] = BrushHex(shape.Stroke);
            box["fill"] = BrushHex(shape.Fill);
            box["strokeWidth"] = shape.StrokeThickness;
        }

        return box;
    }

    /// <summary>字体族记录为族名串（ToString 带 CompositeFont 类型前缀，不能当族名比）。</summary>
    private static string FamilyString(FontFamily? family) =>
        family is null ? string.Empty : string.Join(", ", family.FamilyNames);

    private static bool IsIconGlyph(string text) => text.All(ch => ch is >= '\uE000' and <= '\uF8FF');

    /// <summary>文本语义与原型 textContent 对齐：按钮/页签/菜单项聚合后代标签文本
    /// （跳过图标类与 PUA 字形——原型图标是 svg 无文本）；图标 TextBlock 自身不记文本。</summary>
    private static string? TextOf(Control c)
    {
        if (c is TextBlock { Classes.Count: > 0 } iconBlock && iconBlock.Classes.Contains("ico"))
        {
            return null;
        }

        string? text = c switch
        {
            TextBlock tb => tb.Text,
            TextBox box => box.Text,
            TextPresenter presenter => presenter.Text,
            MenuItem item => item.Header as string,
            ContentControl cc => cc.Content as string,
            _ => null,
        };
        if (string.IsNullOrEmpty(text) && c is Button or ToggleButton or TabItem or MenuItem or ListBoxItem or ComboBox)
        {
            var parts = new List<string>();
            foreach (TextBlock tb in c.GetVisualDescendants().OfType<TextBlock>())
            {
                if (tb.Classes.Contains("ico") || string.IsNullOrEmpty(tb.Text) || IsIconGlyph(tb.Text))
                {
                    continue;
                }

                parts.Add(tb.Text);
            }

            text = parts.Count > 0 ? string.Join(' ', parts) : null;
        }

        if (string.IsNullOrEmpty(text) || IsIconGlyph(text))
        {
            return null;
        }

        text = text.Replace('\n', ' ').Trim();
        return text.Length > 48 ? text[..48] + "…" : text;
    }

    private static JsonArray ThicknessOf(Thickness t) => new(t.Left, t.Top, t.Right, t.Bottom);

    private static string? BrushHex(IBrush? brush) => brush switch
    {
        ISolidColorBrush solid => Hex(solid.Color),
        null => null,
        _ => brush.GetType().Name,
    };

    private static string Hex(Color color) =>
        color.A == 255
            ? $"#{color.R:X2}{color.G:X2}{color.B:X2}"
            : $"#{color.R:X2}{color.G:X2}{color.B:X2}{color.A:X2}";

    private static double R05(double v) => Math.Round(v * 2, MidpointRounding.AwayFromZero) / 2;

    // ---- 渲染 ----

    private void TryRender(Control root, string theme, string key)
    {
        try
        {
            double w = root.Bounds.Width, h = root.Bounds.Height;
            if (w <= 0 || h <= 0)
            {
                _errors.Add($"{theme}/{key}: empty bounds");
                return;
            }

            // E3②：整页长图截图高须 = rootBox 全高×倍率。离屏窗 arrange 偶未随增高生效，
            // 渲染前按子树内容延展强制 Measure/Arrange 根到全高，使截图与 dump rootBox 一致。
            if (key.EndsWith("-full", StringComparison.Ordinal))
            {
                double extent = ContentExtent(root);
                if (extent + 20 > h)
                {
                    h = Math.Ceiling(extent) + 20;
                    root.Measure(new Size(w, h));
                    root.Arrange(new Rect(0, 0, w, h));
                }
            }

            var pixelSize = new PixelSize(
                Math.Max(1, (int)Math.Ceiling(w * _scale)),
                Math.Max(1, (int)Math.Ceiling(h * _scale)));
            using var rtb = new RenderTargetBitmap(pixelSize, new Vector(96 * _scale, 96 * _scale));
            // E1：垫底与渲染必须同一 DrawingContext 会话——rtb.Render 内部 CreateDrawingContext(true)
            // 会先清透明（Avalonia 11.3 源码实证），分会话垫底必被清掉。改单会话：先整幅垫主题窗口色，
            // 再用 VisualBrush（内部同 ImmediateRenderer 树遍历）1:1 绘根，透明底/ceil 余边全不透明。
            using (var ctx = rtb.CreateDrawingContext())
            {
                ctx.DrawRectangle(WindowBrush(theme), null, new Rect(0, 0, w + 1, h + 1));
                var brush = new VisualBrush(root)
                {
                    Stretch = Stretch.None,
                    AlignmentX = AlignmentX.Left,
                    AlignmentY = AlignmentY.Top,
                    TileMode = TileMode.None,
                };
                ctx.DrawRectangle(brush, null, new Rect(0, 0, w, h));
            }
            string path = Path.Combine(_outDir, "shots", theme, $"{key}.png");
            Directory.CreateDirectory(Path.GetDirectoryName(path)!);
            rtb.Save(path);
        }
        catch (Exception ex)
        {
            // 样式数据不依赖位图：缺图如实记录并继续
            _errors.Add($"{theme}/{key}: render {ex.Message}");
            FatalLog.Report($"VisualDump render {theme}/{key}", ex);
        }
    }

    private IBrush WindowBrush(string theme)
    {
        if (_main.TryFindResource("WindowBackgroundBrush", out object? res) && res is IBrush brush)
        {
            return brush;
        }

        return new SolidColorBrush(theme == "dark" ? Color.Parse("#202020") : Colors.White);
    }

    private void WriteManifest()
    {
        try
        {
            (JsonObject ports, string fixture, string commit) = ReadFixtureMeta();
            var manifest = new JsonObject
            {
                ["commit"] = commit,
                ["commitSemantics"] = "代码末提交（产物提交前）",
                ["fixture"] = fixture,
                ["startedUtc"] = _startedUtc.ToString("yyyy-MM-dd HH:mm:ss"),
                ["finishedUtc"] = DateTimeOffset.UtcNow.ToString("yyyy-MM-dd HH:mm:ss"),
                ["scale"] = _scale,
                ["themes"] = new JsonArray(_themes.Select(t => (JsonNode)t).ToArray()),
                ["ports"] = ports,
                ["mutexSuffix"] = Interop.SingleInstanceGuard.ShortPathHash(Persistence.ClashBarXPaths.AppDataRoot()),
                ["dataState"] = new JsonObject
                {
                    ["core"] = _host.DumpCoreReady ? "running" : "stopped",
                    ["groups"] = _host.DumpProxyPage?.Groups.Count ?? 0,
                    ["rules"] = _host.DumpRulesPage?.Rows.Count ?? 0,
                    ["connectionsPeak"] = _peakConn,
                    ["logsPeak"] = _peakLogs,
                    ["quickNodes"] = _host.DumpFlyout?.QuickNodes.Count ?? 0,
                    ["gates"] = $"groups={_groupsOk} rules={_rulesOk} conn={_connOk} logs={_logsOk} quick={_quickOk}",
                },
                ["readyWaitMs"] = _readyWaitMs,
                ["errors"] = new JsonArray(_errors.Select(e => (JsonNode)e).ToArray()),
                ["surfaces"] = new JsonArray(_surfaceRecords.Select(r => (JsonNode)r).ToArray()),
            };
            string path = Path.Combine(_outDir, "manifest.json");
            File.WriteAllText(path, manifest.ToJsonString(new JsonSerializerOptions { WriteIndented = true }));
        }
        catch (Exception ex)
        {
            FatalLog.Report("VisualDump manifest", ex);
        }
    }
}
