using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Linq;
using System.Runtime.CompilerServices;
using ClashBarX.Core.Process;

namespace ClashBarX.ViewModels;

/// <summary>进程选择项（枚举产物 pid＋路径）。</summary>
public sealed record ProcessChoiceViewModel(int Pid, string Path);

/// <summary>账本条目行 VM（kind/value/target/enabled 全可编辑；target 带 kind 不再硬编码 basic）。</summary>
public sealed class ProcessEntryViewModel : INotifyPropertyChanged
{
    private bool _enabled;
    private string _kind;
    private string _value;
    private ProcessTarget _selectedTarget;

    public ProcessEntryViewModel(ProcessEntry entry, IReadOnlyList<string>? kinds = null, ObservableCollection<ProcessTarget>? targets = null)
    {
        Id = entry.Id;
        Original = entry.Original;
        AppName = entry.AppName;
        Path = entry.Path;
        Kinds = kinds ?? ProcessKinds.All;
        Targets = targets ?? new ObservableCollection<ProcessTarget>();
        _kind = entry.Key.Kind;
        _value = entry.Key.Value;
        _enabled = entry.Enabled;
        _selectedTarget = entry.Target ?? ProcessTarget.Direct;
    }

    public Guid Id { get; }
    public ProcessKey? Original { get; }
    public string? AppName { get; }
    public string? Path { get; }

    /// <summary>共享匹配类型集（父 VM 注入，kind ComboBox 数据源）。</summary>
    public IReadOnlyList<string> Kinds { get; }

    /// <summary>共享会话目标集（父 VM 注入同一实例，target ComboBox 数据源；LoadTargets 刷新随动）。</summary>
    public ObservableCollection<ProcessTarget> Targets { get; }

    public string Kind
    {
        get => _kind;
        set => SetProperty(ref _kind, value);
    }

    public string Value
    {
        get => _value;
        set => SetProperty(ref _value, value);
    }

    public ProcessTarget SelectedTarget
    {
        get => _selectedTarget;
        set => SetProperty(ref _selectedTarget, value);
    }

    public bool Enabled
    {
        get => _enabled;
        set => SetProperty(ref _enabled, value);
    }

    public ProcessEntry ToEntry() =>
        new(Id, Original, new ProcessKey(Kind, Value, Array.Empty<string>()),
            SelectedTarget, Enabled, AppName, Path);

    public event PropertyChangedEventHandler? PropertyChanged;

    private bool SetProperty<T>(ref T field, T value, [CallerMemberName] string? name = null)
    {
        if (EqualityComparer<T>.Default.Equals(field, value))
        {
            return false;
        }

        field = value;
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
        return true;
    }
}

/// <summary>W7 进程覆写账本 VM（源：AppViewModel+ProcessOverrides 等价语义：draft/revision/save）。
/// 保存委托/枚举委托/读账本委托/读目标集委托注入（可测）。Kinds 六类键＋Targets 会话目标集（direct/reject/group/node）。</summary>
public sealed class ProcessOverridesViewModel : INotifyPropertyChanged
{
    private bool _enabled;
    private bool _isAdding;
    private bool _isRefreshing;
    private string _searchText = "";
    private ProcessChoiceViewModel? _selectedChoice;
    private int _revision;
    private string _message = "";

    public Func<ProcessBook>? ReadBook { get; set; }
    public Func<IReadOnlyList<ProcessChoiceViewModel>>? EnumerateProcesses { get; set; }
    public Func<ProcessBook, Task<bool>>? SaveRequested { get; set; }
    public Func<IReadOnlyList<ProcessTarget>>? ReadTargets { get; set; }

    public ObservableCollection<ProcessEntryViewModel> Entries { get; } = new();
    public ObservableCollection<ProcessChoiceViewModel> Choices { get; } = new();
    public ObservableCollection<ProcessChoiceViewModel> FilteredChoices { get; } = new();
    public ObservableCollection<ProcessTarget> Targets { get; } = new();

    public IReadOnlyList<string> Kinds { get; } = ProcessKinds.All;

    public bool Enabled
    {
        get => _enabled;
        set => SetProperty(ref _enabled, value);
    }

    /// <summary>添加态（对齐 Mac ProcessPanel.adding：点「添加规则」才显进程列表/本地浏览，默认收起）。</summary>
    public bool IsAdding
    {
        get => _isAdding;
        set => SetProperty(ref _isAdding, value);
    }

    /// <summary>首添且覆写关闭须提示开启（对齐 Mac ProcessPanel.firstAdd：draft.records.isEmpty && !enabled）；添加前取值。</summary>
    public bool ShouldPromptEnableOnAdd => Entries.Count == 0 && !Enabled;

    /// <summary>进程搜索词（对齐 Mac ProcessPicker.query：按路径包含过滤下拉，大小写不敏感）。</summary>
    public string SearchText
    {
        get => _searchText;
        set
        {
            if (SetProperty(ref _searchText, value))
            {
                RebuildFilteredChoices();
            }
        }
    }

    /// <summary>刷新进行中（按钮禁用＋文案反馈，防连点）。</summary>
    public bool IsRefreshing
    {
        get => _isRefreshing;
        set => SetProperty(ref _isRefreshing, value);
    }

    /// <summary>下拉选中进程（内嵌搜索弹层的 ListBox 回写；添加规则取此）。</summary>
    public ProcessChoiceViewModel? SelectedChoice
    {
        get => _selectedChoice;
        set
        {
            if (SetProperty(ref _selectedChoice, value))
            {
                OnPropertyChanged(nameof(PickerDisplayPath));
            }
        }
    }

    /// <summary>选择框显示文本（选中进程路径，未选为空）。</summary>
    public string PickerDisplayPath => _selectedChoice?.Path ?? "";

    public int Revision
    {
        get => _revision;
        private set => SetProperty(ref _revision, value);
    }

    public string Message
    {
        get => _message;
        private set => SetProperty(ref _message, value);
    }

    public void Load(ProcessBook book)
    {
        _enabled = book.Enabled;
        _revision = book.Revision;
        Entries.Clear();
        foreach (ProcessEntry entry in book.Records)
        {
            Entries.Add(new ProcessEntryViewModel(entry, Kinds, Targets));
        }

        OnPropertyChanged(nameof(Enabled));
        OnPropertyChanged(nameof(Revision));
    }

    /// <summary>装载会话目标集（ProcessSource.Targets：direct/reject＋group/node 全集）。</summary>
    public void LoadTargets()
    {
        Targets.Clear();
        IReadOnlyList<ProcessTarget> targets = ReadTargets?.Invoke() ?? new[] { ProcessTarget.Direct, ProcessTarget.Reject };
        foreach (ProcessTarget target in targets)
        {
            Targets.Add(target);
        }

        OnPropertyChanged(nameof(Targets));
    }

    public void RefreshChoices()
    {
        if (EnumerateProcesses is null)
        {
            return;
        }

        SetChoices(EnumerateProcesses());
    }

    /// <summary>填充进程全集并按当前搜索词重建过滤集（供异步刷新在 UI 线程落数据）。
    /// 按路径去重＋排序（对齐 Mac ProcessChoice.distinct：覆写按路径匹配，同路径多实例只留一条）。</summary>
    public void SetChoices(IReadOnlyList<ProcessChoiceViewModel> choices)
    {
        Choices.Clear();
        foreach (ProcessChoiceViewModel choice in choices
                     .GroupBy(c => c.Path, StringComparer.OrdinalIgnoreCase)
                     .Select(g => g.First())
                     .OrderBy(c => c.Path, StringComparer.OrdinalIgnoreCase))
        {
            Choices.Add(choice);
        }

        RebuildFilteredChoices();
    }

    private void RebuildFilteredChoices()
    {
        FilteredChoices.Clear();
        string query = _searchText.Trim();
        foreach (ProcessChoiceViewModel choice in Choices)
        {
            if (query.Length == 0 || choice.Path.Contains(query, StringComparison.OrdinalIgnoreCase))
            {
                FilteredChoices.Add(choice);
            }
        }
    }

    public void AddEntry(string kind, string value, string target, string? path = null)
    {
        var entry = new ProcessEntry(Guid.NewGuid(), null,
            new ProcessKey(kind, value, Array.Empty<string>()),
            ResolveTarget(target), true, null, path);
        Entries.Add(new ProcessEntryViewModel(entry, Kinds, Targets));
    }

    public void RemoveEntry(Guid id)
    {
        ProcessEntryViewModel? row = Entries.FirstOrDefault(e => e.Id == id);
        if (row is not null)
        {
            Entries.Remove(row);
        }
    }

    public ProcessBook BuildDraft() =>
        new(1, Revision, Enabled, Entries.Select(e => e.ToEntry()).ToList());

    public async Task<bool> SaveAsync()
    {
        if (SaveRequested is null)
        {
            return false;
        }

        bool ok = await SaveRequested(BuildDraft());
        Message = ok ? "saved" : "failed";
        if (ok && ReadBook is not null)
        {
            Load(ReadBook());
        }

        return ok;
    }

    private ProcessTarget ResolveTarget(string name)
    {
        if (name == ProcessTarget.Direct.Name)
        {
            return ProcessTarget.Direct;
        }

        if (name == ProcessTarget.Reject.Name)
        {
            return ProcessTarget.Reject;
        }

        foreach (ProcessTarget target in Targets)
        {
            if (target.Name == name)
            {
                return target;
            }
        }

        return new ProcessTarget(ProcessTarget.Node, name);
    }

    public event PropertyChangedEventHandler? PropertyChanged;

    private void OnPropertyChanged(string? name) =>
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));

    private bool SetProperty<T>(ref T field, T value, [CallerMemberName] string? name = null)
    {
        if (EqualityComparer<T>.Default.Equals(field, value))
        {
            return false;
        }

        field = value;
        OnPropertyChanged(name);
        return true;
    }
}
