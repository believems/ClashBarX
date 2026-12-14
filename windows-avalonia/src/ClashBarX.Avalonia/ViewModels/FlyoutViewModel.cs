using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Runtime.CompilerServices;
using System.Windows.Input;

namespace ClashBarX.Avalonia.ViewModels;

/// <summary>
/// 快速面板行（源：flyout .row——dot 状态三态、名称、延迟胶囊；子组行四件套同代理页）。
/// </summary>
public sealed class QuickNodeViewModel : INotifyPropertyChanged
{
    private string _latencyText = string.Empty;   // B3：无延迟留空
    private bool _isSelected;

    public QuickNodeViewModel(string name, string nodeType, bool isSubGroup, string subGroupCurrent)
    {
        Name = name;
        NodeType = nodeType;
        IsSubGroup = isSubGroup;
        SubGroupCurrent = subGroupCurrent;
    }

    public string Name { get; }

    /// <summary>子组类型名（fb-badge 徽章文本：Fallback/URLTest…）。</summary>
    public string NodeType { get; }

    public bool IsSubGroup { get; }

    public string SubGroupCurrent { get; }

    /// <summary>延迟可用（dot/pill 双色档切换；— 与超时走 warn/muted）。</summary>
    public bool LatencyIsOk
    {
        get => _latencyIsOk;
        set => SetProperty(ref _latencyIsOk, value);
    }

    private bool _latencyIsOk;

    public string LatencyText
    {
        get => _latencyText;
        set => SetProperty(ref _latencyText, value);
    }

    /// <summary>快切列表选中（当前节点行高亮）。</summary>
    public bool IsSelected
    {
        get => _isSelected;
        set => SetProperty(ref _isSelected, value);
    }

    public event PropertyChangedEventHandler? PropertyChanged;

    private void SetProperty<T>(ref T field, T value, [CallerMemberName] string? propertyName = null)
    {
        if (EqualityComparer<T>.Default.Equals(field, value))
        {
            return;
        }

        field = value;
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(propertyName));
    }

    /// <summary>行可读名（ListBoxItemPeer 兜底名；子组带「→ 当前节点」）。</summary>
    public override string ToString() =>
        IsSubGroup ? $"{Name} {SubGroupCurrent} {LatencyText}" : $"{Name} {LatencyText}";
}

/// <summary>历史事件行（源：flyout .hist-item——图标+双行文本+时间）。</summary>
public sealed class FlyHistoryItemViewModel
{
    public FlyHistoryItemViewModel(string iconPath, string title, string detail, string timeText)
    {
        IconPath = iconPath;
        Title = title;
        Detail = detail;
        TimeText = timeText;
    }

    /// <summary>线稿 path（Geo.Shield=守护/Geo.Swap=切换/Geo.Gauge=测速）。</summary>
    public string IconPath { get; }

    public string Title { get; }

    public string Detail { get; }

    public string TimeText { get; }
}

/// <summary>
/// 托盘快速面板模型（spec §4：头部/当前节点/速率+spark/节点·历史两 tab/底部通栏；
/// spark 固定 60 点滑动窗口，速率值与单位分离适配 20px 大数字）。
/// </summary>
public sealed class FlyoutViewModel : INotifyPropertyChanged
{
    private string _stateText = string.Empty;
    private bool _stateIsOk;
    private bool _isSystemProxyOn;
    private bool _isPinned;
    private string _nodeName = "—";
    private string _nodeLatencyText = string.Empty;   // B3：无延迟留空
    private bool _nodeIsOk;
    private string _downValue = "0";
    private string _upValue = "0";
    private string _downUnit = "B/s";
    private string _upUnit = "B/s";
    // TL-40：初始即平底基线，首帧就显示曲线区（不等首轮流量采样）
    private string _sparkLineGeometry = "M0,44 L328,44";
    private string _sparkAreaGeometry = "M0,44 L328,44 L328,46 L0,46 Z";
    private bool _isNodesPane = true;
    private bool _isTesting;

    public FlyoutViewModel(
        ICommand toggleSystemProxyCommand,
        ICommand testQuickNodesCommand,
        ICommand openMainWindowCommand,
        Func<string, bool, string, string, Task> switchNodeAsync,
        Func<Task> testGroupAsync)
    {
        ToggleSystemProxyCommand = toggleSystemProxyCommand;
        TestQuickNodesCommand = testQuickNodesCommand;
        OpenMainWindowCommand = openMainWindowCommand;
        _switchNodeAsync = switchNodeAsync;
        _testGroupAsync = testGroupAsync;
        _switchQuickNodeExec = node => _ = ExecuteQuickSwitchAsync(node);
    }

    private readonly Func<string, bool, string, string, Task> _switchNodeAsync;
    private readonly Func<Task> _testGroupAsync;
    private readonly Action<QuickNodeViewModel> _switchQuickNodeExec;

    /// <summary>快切行点击委托（code-behind ItemClick 转发——免行内命令装配）。</summary>
    public Action<QuickNodeViewModel> QuickNodeInvoked => _switchQuickNodeExec;

    public ICommand ToggleSystemProxyCommand { get; }

    public ICommand TestQuickNodesCommand { get; }

    public ICommand OpenMainWindowCommand { get; }

    /// <summary>头部运行状态胶囊文本。</summary>
    public string StateText
    {
        get => _stateText;
        set => SetProperty(ref _stateText, value);
    }

    public bool StateIsOk
    {
        get => _stateIsOk;
        set => SetProperty(ref _stateIsOk, value);
    }

    public bool IsSystemProxyOn
    {
        get => _isSystemProxyOn;
        set => SetProperty(ref _isSystemProxyOn, value);
    }

    /// <summary>图钉固定（点外不收起）。</summary>
    public bool IsPinned
    {
        get => _isPinned;
        set => SetProperty(ref _isPinned, value);
    }

    public string NodeName
    {
        get => _nodeName;
        set => SetProperty(ref _nodeName, value);
    }

    public string NodeLatencyText
    {
        get => _nodeLatencyText;
        set => SetProperty(ref _nodeLatencyText, value);
    }

    public bool NodeIsOk
    {
        get => _nodeIsOk;
        set => SetProperty(ref _nodeIsOk, value);
    }

    public string DownValue
    {
        get => _downValue;
        set => SetProperty(ref _downValue, value);
    }

    public string UpValue
    {
        get => _upValue;
        set => SetProperty(ref _upValue, value);
    }

    public string DownUnit
    {
        get => _downUnit;
        set => SetProperty(ref _downUnit, value);
    }

    public string UpUnit
    {
        get => _upUnit;
        set => SetProperty(ref _upUnit, value);
    }

    /// <summary>spark 折线（Path Data mini-language，60 点窗）。</summary>
    public string SparkLineGeometry
    {
        get => _sparkLineGeometry;
        private set => SetProperty(ref _sparkLineGeometry, value);
    }

    /// <summary>spark 渐变面积（折线闭合到底边）。</summary>
    public string SparkAreaGeometry
    {
        get => _sparkAreaGeometry;
        private set => SetProperty(ref _sparkAreaGeometry, value);
    }

    public bool IsNodesPane
    {
        get => _isNodesPane;
        set
        {
            if (SetProperty(ref _isNodesPane, value))
            {
                PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(IsHistoryPane)));
            }
        }
    }

    public bool IsHistoryPane => !_isNodesPane;

    /// <summary>TL-52：流量概览开关（设置页联动）——关则隐藏速率双行与 spark 曲线。</summary>
    public bool ShowTrafficOverview
    {
        get => _showTrafficOverview;
        set => SetProperty(ref _showTrafficOverview, value);
    }

    private bool _showTrafficOverview = true;

    public bool HasNoHistory => HistoryItems.Count == 0;

    public bool HasNoSpark => string.IsNullOrEmpty(SparkLineGeometry);

    public bool IsTesting
    {
        get => _isTesting;
        set => SetProperty(ref _isTesting, value);
    }

    public ObservableCollection<QuickNodeViewModel> QuickNodes { get; } = new();

    public ObservableCollection<FlyHistoryItemViewModel> HistoryItems { get; } = new();

    /// <summary>快切列表当前数据源组名（App 层装配时刷新；null=无可用组）。</summary>
    public string? QuickGroupName { get; private set; }

    /// <summary>当前组名+行集（App 层 4s 周期同步——首个可见 Selector 组）。</summary>
    public void ApplyQuickNodes(
        string? groupName,
        IReadOnlyList<(string Name, string NodeType, bool IsSubGroup, string SubGroupCurrent, string LatencyText, bool LatencyIsOk)> rows,
        string? currentNode)
    {
        QuickGroupName = groupName;
        QuickNodes.Clear();
        foreach ((string name, string nodeType, bool isSubGroup, string subGroupCurrent, string latency, bool latencyOk) in rows)
        {
            QuickNodes.Add(new QuickNodeViewModel(name, nodeType, isSubGroup, subGroupCurrent)
            {
                LatencyText = latency,
                LatencyIsOk = latencyOk,
                IsSelected = name == currentNode,
            });
        }

        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(QuickNodes)));
    }

    /// <summary>速率快照（spark 60 点滑动窗口由 App 层维护后整体推入）。</summary>
    public void ApplyRates(string downValue, string downUnit, string upValue, string upUnit,
        IReadOnlyList<double> sparkWindow)
    {
        DownValue = downValue;
        DownUnit = downUnit;
        UpValue = upValue;
        UpUnit = upUnit;
        (SparkLineGeometry, SparkAreaGeometry) = BuildSparkGeometry(sparkWindow);
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(HasNoSpark)));
    }

    /// <summary>守护恢复/切换历史入栈（最多保留 50 条）。</summary>
    public void PushHistory(FlyHistoryItemViewModel item)
    {
        HistoryItems.Insert(0, item);
        while (HistoryItems.Count > 50)
        {
            HistoryItems.RemoveAt(HistoryItems.Count - 1);
        }
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(HasNoHistory)));
    }

    private async Task ExecuteQuickSwitchAsync(QuickNodeViewModel node)
    {
        if (QuickGroupName is { } group)
        {
            await _switchNodeAsync(group, node.IsSubGroup, node.Name, node.SubGroupCurrent).ConfigureAwait(true);
        }
    }

    /// <summary>测速按钮（测当前快切组全部节点；进行中禁用+spinner 样式类）。</summary>
    public Task TestQuickNodesAsync() => QuickGroupName is null ? Task.CompletedTask : _testGroupAsync();

    /// <summary>spark 几何：328×46 视口、X 均分、Y 按窗口内最大值归一（固定 60 点，不按数据长度拉伸）。</summary>
    private static (string Line, string Area) BuildSparkGeometry(IReadOnlyList<double> window)
    {
        const int width = 328;
        const int height = 46;
        // TL-40（BOSS）：无样本/全 0 时不再隐藏曲线，画平底基线（速率 0 也见曲线区）
        if (window is not { Count: > 1 } || window.Max() <= 0)
        {
            string flat = $"M0,{height - 2} L{width},{height - 2}";
            return (flat, flat + $" L{width},{height} L0,{height} Z");
        }

        double max = Math.Max(1.0, window.Max());
        var points = new List<(double X, double Y)>(window.Count);
        for (int i = 0; i < window.Count; i++)
        {
            double x = (double)i / (window.Count - 1) * width;
            double y = height - 2 - (window[i] / max) * (height - 6);
            points.Add((Math.Round(x, 1), Math.Round(y, 1)));
        }

        string line = "M" + string.Join(" L", points.Select(p => $"{p.X},{p.Y}"));
        string area = line + $" L{width},{height} L0,{height} Z";
        return (line, area);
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
