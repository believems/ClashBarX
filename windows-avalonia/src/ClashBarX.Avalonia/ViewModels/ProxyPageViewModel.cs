using System.Collections.Concurrent;
using System.Collections.ObjectModel;
using System.ComponentModel;
using System.IO;
using System.Runtime.CompilerServices;
using System.Windows.Input;
using Avalonia.Media.Imaging;
using Avalonia.Threading;
using ClashBarX.Avalonia.Services;
using ClashBarX.Core.Models;
using ClashBarX.Core.Proxies;

namespace ClashBarX.Avalonia.ViewModels;

/// <summary>
/// 延迟历史信号条单根（源：LatencySignalBars——高度由延迟数值决定、颜色表达好坏、
/// 未测槽位为矮桩）。
/// </summary>
public sealed record SignalBarViewModel(double Height, string ColorHex);

/// <summary>代理页的分组视图单元：头（名/当前/延迟）+ 节点行集合。命令由页面模型注入。</summary>
public sealed class ProxyGroupViewModel : INotifyPropertyChanged
{
    private string _currentNode = string.Empty;
    private string _delayText = string.Empty;
    private bool _isTesting;

    public ProxyGroupViewModel(
        string name,
        string groupType,
        IEnumerable<ProxyNodeViewModel> nodes,
        ICommand? switchNodeCommand = null,
        ICommand? testNodeCommand = null,
        ICommand? testGroupCommand = null,
        string? groupIcon = null)
    {
        Name = name;
        GroupType = groupType;
        Nodes = new ObservableCollection<ProxyNodeViewModel>(nodes);
        SwitchNodeCommand = switchNodeCommand;
        TestNodeCommand = testNodeCommand;
        TestGroupCommand = testGroupCommand;
        GroupIcon = groupIcon;
        if (!string.IsNullOrEmpty(groupIcon))
        {
            _ = LoadIconAsync(groupIcon);
        }
    }

    public string Name { get; }

    public string GroupType { get; }

    /// <summary>分组图标 URL（源：proxyGroupIconURL；null 不显示）。</summary>
    public string? GroupIcon { get; }

    /// <summary>TL-81（BOSS 必补）：分组图标位图（订阅 icon URL 异步下载＋进程内缓存；失败不显示）。</summary>
    public Bitmap? IconBitmap
    {
        get => _iconBitmap;
        private set
        {
            if (SetProperty(ref _iconBitmap, value))
            {
                PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(HasIcon)));
            }
        }
    }

    private Bitmap? _iconBitmap;

    public bool HasIcon => IconBitmap is not null;

    private static readonly ConcurrentDictionary<string, Bitmap?> IconCache = new();

    private async Task LoadIconAsync(string url)
    {
        try
        {
            if (!IconCache.TryGetValue(url, out Bitmap? bmp))
            {
                // 下载走 fetcher（磁盘缓存＋在飞去重＋schannel 失败回退 BC TLS1.3）；解码在 UI 线程
                byte[]? data = await ProxyGroupIconFetcher.FetchAsync(url).ConfigureAwait(false);
                if (data is null)
                {
                    return;
                }

                bmp = await Dispatcher.UIThread.InvokeAsync(() =>
                {
                    using var ms = new MemoryStream(data);
                    Bitmap decoded = new(ms);
                    IconCache[url] = decoded;
                    return decoded;
                });
            }
            if (bmp is not null)
            {
                await Dispatcher.UIThread.InvokeAsync(() => IconBitmap = bmp);
            }
        }
        catch
        {
            // 图标下载/解码失败：不显示图标（分组头回退无图标形态）
        }
    }

    /// <summary>展开态（面板周期重建时从旧行保留；评审 P2：4s 刷新曾收起用户展开的分组）。</summary>
    public bool IsExpanded
    {
        get => _isExpanded;
        set => SetProperty(ref _isExpanded, value);
    }

    private bool _isExpanded;

    /// <summary>TL-75/77：含当前生效子节点的组（首个可见 Selector，对齐快切/托盘当前节点口径）。
    /// 唯一标记口径（BOSS 嫌双亮）：仅生效组标「圆点＋当前徽标」，收起态亦标；展开态不另标。</summary>
    public bool IsActive
    {
        get => _isActive;
        set => SetProperty(ref _isActive, value);
    }

    private bool _isActive;

    public ObservableCollection<ProxyNodeViewModel> Nodes { get; }

    /// <summary>节点切换命令（由页面模型注入，绑定用）。</summary>
    public ICommand? SwitchNodeCommand { get; }

    /// <summary>单节点测速命令（由页面模型注入）。</summary>
    public ICommand? TestNodeCommand { get; }

    /// <summary>组测速命令（由页面模型注入）。</summary>
    public ICommand? TestGroupCommand { get; }

    public string CurrentNode
    {
        get => _currentNode;
        set => SetProperty(ref _currentNode, value);
    }

    public string DelayText
    {
        get => _delayText;
        set => SetProperty(ref _delayText, value);
    }

    /// <summary>组测速进行中（用于禁用按钮/降透明度）。</summary>
    public bool IsTesting
    {
        get => _isTesting;
        set => SetProperty(ref _isTesting, value);
    }

    public event PropertyChangedEventHandler? PropertyChanged;

    private bool SetProperty<T>(ref T field, T value, [CallerMemberName] string? propertyName = null)
    {
        if (EqualityComparer<T>.Default.Equals(field, value))
        {
            return false;
        }

        field = value;
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(propertyName));
        return true;
    }
}

/// <summary>节点行：名称/类型/延迟/信号条/选中态与命令由页面模型注入。</summary>
public sealed class ProxyNodeViewModel : INotifyPropertyChanged
{
    private string _delayText = string.Empty;
    private IReadOnlyList<SignalBarViewModel> _signalBars = Array.Empty<SignalBarViewModel>();
    private bool _isSelected;
    private bool _isTesting;

    public ProxyNodeViewModel(string name, string nodeType)
    {
        Name = name;
        NodeType = DisplayName.NodeType(nodeType);
    }

    public string Name { get; }

    public string NodeType { get; }

    /// <summary>子组身份（组套组：本行是嵌套分组而非固定节点——点选=流量交给子组自动选择）。</summary>
    public bool IsSubGroup
    {
        get => _isSubGroup;
        internal set => SetProperty(ref _isSubGroup, value);
    }

    private bool _isSubGroup;

    /// <summary>子组副文本「→ 当前节点」（子组自动选择结果；普通节点为空）。</summary>
    public string SubGroupCurrent
    {
        get => _subGroupCurrent;
        internal set => SetProperty(ref _subGroupCurrent, value);
    }

    private string _subGroupCurrent = string.Empty;

    /// <summary>行可读名（ListBoxItemPeer 兜底名走 ToString——子组行带「→ 当前节点」便于无障碍与取证）。</summary>
    public override string ToString() =>
        IsSubGroup ? $"{Name} {SubGroupCurrent}" : Name;

    public string DelayText
    {
        get => _delayText;
        set => SetProperty(ref _delayText, value);
    }

    /// <summary>延迟历史信号条（开启历史视图时 5 槽右对齐；否则仅最新一根）。</summary>
    public IReadOnlyList<SignalBarViewModel> SignalBars
    {
        get => _signalBars;
        set
        {
            if (SetProperty(ref _signalBars, value))
            {
                PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(HasSignalBars)));
            }
        }
    }

    /// <summary>是否显示信号条区（有样本时）。</summary>
    public bool HasSignalBars => SignalBars.Count > 0;

    /// <summary>是否为分组当前选中节点（高亮）。</summary>
    public bool IsSelected
    {
        get => _isSelected;
        set => SetProperty(ref _isSelected, value);
    }

    public bool IsTesting
    {
        get => _isTesting;
        set => SetProperty(ref _isTesting, value);
    }

    /// <summary>TL-83：右键菜单开启期保持 hover 面（popup 捕获指针致 :pointerover 失效；按名挂页模型，刷新重建不丢）。</summary>
    public bool IsMenuOpen
    {
        get => _isMenuOpen;
        set => SetProperty(ref _isMenuOpen, value);
    }

    private bool _isMenuOpen;

    /// <summary>行右键「测速此节点」命令（行内 ⚡ 同款组级命令，由分组模型注入；绑定根=行自身）。</summary>
    public ICommand? TestCommand { get; internal set; }

    public event PropertyChangedEventHandler? PropertyChanged;

    private bool SetProperty<T>(ref T field, T value, [CallerMemberName] string? propertyName = null)
    {
        if (EqualityComparer<T>.Default.Equals(field, value))
        {
            return false;
        }

        field = value;
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(propertyName));
        return true;
    }
}

/// <summary>
/// 代理页模型（信息架构源：ProxyTabView/ProxyProvidersAndGroupsView 的分组卡）：
/// 分组集合（GLOBAL 序已由 Core 排序）、流量摘要文本、切换节点/组测速/单节点测速命令。
/// 操作在后台线程执行，UI 状态经 INotifyPropertyChanged 回主线程（构造方负责注入编组上下文）。
/// </summary>
public sealed class ProxyPageViewModel : INotifyPropertyChanged
{
    private readonly ProxyBoardService _board;
    private readonly Action<string> _log;
    private readonly Func<bool> _isCoreRunning;
    private string _trafficSummary = string.Empty;
    private bool _showTrafficOverview = true;
    private string _mode = "rule";
    private ProxyBoard? _lastBoard;
    private bool _coreRunning;

    // ---- 分组卡四视图（源：ProxyGroupsViewModel + compactTopIcon 开关组；会话态不持久化） ----

    private bool _sortNodesByLatency;
    private bool _showLatencyHistory;
    private bool _showHiddenProxyGroups;
    private bool _isTestingAllGroupLatencies;

    /// <summary>用户请求测全部分组（App 层并发测速；源：refreshAllGroupLatencies）。</summary>
    public event Action? TestAllGroupsRequested;

    /// <summary>按延迟排序节点（排序时过滤不可用节点；源：sortGroupNodesByLatency + sortedNodes）。</summary>
    public bool SortNodesByLatency
    {
        get => _sortNodesByLatency;
        set
        {
            if (SetProperty(ref _sortNodesByLatency, value))
            {
                ReapplyBoard();
            }
        }
    }

    /// <summary>延迟历史信号条（源：showLatencyHistory）。</summary>
    public bool ShowLatencyHistory
    {
        get => _showLatencyHistory;
        set
        {
            if (SetProperty(ref _showLatencyHistory, value))
            {
                ReapplyBoard();
            }
        }
    }

    /// <summary>显示 hidden 分组（源：hideHiddenProxyGroups 取反；默认隐藏）。</summary>
    public bool ShowHiddenProxyGroups
    {
        get => _showHiddenProxyGroups;
        set
        {
            if (SetProperty(ref _showHiddenProxyGroups, value))
            {
                ReapplyBoard();
            }
        }
    }

    /// <summary>TL-80（BOSS 必补）：节点搜索串（按名称忽略大小写过滤；空=不过滤）。变更即时重排。</summary>
    public string NodeSearchText
    {
        get => _nodeSearchText;
        set
        {
            if (SetProperty(ref _nodeSearchText, value ?? string.Empty))
            {
                ReapplyBoard();
            }
        }
    }

    private string _nodeSearchText = string.Empty;

    /// <summary>TL-83：右键菜单开启中的节点名（行 hover 保持）；置值即回写现有行 VM，ReapplyBoard 重建按名续挂。</summary>
    internal string? MenuOpenNodeName
    {
        get => _menuOpenNodeName;
        set
        {
            if (_menuOpenNodeName == value)
            {
                return;
            }
            _menuOpenNodeName = value;
            foreach (ProxyGroupViewModel group in Groups)
            {
                foreach (ProxyNodeViewModel node in group.Nodes)
                {
                    node.IsMenuOpen = node.Name == value;
                }
            }
        }
    }

    private string? _menuOpenNodeName;

    /// <summary>
    /// 隐藏不可用节点（源：hideUnavailableProxyNodes，@AppStorage 默认 false——
    /// 排序模式下超时/未测节点默认垫尾可见，开启才过滤；评审 P1：曾无条件过滤）。
    /// </summary>
    public bool HideUnavailableProxyNodes
    {
        get => _hideUnavailableProxyNodes;
        set
        {
            if (SetProperty(ref _hideUnavailableProxyNodes, value))
            {
                ReapplyBoard();
            }
        }
    }

    private bool _hideUnavailableProxyNodes;

    /// <summary>测全部分组进行中（源：isTestingAllGroupLatencies）。</summary>
    public bool IsTestingAllGroupLatencies
    {
        get => _isTestingAllGroupLatencies;
        set => SetProperty(ref _isTestingAllGroupLatencies, value);
    }

    public ICommand TestAllGroupsCommand { get; }

    public ProxyPageViewModel(
        ProxyBoardService board,
        Action<string> log,
        Func<bool> isCoreRunning)
    {
        _board = board;
        _log = log;
        _isCoreRunning = isCoreRunning;
        Groups = new ObservableCollection<ProxyGroupViewModel>();
        SwitchNodeCommand = new RelayCommand(parameter => ExecuteForNodeAsync(parameter, SwitchNodeCoreAsync));
        TestNodeCommand = new RelayCommand(parameter => ExecuteForNodeAsync(parameter, TestNodeCoreAsync));
        TestGroupCommand = new RelayCommand(parameter => ExecuteForGroupAsync(parameter, TestGroupCoreAsync));
        TestAllGroupsCommand = new RelayCommand(_ =>
        {
            if (!IsTestingAllGroupLatencies)
            {
                TestAllGroupsRequested?.Invoke();
            }

            return Task.CompletedTask;
        });
    }

    public ObservableCollection<ProxyGroupViewModel> Groups { get; }

    /// <summary>
    /// 内核运行态回填（App 层随 RefreshPresentationState）。停止时清空上一次的分组并切回
    /// 引导提示（源：stopCore 的 clearProxyPresentation——内核已停不该继续展示陈旧分组）。
    /// </summary>
    public void ApplyCoreRunning(bool running)
    {
        if (_coreRunning == running)
        {
            return;
        }

        _coreRunning = running;
        if (!running)
        {
            _lastBoard = null;
            // IL3K8F 实例3：清空路径必须同时重置指纹——否则内核重启后喂同一份 board
            // 指纹仍等旧值早退，_lastBoard 恒 null、Groups 恒空 → 空白且无提示
            _lastBoardFingerprint = null;
            Groups.Clear();
        }

        RaiseEmptyState();
    }

    /// <summary>
    /// 空态提示（null = 不显示）：内核未运行 → 引导启动；运行中且面板已载入但没有可显示的分组 →
    /// 暂无代理分组；面板尚未载入（刚启动、首帧刷新前）→ 不提示，避免加载期闪现。
    /// </summary>
    public string? EmptyStateHint
    {
        get
        {
            if (!_coreRunning)
            {
                return ClashBarX.Core.L10n.CoreL10n.T("proxy.empty.core_not_running");
            }

            return _lastBoard is not null && Groups.Count == 0
                ? ClashBarX.Core.L10n.CoreL10n.T("proxy.empty.no_groups")
                : null;
        }
    }

    public bool HasEmptyStateHint => EmptyStateHint is not null;

    /// <summary>S5（稿 §2.7）：「启动内核」按钮仅内核未运行的引导形态显示——
    /// 运行中无分组形态只留文案，避免运行态还引导启动的自相矛盾。</summary>
    public bool ShowCoreGuideStart => !_coreRunning;

    private void RaiseEmptyState()
    {
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(EmptyStateHint)));
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(HasEmptyStateHint)));
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(ShowCoreGuideStart)));
    }

    public string TrafficSummary
    {
        get => _trafficSummary;
        private set => SetProperty(ref _trafficSummary, value);
    }

    /// <summary>底部状态栏速率段（↑/↓ 实时速率；App 层经 traffic WS 回调读取）。</summary>
    public string StatusRateText => $"↑ {FormatRate(_upRate)}  ↓ {FormatRate(_downRate)}";

    /// <summary>§13.3 状态栏速率两段（↓绿在前、↑蓝在后）。</summary>
    public string StatusDownText => $"↓ {FormatRate(_downRate)}";

    public string StatusUpText => $"↑ {FormatRate(_upRate)}";

    /// <summary>底部状态栏连接+内存段（App 层经 connections/memory WS 回调读取）。</summary>
    public string StatusMiscText
    {
        get
        {
            var parts = new List<string>();
            if (_connectionsCount is { } connections)
            {
                parts.Add(ClashBarX.Core.L10n.CoreL10n.T("proxy.traffic.connections", connections));
            }

            if (_memoryInuse is { } memory)
            {
                parts.Add(ClashBarX.Core.L10n.CoreL10n.T("proxy.traffic.memory", FormatBytes(memory)));
            }

            return string.Join(" · ", parts);
        }
    }

    /// <summary>流量概览显隐（源：clashbar.proxy.traffic_overview.visible，默认 true）。</summary>
    public bool ShowTrafficOverview
    {
        get => _showTrafficOverview;
        set => SetProperty(ref _showTrafficOverview, value);
    }

    /// <summary>分组区折叠态（源：compactGroupList 折叠钮——▲▼ 切换分组卡列表显隐）。</summary>
    public bool IsGroupsCollapsed
    {
        get => _isGroupsCollapsed;
        set => SetProperty(ref _isGroupsCollapsed, value);
    }

    private bool _isGroupsCollapsed;

    /// <summary>内核分流模式变化（App 层 PATCH /configs {"mode"}；源：rule/global/direct 切换）。</summary>
    public event Action<string>? ModeChanged;

    /// <summary>分流模式（rule/global/direct；初始化经 ApplyMode 不触发事件）。</summary>
    public string Mode
    {
        get => _mode;
        set => SetModeCore(value, raiseModeChanged: true);   // 用户切换上抛供 App 层 PATCH
    }

    /// <summary>IL3K8F 返工：模式两条写入路径（Mode setter 经 IsMode* 绑定回写／ApplyMode 快照与 Click）
    /// 统一到一个内部核心——「视图条件变了必须重排」这条 invariant 不得只覆盖一条路径。
    /// 幂等守卫保留（TL-59 原意图：轮询每轮 ApplyMode 同值不得每 4s 重排）。
    /// 无论绑定回写先到还是 Click 先到，先到的那条重排，后到的被守卫挡掉不重复重排。</summary>
    private void SetModeCore(string mode, bool raiseModeChanged)
    {
        string next = string.IsNullOrWhiteSpace(mode) ? "rule" : mode;
        if (_mode == next)
        {
            return;
        }

        _mode = next;
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(Mode)));
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(IsModeRule)));
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(IsModeGlobal)));
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(IsModeDirect)));
        ReapplyBoard();
        if (raiseModeChanged)
        {
            ModeChanged?.Invoke(next);
        }
    }

    public bool IsModeRule
    {
        get => _mode == "rule";
        set
        {
            if (value)
            {
                Mode = "rule";
            }
        }
    }

    public bool IsModeGlobal
    {
        get => _mode == "global";
        set
        {
            if (value)
            {
                Mode = "global";
            }
        }
    }

    public bool IsModeDirect
    {
        get => _mode == "direct";
        set
        {
            if (value)
            {
                Mode = "direct";
            }
        }
    }

    /// <summary>初始化分流模式（快照载入；不触发 PATCH）。IL3K8F 返工：与 Mode setter 共用核心。</summary>
    public void ApplyMode(string mode) => SetModeCore(mode, raiseModeChanged: false);

    public ICommand SwitchNodeCommand { get; }

    public ICommand TestNodeCommand { get; }

    public ICommand TestGroupCommand { get; }

    private long _upRate;
    private long _downRate;
    private long? _upTotal;
    private long? _downTotal;
    private int? _connectionsCount;
    private long? _memoryInuse;

    /// <summary>流量摘要（traffic WS 流喂速率与总量；源：Swift 顶部概览——速率+总量+连接数+内存）。</summary>
    public void UpdateTraffic(long upBytesPerSecond, long downBytesPerSecond, long? upTotal = null, long? downTotal = null)
    {
        _upRate = upBytesPerSecond;
        _downRate = downBytesPerSecond;
        _upTotal = upTotal ?? _upTotal;
        _downTotal = downTotal ?? _downTotal;
        RebuildTrafficSummary();
    }

    /// <summary>连接数（connections WS 流的 totalCount）。</summary>
    public void UpdateConnectionsCount(int totalCount)
    {
        _connectionsCount = totalCount;
        RebuildTrafficSummary();
    }

    /// <summary>内存占用（memory WS 流的 inuse）。</summary>
    public void UpdateMemory(long inuseBytes)
    {
        _memoryInuse = inuseBytes;
        RebuildTrafficSummary();
    }

    private void RebuildTrafficSummary()
    {
        var parts = new List<string> { $"↑ {FormatRate(_upRate)}    ↓ {FormatRate(_downRate)}" };
        if (_upTotal is not null || _downTotal is not null)
        {
            parts.Add(ClashBarX.Core.L10n.CoreL10n.T("proxy.traffic.totals", FormatBytes(_upTotal), FormatBytes(_downTotal)));
        }

        if (_connectionsCount is { } connections)
        {
            parts.Add(ClashBarX.Core.L10n.CoreL10n.T("proxy.traffic.connections", connections));
        }

        if (_memoryInuse is { } memory)
        {
            parts.Add(ClashBarX.Core.L10n.CoreL10n.T("proxy.traffic.memory", FormatBytes(memory)));
        }

        TrafficSummary = string.Join(" · ", parts);
    }

    private static string FormatBytes(long? bytes) => bytes switch
    {
        null => "0B",
        >= 1024L * 1024 * 1024 => $"{bytes / (1024.0 * 1024 * 1024):F1}GB",
        >= 1024L * 1024 => $"{bytes / (1024.0 * 1024):F1}MB",
        >= 1024 => $"{bytes / 1024.0:F1}KB",
        _ => $"{bytes}B",
    };

    /// <summary>
    /// 刷新分组卡：hidden 分组与 GLOBAL（按模式）过滤（源：filteredProxyGroups）、
    /// 节点排序（按延迟升序、不可用垫尾并过滤；源：sortedNodes）、信号条装配。
    /// </summary>
    public void ApplyBoard(ProxyBoard board)
    {
        // TL-59：数据未变不重建集合——避免 4s 轮询在用户滚动中重排/重渲染致列表「总在变」
        string fingerprint = BuildBoardFingerprint(board);
        if (fingerprint == _lastBoardFingerprint)
        {
            return;
        }

        _lastBoardFingerprint = fingerprint;
        _lastBoard = board;
        ReapplyBoard();
    }

    /// <summary>IL3K8F 实例2：哨兵用 null（永不等于任何真实指纹，含空串）——
    /// ProxyBoard.Empty 算出的指纹恰为空串，初值 string.Empty 会让首帧空板早退、
    /// _lastBoard 恒 null，EmptyStateHint 的「暂无分组」永不出现（与其文档注释矛盾）。</summary>
    private string? _lastBoardFingerprint;

    /// <summary>TL-59：面板数据指纹（组名/类型/当前节点/末延迟 + 节点延迟样本），供未变跳过重建。</summary>
    private static string BuildBoardFingerprint(ProxyBoard board)
    {
        var sb = new System.Text.StringBuilder();
        foreach (ProxyGroup group in board.Groups)
        {
            sb.Append(group.Name).Append('|').Append(group.Type).Append('|').Append(group.Now).Append('|');
            sb.Append(group.DelayHistory.Count > 0 ? group.DelayHistory[^1] : -1).Append(';');
        }

        foreach (KeyValuePair<string, IReadOnlyList<int>> sample in board.DelaySamples.OrderBy(kv => kv.Key, StringComparer.Ordinal))
        {
            sb.Append(sample.Key).Append('=').Append(sample.Value.Count > 0 ? sample.Value[^1] : -1).Append(',');
        }

        return sb.ToString();
    }

    /// <summary>以最近一次面板数据按当前视图开关重排（开关切换即时生效）。</summary>
    private void ReapplyBoard()
    {
        ProxyBoard? board = _lastBoard;
        if (board is null)
        {
            return;
        }

        var expandedByGroup = Groups.ToDictionary(item => item.Name, item => item.IsExpanded);
        var testingGroups = Groups.Where(item => item.IsTesting).Select(item => item.Name).ToHashSet();
        Groups.Clear();
        var groupNowByName = board.Groups.ToDictionary(item => item.Name, item => item.Now ?? "—");
        // TL-71（BOSS 定值）：组套组链路解析到实际选中叶子节点——分组胶囊/子组副文本显叶子而非子组名
        string ResolveLeaf(string? now)
        {
            string cur = now ?? "—";
            var seen = new HashSet<string>();
            while (cur != "—" && seen.Add(cur) && groupNowByName.TryGetValue(cur, out string? next))
            {
                cur = next;
            }

            // TL-102：叶子是机场信息假节点（过期时间/剩余流量等）→ 不显示（返空隐藏胶囊）
            return IsInfoNode(cur) ? string.Empty : cur;
        }
        // TL-75：当前生效节点（首个可见 Selector 的 Now，对齐托盘/快切当前节点口径）所在分组高亮；
        // 生效节点为子组时高亮其父组（如代理连接内含故障转移子组→代理连接亮），收起态亦亮。
        ProxyGroup? selGroup = board.Groups.FirstOrDefault(g =>
            string.Equals(g.Type, "Selector", StringComparison.OrdinalIgnoreCase) && ShouldShowGroup(g))
            ?? board.Groups.FirstOrDefault(g => string.Equals(g.Type, "Selector", StringComparison.OrdinalIgnoreCase));
        string? effectiveNode = selGroup?.Now;
        string? activeName = effectiveNode is null
            ? null
            : board.Groups.FirstOrDefault(g => ShouldShowGroup(g) && g.All.Contains(effectiveNode))?.Name ?? selGroup?.Name;
        // TL-80（BOSS 必补）：节点搜索——按名称过滤各组节点；搜索态隐藏无匹配组并自动展开有匹配组
        string search = NodeSearchText.Trim();
        bool searching = search.Length > 0;
        foreach (ProxyGroup group in board.Groups.Where(ShouldShowGroup))
        {
            var nodes = OrderGroupNodes(group, board.DelaySamples)
                .Select(nodeName => new ProxyNodeViewModel(
                    nodeName,
                    board.NodeTypes.GetValueOrDefault(nodeName) ?? string.Empty)
                {
                    DelayText = FormatDelay(board.DelaySamples.GetValueOrDefault(nodeName)),
                    SignalBars = ComputeSignalBars(board.DelaySamples.GetValueOrDefault(nodeName)),
                    IsSelected = nodeName == group.Now,
                    IsMenuOpen = nodeName == MenuOpenNodeName,
                    TestCommand = TestNodeCommand,
                    // 组套组：成员名同时是分组名 → 子组行（四件套：徽章/副文本/点选/链路测速）
                    IsSubGroup = groupNowByName.ContainsKey(nodeName),
                    SubGroupCurrent = groupNowByName.TryGetValue(nodeName, out string? now)
                        ? $"→ {ResolveLeaf(now)}"
                        : string.Empty,
                })
                .Where(n => !IsInfoNode(n.Name))   // TL-102：机场信息假节点不入节点列表/计数
                .Where(n => !searching || n.Name.Contains(search, StringComparison.OrdinalIgnoreCase))
                .ToList();
            if (searching && nodes.Count == 0)
            {
                continue;
            }
            var groupViewModel = new ProxyGroupViewModel(
                group.Name, group.Type ?? string.Empty, nodes,
                SwitchNodeCommand, TestNodeCommand, TestGroupCommand,
                group.Icon)
            {
                CurrentNode = ResolveLeaf(group.Now),
                DelayText = FormatDelay(group.DelayHistory.Count > 0 ? group.DelayHistory : null),
                // TL-70（BOSS 定值）：分组默认收起＋手风琴单展开，避免页面内容过载；4s 刷新保留用户折叠态
                IsExpanded = searching || expandedByGroup.GetValueOrDefault(group.Name, false),
                IsActive = group.Name == activeName,
                IsTesting = testingGroups.Contains(group.Name),
            };
            Groups.Add(groupViewModel);
        }

        RaiseEmptyState();
    }

    /// <summary>分组可见性（源：updateFilteredProxyGroups——非 global 模式滤 GLOBAL；默认滤 hidden）。</summary>
    internal bool ShouldShowGroup(ProxyGroup group) =>
        (Mode == "global" || !string.Equals(group.Name, "GLOBAL", StringComparison.OrdinalIgnoreCase))
        && (ShowHiddenProxyGroups || group.Hidden != true);

    /// <summary>
    /// 节点序（源：sortedGroupNodes/defaultGroupNodes）：默认保持配置序去重；
    /// 排序模式按延迟升序（未测/超时垫尾后按名称），并过滤不可用节点
    /// （延迟为 null 或 0；源：hideUnavailableProxyNodes 在排序路径的过滤）。
    /// </summary>
    internal IEnumerable<string> OrderGroupNodes(
        ProxyGroup group, IReadOnlyDictionary<string, IReadOnlyList<int>> delaySamples)
    {
        var unique = group.All.Where(name => name.Length > 0).Distinct().ToList();
        if (!SortNodesByLatency)
        {
            return unique;
        }

        int? LatencyOf(string name) => delaySamples.GetValueOrDefault(name) is { Count: > 0 } samples
            ? samples[^1]
            : null;

        var ordered = unique
            .OrderBy(RankOfNode)   // 未测/超时（0）垫尾，可用按延迟升序
            .ThenBy(name => name, StringComparer.Ordinal)
            .ToList();
        return HideUnavailableProxyNodes
            ? ordered.Where(name => LatencyOf(name) is > 0)     // 源：hideUnavailable 开启才过滤
            : ordered;

        // 超时（0）与未测同视为不可用：垫尾（源：compareLatency 的不可用垫后语义）
        int RankOfNode(string name) => LatencyOf(name) is > 0 ? LatencyOf(name)!.Value : int.MaxValue;
    }

    /// <summary>信号条（源：LatencySignalBars——5 槽右对齐、未测矮桩、高度与颜色按分级）。</summary>
    internal IReadOnlyList<SignalBarViewModel> ComputeSignalBars(IReadOnlyList<int>? samples)
    {
        const int barCount = 5;
        const double placeholderHeight = 2;

        if (ShowLatencyHistory)
        {
            var recent = (samples ?? Array.Empty<int>()).TakeLast(barCount).ToList();
            int padding = Math.Max(0, barCount - recent.Count);
            var bars = new List<SignalBarViewModel>(barCount);
            for (int index = 0; index < padding; index++)
            {
                bars.Add(new SignalBarViewModel(placeholderHeight, "#B8BEC6"));
            }

            bars.AddRange(recent.Select(delay => new SignalBarViewModel(
                LatencyLevelExtensions.Of(delay).SignalBarHeight(),
                LatencyLevelExtensions.Of(delay).ColorHex())));
            return bars;
        }

        // 单根模式：仅显示最新一次（无样本时整区隐藏）
        return samples is { Count: > 0 }
            ? new[]
            {
                new SignalBarViewModel(
                    LatencyLevelExtensions.Of(samples[^1]).SignalBarHeight(),
                    LatencyLevelExtensions.Of(samples[^1]).ColorHex()),
            }
            : Array.Empty<SignalBarViewModel>();
    }

    /// <summary>组测速结果回填节点延迟显示。</summary>
    public void ApplyGroupTestResults(string groupName, IReadOnlyDictionary<string, int> results)
    {
        ProxyGroupViewModel? group = Groups.FirstOrDefault(item => item.Name == groupName);
        if (group == null)
        {
            return;
        }

        foreach (ProxyNodeViewModel node in group.Nodes)
        {
            if (results.TryGetValue(node.Name, out int delay))
            {
                node.DelayText = FormatDelay(new[] { delay });
                node.SignalBars = ComputeSignalBars(new[] { delay });
            }
        }

        group.DelayText = FormatDelay(results.Values.DefaultIfEmpty(0).Max() is var maxDelay && maxDelay > 0
            ? new[] { maxDelay }
            : null);
    }

    /// <summary>单节点测速结果回填（文本与信号条一起更新）。</summary>
    public void ApplyNodeTestResult(string groupName, string nodeName, int? delay)
    {
        ProxyGroupViewModel? group = Groups.FirstOrDefault(item => item.Name == groupName);
        ProxyNodeViewModel? node = group?.Nodes.FirstOrDefault(item => item.Name == nodeName);
        if (node != null)
        {
            node.DelayText = FormatDelay(delay is null ? null : new[] { delay.Value });
            node.SignalBars = ComputeSignalBars(delay is null ? null : new[] { delay.Value });
        }
    }

    private async Task SwitchNodeCoreAsync(ProxyGroupViewModel group, ProxyNodeViewModel node)
    {
        try
        {
            await _board.SwitchNodeAsync(group.Name, node.Name).ConfigureAwait(true);
            // TL-71：子组行切换后胶囊显解析叶子（SubGroupCurrent="→ 叶"），普通节点显本名
            group.CurrentNode = node.IsSubGroup && node.SubGroupCurrent.Length > 2
                ? node.SubGroupCurrent[2..].Trim()
                : node.Name;
            foreach (ProxyNodeViewModel item in group.Nodes)
            {
                item.IsSelected = ReferenceEquals(item, node);
            }
        }
        catch (Exception error)
        {
            _log(ClashBarX.Core.L10n.CoreL10n.T("log.proxy.switch_failed", group.Name, node.Name, error.Message));
        }
    }

    private async Task TestGroupCoreAsync(ProxyGroupViewModel group)
    {
        if (group.IsTesting)
        {
            return;
        }

        group.IsTesting = true;
        try
        {
            IReadOnlyDictionary<string, int> results = await _board
                .TestGroupAsync(group.Name).ConfigureAwait(true);
            ApplyGroupTestResults(group.Name, results);
            _log(ClashBarX.Core.L10n.CoreL10n.T("log.proxy.group_test_done", group.Name, results.Count));
        }
        catch (Exception error)
        {
            _log(ClashBarX.Core.L10n.CoreL10n.T("log.proxy.group_test_failed", group.Name, error.Message));
        }
        finally
        {
            group.IsTesting = false;
        }
    }

    private async Task TestNodeCoreAsync(ProxyGroupViewModel group, ProxyNodeViewModel node)
    {
        if (node.IsTesting)
        {
            return;
        }

        node.IsTesting = true;
        try
        {
            int? delay = await _board.TestNodeAsync(group.Name, node.Name).ConfigureAwait(true);
            ApplyNodeTestResult(group.Name, node.Name, delay);
        }
        catch (Exception error)
        {
            _log(ClashBarX.Core.L10n.CoreL10n.T("log.proxy.node_test_failed", node.Name, error.Message));
        }
        finally
        {
            node.IsTesting = false;
        }
    }

    private async Task ExecuteForNodeAsync(object? parameter,
        Func<ProxyGroupViewModel, ProxyNodeViewModel, Task> operation)
    {
        if (parameter is ProxyNodeViewModel node && _isCoreRunning())
        {
            ProxyGroupViewModel? group = Groups.FirstOrDefault(item => item.Nodes.Contains(node));
            if (group != null)
            {
                await operation(group, node);
            }
        }
    }

    private async Task ExecuteForGroupAsync(object? parameter, Func<ProxyGroupViewModel, Task> operation)
    {
        if (parameter is ProxyGroupViewModel group && _isCoreRunning())
        {
            await operation(group);
        }
    }

    /// <summary>TL-102：机场订阅把「过期时间/剩余流量/重置/官网」等做成假节点混入 proxies；
    /// 识别后从节点列表/计数/当前节点胶囊/托盘/飞窗过滤，不当真实节点显示。</summary>
    internal static bool IsInfoNode(string name)
    {
        string n = name.Trim();
        return n.StartsWith("过期时间", StringComparison.Ordinal)
            || n.StartsWith("剩余流量", StringComparison.Ordinal)
            || n.StartsWith("下次重置", StringComparison.Ordinal)
            || n.StartsWith("重置时间", StringComparison.Ordinal)
            || n.StartsWith("到期时间", StringComparison.Ordinal)
            || n.StartsWith("官网", StringComparison.Ordinal)
            || n.StartsWith("域名", StringComparison.Ordinal)
            || n.StartsWith("剩余", StringComparison.Ordinal)
            || n.StartsWith("Traffic", StringComparison.OrdinalIgnoreCase)
            || n.StartsWith("Expire", StringComparison.OrdinalIgnoreCase);
    }

    internal static string FormatDelay(IReadOnlyList<int>? samples)
    {
        if (samples is not { Count: > 0 })
        {
            return string.Empty;   // B3：基线无延迟留空，不用「—」占位
        }

        int last = samples[^1];
        return last > 0 ? $"{last} ms" : ClashBarX.Core.L10n.CoreL10n.T("proxy.delay.timeout");
    }

    private static string FormatRate(long bytesPerSecond) => bytesPerSecond switch
    {
        < 1024 => $"{bytesPerSecond} B/s",
        < 1024 * 1024 => $"{bytesPerSecond / 1024.0:F1} KB/s",
        _ => $"{bytesPerSecond / (1024.0 * 1024.0):F1} MB/s",
    };

    public event PropertyChangedEventHandler? PropertyChanged;

    private bool SetProperty<T>(ref T field, T value, [CallerMemberName] string? propertyName = null)
    {
        if (EqualityComparer<T>.Default.Equals(field, value))
        {
            return false;
        }

        field = value;
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(propertyName));
        return true;
    }
}
