using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Windows.Input;
using ClashBarX.Core.L10n;
using ClashBarX.Core.ServiceChecks;

namespace ClashBarX.Avalonia.ViewModels;

/// <summary>
/// 服务连通性行 VM（源：ServiceChecksSectionView 的 entryRow）：单行紧凑展示
/// 状态点/服务名/状态文本；启停与状态由 ApplyStatus/ApplyEntries 驱动，
/// 行操作命令经区块 VM 上抛（探测调度由装配层的 ServiceCheckStore 承担，视图不建任务）。
/// </summary>
public sealed class ServiceCheckRowViewModel : INotifyPropertyChanged
{
    private readonly ServiceChecksSectionViewModel _owner;
    private string _statusKind = "idle";
    private string _statusText = "";
    private string? _statusToolTip;

    public ServiceCheckRowViewModel(ServiceChecksSectionViewModel owner, ServiceCheckEntry entry)
    {
        _owner = owner;
        Id = entry.Id;
        Name = entry.Name;
        IsEnabled = entry.IsEnabled;
        _statusText = entry.IsEnabled ? CoreL10n.T("service_check.pending") : CoreL10n.T("service_check.disabled");
        EditCommand = new SectionRelayCommand(_ =>
        {
            if (_owner.FindEntryFor(Id) is { } current)
            {
                owner.BeginEdit(current);
            }
        });
        ToggleCommand = new SectionRelayCommand(_ => owner.RequestToggle(Id));
        RemoveCommand = new SectionRelayCommand(_ => owner.RequestRemove(Id));
    }

    public Guid Id { get; }

    public string Name { get; }

    public bool IsEnabled { get; }

    public ICommand EditCommand { get; }

    public ICommand ToggleCommand { get; }

    public ICommand RemoveCommand { get; }

    /// <summary>状态类别（"ok"/"failed"/"idle"——XAML 据此切状态点与文本颜色）。</summary>
    public string StatusKind
    {
        get => _statusKind;
        private set
        {
            if (_statusKind == value)
            {
                return;
            }

            _statusKind = value;
            Raise(nameof(StatusKind));
        }
    }

    /// <summary>状态文本（延迟 ms / 失败短消息 / 检测中 / 已停用）。</summary>
    public string StatusText
    {
        get => _statusText;
        private set
        {
            if (_statusText == value)
            {
                return;
            }

            _statusText = value;
            Raise(nameof(StatusText));
        }
    }

    /// <summary>失败详情 ToolTip（非失败态为 null，XAML 不显示）。</summary>
    public string? StatusToolTip
    {
        get => _statusToolTip;
        private set
        {
            if (_statusToolTip == value)
            {
                return;
            }

            _statusToolTip = value;
            Raise(nameof(StatusToolTip));
        }
    }

    /// <summary>行右键菜单文案（随区块 RefreshLanguage 重算）。</summary>
    public string EditLabel => CoreL10n.T("service_check.edit");

    public string ToggleLabel => IsEnabled ? CoreL10n.T("service_check.disable") : CoreL10n.T("service_check.enable");

    public string RemoveLabel => CoreL10n.T("service_check.remove");

    /// <summary>状态回填（探测结果到达时；对齐 statusText 的四态分支）。</summary>
    public void ApplyStatus(ServiceCheckStatus status)
    {
        switch (status.Kind)
        {
            case ServiceCheckStatusKind.Ok:
                StatusKind = "ok";
                StatusText = $"{status.LatencyMs} ms";   // 对齐代理页延迟先例（FormatDelay 的 "{n} ms"）
                StatusToolTip = null;
                break;
            case ServiceCheckStatusKind.Failed:
                StatusKind = "failed";
                StatusText = status.Message;
                StatusToolTip = CoreL10n.T("service_check.error_tooltip", status.Message);
                break;
            case ServiceCheckStatusKind.Pending:
                StatusKind = "idle";
                StatusText = CoreL10n.T("service_check.pending");
                StatusToolTip = null;
                break;
            default:
                StatusKind = "idle";
                StatusText = CoreL10n.T("service_check.disabled");
                StatusToolTip = null;
                break;
        }
    }

    /// <summary>语言切换重算行文案（状态文本随下一次状态回填或刷新自然更新）。</summary>
    public void RefreshLanguage() => Raise(nameof(EditLabel), nameof(ToggleLabel), nameof(RemoveLabel));

    public event PropertyChangedEventHandler? PropertyChanged;

    private void Raise(params string[] propertyNames)
    {
        foreach (string name in propertyNames)
        {
            PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
        }
    }
}

/// <summary>
/// 服务连通性区块 VM（源：ServiceChecksSectionView）：行集合、添加/编辑两字段表单
///（非法输入确认按钮 disabled）、空态短句；条目操作与提交经事件上抛 App 装配层，
/// 落到 ServiceCheckStore（探测启停挂主窗可见性，VM 不感知调度）。
/// </summary>
public sealed class ServiceChecksSectionViewModel : INotifyPropertyChanged
{
    private readonly Func<Guid, ServiceCheckEntry?> _findEntry;
    private ServiceCheckEntry? _editingOriginal;
    private bool _isFormVisible;
    private string _draftName = "";
    private string _draftUrl = "";

    public ServiceChecksSectionViewModel(Func<Guid, ServiceCheckEntry?> findEntry)
    {
        _findEntry = findEntry;
        BeginAddCommand = new SectionRelayCommand(_ => BeginAdd());
        ConfirmCommand = new SectionRelayCommand(_ => ConfirmDraft(), _ => CanConfirm);
        CancelFormCommand = new SectionRelayCommand(_ => CancelForm());
    }

    /// <summary>用户确认表单（添加或编辑；编辑态保留原 isEnabled——源：confirmDraft）。</summary>
    public event Action<ServiceCheckEntry>? EntryCommitRequested;

    /// <summary>用户请求启停条目。</summary>
    public event Action<Guid>? EntryToggleRequested;

    /// <summary>用户请求删除条目。</summary>
    public event Action<Guid>? EntryRemoveRequested;

    public ObservableCollection<ServiceCheckRowViewModel> Rows { get; } = new();

    public SectionRelayCommand BeginAddCommand { get; }

    public SectionRelayCommand ConfirmCommand { get; }

    public SectionRelayCommand CancelFormCommand { get; }

    public bool HasEntries => Rows.Count > 0;

    public bool HasNoEntries => Rows.Count == 0;

    // ---- 区块文案（CoreL10n；语言切换时 RefreshLanguage 重算） ----

    public string SectionTitle => CoreL10n.T("service_check.section_title");

    public string SectionToolTip => CoreL10n.T("service_check.section_tooltip");

    public string EmptyText => CoreL10n.T("service_check.empty");

    public string AddLabel => CoreL10n.T("service_check.add");

    public string NamePlaceholder => CoreL10n.T("service_check.name_placeholder");

    public string UrlPlaceholder => CoreL10n.T("service_check.url_placeholder");

    public string CancelLabel => CoreL10n.T("service_check.cancel");

    // ---- 表单 ----

    public bool IsFormVisible
    {
        get => _isFormVisible;
        private set
        {
            if (_isFormVisible == value)
            {
                return;
            }

            _isFormVisible = value;
            Raise(nameof(IsFormVisible));
        }
    }

    public bool IsEditing => _editingOriginal != null;

    public string DraftName
    {
        get => _draftName;
        set
        {
            if (_draftName == value)
            {
                return;
            }

            _draftName = value;
            Raise(nameof(DraftName), nameof(IsDraftNameEmpty));
            RaiseCanConfirm();
        }
    }

    public string DraftUrl
    {
        get => _draftUrl;
        set
        {
            if (_draftUrl == value)
            {
                return;
            }

            _draftUrl = value;
            Raise(nameof(DraftUrl), nameof(IsDraftUrlEmpty));
            RaiseCanConfirm();
        }
    }

    /// <summary>占位提示显隐（空输入时显示，对齐订阅链接输入框的覆盖先例）。</summary>
    public bool IsDraftNameEmpty => _draftName.Length == 0;

    public bool IsDraftUrlEmpty => _draftUrl.Length == 0;

    /// <summary>确认按钮标题（添加/保存随编辑态；源：confirmTitle）。</summary>
    public string ConfirmTitle => IsEditing ? CoreL10n.T("service_check.save") : CoreL10n.T("service_check.confirm");

    /// <summary>表单输入可确认（源：validatedDraft != nil 驱动 disabled）。</summary>
    public bool CanConfirm => ServiceCheckEntry.TryValidate(_draftName, _draftUrl) != null;

    public void BeginAdd()
    {
        _editingOriginal = null;
        DraftName = "";
        DraftUrl = "";
        IsFormVisible = true;
        Raise(nameof(IsEditing), nameof(ConfirmTitle));
    }

    public void BeginEdit(ServiceCheckEntry entry)
    {
        _editingOriginal = entry;
        DraftName = entry.Name;
        DraftUrl = entry.Url.ToString();
        IsFormVisible = true;
        Raise(nameof(IsEditing), nameof(ConfirmTitle));
    }

    public void CancelForm()
    {
        _editingOriginal = null;
        DraftName = "";
        DraftUrl = "";
        IsFormVisible = false;
        Raise(nameof(IsEditing), nameof(ConfirmTitle));
    }

    /// <summary>确认表单：校验失败不动（按钮已 disabled，防御性返回）；编辑保留原 isEnabled。</summary>
    public void ConfirmDraft()
    {
        ServiceCheckEntry? draft = ServiceCheckEntry.TryValidate(_draftName, _draftUrl);
        if (draft == null)
        {
            return;
        }

        if (_editingOriginal is { } original)
        {
            draft = draft with { Id = original.Id, IsEnabled = original.IsEnabled };
        }

        EntryCommitRequested?.Invoke(draft);
        CancelForm();
    }

    // ---- 状态回填（装配层订阅 store 事件后调用） ----

    /// <summary>整体重建行集合（条目增删改/启停后；对齐 ForEach(entries)）。</summary>
    public void ApplyEntries(IReadOnlyList<ServiceCheckEntry> entries)
    {
        Rows.Clear();
        foreach (ServiceCheckEntry entry in entries)
        {
            var row = new ServiceCheckRowViewModel(this, entry);
            Rows.Add(row);
        }

        Raise(nameof(HasEntries), nameof(HasNoEntries));
    }

    /// <summary>单行状态回填（探测结果到达）。</summary>
    public void ApplyStatus(Guid id, ServiceCheckStatus status)
    {
        ServiceCheckRowViewModel? row = Rows.FirstOrDefault(item => item.Id == id);
        row?.ApplyStatus(status);
    }

    /// <summary>语言切换重算文案（状态文本在下次状态回填时自然更新）。</summary>
    public void RefreshLanguage()
    {
        Raise(
            nameof(SectionTitle), nameof(SectionToolTip), nameof(EmptyText), nameof(AddLabel),
            nameof(NamePlaceholder), nameof(UrlPlaceholder), nameof(CancelLabel), nameof(ConfirmTitle));
        foreach (ServiceCheckRowViewModel row in Rows)
        {
            row.RefreshLanguage();
        }
    }

    internal ServiceCheckEntry? FindEntryFor(Guid id) => _findEntry(id);

    internal void RequestToggle(Guid id) => EntryToggleRequested?.Invoke(id);

    internal void RequestRemove(Guid id) => EntryRemoveRequested?.Invoke(id);

    private void RaiseCanConfirm()
    {
        Raise(nameof(CanConfirm));
        ConfirmCommand.RaiseCanExecuteChanged();
    }

    public event PropertyChangedEventHandler? PropertyChanged;

    private void Raise(params string[] propertyNames)
    {
        foreach (string name in propertyNames)
        {
            PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
        }
    }
}

/// <summary>区块同步命令（canExecute 由 VM 主动失效，比 CommandManager 焦点驱动更即时）。</summary>
public sealed class SectionRelayCommand : ICommand
{
    private readonly Action<object?> _execute;
    private readonly Func<object?, bool>? _canExecute;

    public SectionRelayCommand(Action<object?> execute, Func<object?, bool>? canExecute = null)
    {
        _execute = execute;
        _canExecute = canExecute;
    }

    public event EventHandler? CanExecuteChanged;

    public bool CanExecute(object? parameter) => _canExecute?.Invoke(parameter) ?? true;

    public void Execute(object? parameter) => _execute(parameter);

    public void RaiseCanExecuteChanged() => CanExecuteChanged?.Invoke(this, EventArgs.Empty);
}
