using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Runtime.CompilerServices;
using System.Windows.Input;

namespace ClashBarX.Avalonia.ViewModels;

/// <summary>日志来源（源：AppLogSource——clashbar 自身与 mihomo 内核）。</summary>
public enum AppLogSource
{
    ClashBar,
    Mihomo,
}

/// <summary>一条应用日志（源：AppErrorLogEntry——最近在前，头部为新）。</summary>
public sealed record AppLogEntry(AppLogSource Source, string Level, string Message, DateTimeOffset Timestamp);

/// <summary>
/// 日志页模型（源：LogsViewModel + AppViewModel+Logging.swift）。
/// mihomo 日志先进缓冲（40 条或 150ms 批量刷，由 DispatcherTimer 驱动 FlushPendingMihomoLogs）；
/// 内存上限随面板可见性切换（可见 5000 / 隐藏 20，保留最新）；渲染上限 120 条，
/// matchedCount 计全部匹配数。
/// </summary>
public sealed class LogsPageViewModel : INotifyPropertyChanged
{
    /// <summary>内存上限与缓冲参数（源：AppViewModel.swift 的 maxInMemoryLogEntries 等）。</summary>
    public const int MaxInMemoryLogEntries = 5000;
    public const int HiddenPanelMaxInMemoryLogEntries = 20;
    public const int MaxBufferedMihomoLogEntries = 40;
    public static readonly TimeSpan MihomoLogFlushInterval = TimeSpan.FromMilliseconds(150);

    /// <summary>渲染上限（源：LogsViewModel.renderLimit = 120）。</summary>
    public const int RenderLimit = 120;

    private readonly List<AppLogEntry> _entries = new();
    private readonly List<AppLogEntry> _pendingMihomoLogs = new();
    private readonly HashSet<string> _selectedLevels = new();
    private readonly HashSet<AppLogSource> _selectedSources = new();
    private bool _isPanelVisible = true;
    private string _searchText = string.Empty;
    private bool _isInfoSelected;
    private bool _isWarningSelected;
    private bool _isErrorSelected;
    private string _matchedCountText = "0";
    private string _logLevel = "info";

    public LogsPageViewModel()
    {
        VisibleLogs = new ObservableCollection<LogEntryViewModel>();
        ClearAllCommand = new RelayCommand(_ =>
        {
            ClearAll();
            return Task.CompletedTask;
        });
    }

    public ObservableCollection<LogEntryViewModel> VisibleLogs { get; }

    /// <summary>内存内全部日志条数（取证数据态口径；渲染上限之外的也计数）。</summary>
    internal int DumpTotalLogCount => _entries.Count;

    /// <summary>全部匹配数徽章（渲染上限之外也计数；源：matchedCount）。</summary>
    public string MatchedCountText
    {
        get => _matchedCountText;
        private set => SetProperty(ref _matchedCountText, value);
    }

    public string SearchText
    {
        get => _searchText;
        set
        {
            if (SetProperty(ref _searchText, value))
            {
                RebuildVisibleLogs();
            }
        }
    }

    /// <summary>等级过滤三态 chip（源：selectedLevels——空集 = 全部）。</summary>
    public bool IsInfoSelected
    {
        get => _isInfoSelected;
        set
        {
            if (SetProperty(ref _isInfoSelected, value))
            {
                UpdateLevelFilter("info", value);
            }
        }
    }

    public bool IsWarningSelected
    {
        get => _isWarningSelected;
        set
        {
            if (SetProperty(ref _isWarningSelected, value))
            {
                UpdateLevelFilter("warning", value);
            }
        }
    }

    public bool IsErrorSelected
    {
        get => _isErrorSelected;
        set
        {
            if (SetProperty(ref _isErrorSelected, value))
            {
                UpdateLevelFilter("error", value);
            }
        }
    }

    /// <summary>来源过滤两态 chip（源：logsSourceFilterButtons——空集 = 全部）。</summary>
    public bool IsClashBarSourceSelected
    {
        get => _selectedSources.Contains(AppLogSource.ClashBar);
        set
        {
            if (value)
            {
                _selectedSources.Add(AppLogSource.ClashBar);
            }
            else
            {
                _selectedSources.Remove(AppLogSource.ClashBar);
            }

            PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(IsClashBarSourceSelected)));
            RebuildVisibleLogs();
        }
    }

    public bool IsMihomoSourceSelected
    {
        get => _selectedSources.Contains(AppLogSource.Mihomo);
        set
        {
            if (value)
            {
                _selectedSources.Add(AppLogSource.Mihomo);
            }
            else
            {
                _selectedSources.Remove(AppLogSource.Mihomo);
            }

            PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(IsMihomoSourceSelected)));
            RebuildVisibleLogs();
        }
    }

    public ICommand ClearAllCommand { get; }

    /// <summary>内核日志等级变化（App 层 PATCH /configs log-level；源：日志页级别菜单直接改内核设置）。</summary>
    public event Action<string>? LogLevelChanged;

    /// <summary>内核日志等级（debug/info/warning/error/silent）。</summary>
    public string LogLevel
    {
        get => _logLevel;
        set
        {
            if (SetProperty(ref _logLevel, value) && value.Length > 0)
            {
                LogLevelChanged?.Invoke(value);
            }
        }
    }

    /// <summary>内核日志等级下拉选中项（批3：ComboBox 需选项对象适配；含 silent 第五档——必补③）。</summary>
    public PolicyOption? SelectedLogLevelOption
    {
        get => LogLevelOptions.FirstOrDefault(option => option.Value == _logLevel);
        set
        {
            if (value?.Value is { } level)
            {
                LogLevel = level;
            }
        }
    }

    public IReadOnlyList<PolicyOption> LogLevelOptions { get; } = new[]
    {
        new PolicyOption("debug", "debug"),
        new PolicyOption("info", "info"),
        new PolicyOption("warning", "warning"),
        new PolicyOption("error", "error"),
        new PolicyOption("silent", "silent"),
    };

    /// <summary>同步等级显示（设置页或快照回推；不触发事件）。
    /// 双通知（r4 S1）：日志页 ComboBox 绑计算属性 SelectedLogLevelOption（MainWindow.axaml），
    /// 仅发 LogLevel 通知不触发该绑定重读，须补发 SelectedLogLevelOption（镜像 CoreSettings 侧）。</summary>
    public void SyncLogLevel(string level)
    {
        _logLevel = string.IsNullOrWhiteSpace(level) ? "info" : level;
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(LogLevel)));
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(SelectedLogLevelOption)));
    }

    /// <summary>App 自身日志：不入缓冲直接入列（源：appendLog(source: .clashbar)）。</summary>
    public void AppendClashBarLog(string message) => AppendClashBarLog("info", message);

    /// <summary>带等级的 App 日志入列（测试与进程 stdout 归一化等级用）。</summary>
    internal void AppendClashBarLog(string level, string message)
    {
        if (message.Length == 0)
        {
            return;
        }

        AppendEntries([new AppLogEntry(AppLogSource.ClashBar, level, message, DateTimeOffset.Now)]);
    }

    /// <summary>
    /// mihomo 日志入缓冲：满 40 条立即刷（源：enqueueBufferedMihomoLog）。
    /// 契约：仅 UI 线程调用（WS 回调须先 Dispatcher 编组），满批直刷会重建可见集合。
    /// </summary>
    public void QueueMihomoLog(string level, string message)
    {
        if (message.Length == 0)
        {
            return;
        }

        lock (_pendingMihomoLogs)
        {
            _pendingMihomoLogs.Add(new AppLogEntry(AppLogSource.Mihomo, level, message, DateTimeOffset.Now));
            if (_pendingMihomoLogs.Count < MaxBufferedMihomoLogEntries)
            {
                return;
            }
        }

        FlushPendingMihomoLogs();
    }

    /// <summary>刷缓冲：批量入列（DispatcherTimer 每 150ms 调用；源：flushPendingMihomoLogsIfNeeded）。</summary>
    public void FlushPendingMihomoLogs()
    {
        List<AppLogEntry> drained;
        lock (_pendingMihomoLogs)
        {
            if (_pendingMihomoLogs.Count == 0)
            {
                return;
            }

            drained = new List<AppLogEntry>(_pendingMihomoLogs);
            _pendingMihomoLogs.Clear();
        }

        AppendEntries(drained);
    }

    /// <summary>面板可见性切换：隐藏时收紧上限并裁剪（源：trimInMemoryLogsForCurrentVisibility）。</summary>
    public void SetPanelVisible(bool visible)
    {
        _isPanelVisible = visible;
        FlushPendingMihomoLogs();
        TrimInMemoryLogs();
    }

    /// <summary>清空全部日志（含缓冲；源：clearAllLogs）。</summary>
    public void ClearAll()
    {
        lock (_pendingMihomoLogs)
        {
            _pendingMihomoLogs.Clear();
        }

        _entries.Clear();
        RebuildVisibleLogs();
    }

    /// <summary>复制全部日志文本（最近在前；源：copyAllLogs）。</summary>
    public string CopyAllText() => string.Join(Environment.NewLine,
        _entries.Select(FormatEntry));

    /// <summary>全部内存条目快照（测试与复制用）。</summary>
    internal IReadOnlyList<AppLogEntry> SnapshotEntries() => _entries.ToList();

    private void AppendEntries(IReadOnlyList<AppLogEntry> entries)
    {
        if (entries.Count == 0)
        {
            return;
        }

        // TL-99（BOSS：新日志必须在最上）：恢复前插；反向由 MainWindow 偏移补偿治（视口锚住原行）
        var reversed = new List<AppLogEntry>(entries);
        reversed.Reverse();
        _entries.InsertRange(0, reversed);
        TrimInMemoryLogs();
        // TL-93：用户正在拖拽/滚日志时不重建列表（前插+重建会把内容往下顶，与拖拽打架致「反向/拉不到顶」）
        if (!LivePaused)
        {
            RebuildVisibleLogs();
            // TL-99：重建后通知前插条数，MainWindow 补偿偏移锚住原行
            LivePrepended?.Invoke(reversed.Count);
        }
    }

    /// <summary>TL-93：用户交互日志滚动期间暂停活刷新重建（MainWindow 置位/_idle 恢复）。</summary>
    public bool LivePaused { get; set; }

    /// <summary>TL-99：前插新日志条数事件（MainWindow 据此做滚动偏移补偿，视口锚住原行治反向）。</summary>
    public event Action<int>? LivePrepended;

    /// <summary>TL-93：恢复活刷新时补一次重建（MainWindow 空闲定时器调用）。</summary>
    public void ForceRebuildVisible() => RebuildVisibleLogs();

    private void TrimInMemoryLogs()
    {
        int maxEntries = _isPanelVisible ? MaxInMemoryLogEntries : HiddenPanelMaxInMemoryLogEntries;
        if (_entries.Count > maxEntries)
        {
            // TL-99： newest-first 裁尾部（最旧）
            _entries.RemoveRange(maxEntries, _entries.Count - maxEntries);
        }
    }

    private void RebuildVisibleLogs()
    {
        string keyword = _searchText.Trim();
        int matched = 0;
        // TL-99：newest-first 取首 RenderLimit（最新在上）
        var visible = new List<LogEntryViewModel>(Math.Min(RenderLimit, _entries.Count));

        foreach (AppLogEntry entry in _entries)
        {
            if (_selectedLevels.Count > 0 && !_selectedLevels.Contains(entry.Level))
            {
                continue;
            }

            if (_selectedSources.Count > 0 && !_selectedSources.Contains(entry.Source))
            {
                continue;
            }

            if (keyword.Length > 0 && !entry.Message.Contains(keyword, StringComparison.OrdinalIgnoreCase))
            {
                continue;
            }

            matched++;
            if (visible.Count < RenderLimit)
            {
                visible.Add(new LogEntryViewModel(
                    entry.Source == AppLogSource.Mihomo ? "Mihomo" : "ClashBarX",
                    entry.Level,
                    entry.Message,
                    entry.Timestamp.ToString("HH:mm:ss")));
            }
        }

        VisibleLogs.Clear();
        foreach (LogEntryViewModel item in visible)
        {
            VisibleLogs.Add(item);
        }

        MatchedCountText = matched.ToString();
    }

    private void UpdateLevelFilter(string level, bool selected)
    {
        if (selected)
        {
            _selectedLevels.Add(level);
        }
        else
        {
            _selectedLevels.Remove(level);
        }

        RebuildVisibleLogs();
    }

    internal static string FormatEntry(AppLogEntry entry) =>
        $"{entry.Timestamp:HH:mm:ss} [{entry.Source}] {entry.Level}: {entry.Message}";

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

/// <summary>日志行：等级配色与图标由 XAML DataTrigger 处理。</summary>
public sealed record LogEntryViewModel(string Source, string Level, string Message, string Timestamp)
{
    /// <summary>G7：等级显示名（info→INFO；Level 保留小写供配色触发器比对）。</summary>
    public string LevelText => DisplayName.LogLevel(Level);
}
