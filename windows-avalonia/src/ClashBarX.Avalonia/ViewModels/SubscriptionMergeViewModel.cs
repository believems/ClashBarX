using System.ComponentModel;
using System.Runtime.CompilerServices;
using System.Windows.Input;
using ClashBarX.Core.Subscriptions;

namespace ClashBarX.Avalonia.ViewModels;

/// <summary>
/// 订阅个性化覆写编辑区模型（源：SubscriptionMergeStore + AppViewModel+SubscriptionMerge 交互）：
/// 草稿与脏标记、最近合并状态行（applied/failed）、保存后内核在跑即热重载
/// （组装链会重新合并——热重载失败阻断、内核保持旧运行态的语义在链内）。
/// </summary>
public sealed class SubscriptionMergeViewModel : INotifyPropertyChanged
{
    private readonly SubscriptionMergeService _service;
    private readonly Func<string, string?> _configPathResolver;
    private readonly Func<bool> _canHotReload;
    private readonly Func<Task> _hotReload;
    private readonly Action<string> _log;

    private string? _editorConfigName;
    private string _editorDraft = string.Empty;
    private string _editorSavedText = string.Empty;
    private string? _statusText;
    private string _statusLevel = string.Empty;   // ok / error
    private bool _isSaving;
    private bool _isRemote;

    public SubscriptionMergeViewModel(
        SubscriptionMergeService service,
        Func<string, string?> configPathResolver,
        Func<bool> canHotReload,
        Func<Task> hotReload,
        Action<string> log)
    {
        _service = service;
        _configPathResolver = configPathResolver;
        _canHotReload = canHotReload;
        _hotReload = hotReload;
        _log = log;
        RevertCommand = new RelayCommand(_ =>
        {
            EditorDraft = _editorSavedText;
            return Task.CompletedTask;
        });
        SaveCommand = new RelayCommand(_ => SaveDraftAsync());
    }

    /// <summary>覆写文件落盘变化（保存）→ 刷新订阅列表个性化徽标。</summary>
    public event Action? OverrideFileChanged;

    /// <summary>远程目标下配置管理只读：保存禁用（源：isRemoteTarget guard；App 层目标切换时同步）。</summary>
    public bool IsRemote
    {
        get => _isRemote;
        set
        {
            if (SetProperty(ref _isRemote, value))
            {
                OnPropertyChanged(nameof(CanSaveDirty));
            }
        }
    }

    /// <summary>编辑窗当前配置名（null = 未打开；源：editorConfigName）。</summary>
    public string? EditorConfigName
    {
        get => _editorConfigName;
        private set => SetProperty(ref _editorConfigName, value);
    }

    /// <summary>覆写草稿（编辑器双向绑定；源：editorDraft）。</summary>
    public string EditorDraft
    {
        get => _editorDraft;
        set
        {
            if (SetProperty(ref _editorDraft, value))
            {
                OnPropertyChanged(nameof(IsDirty));
                OnPropertyChanged(nameof(CanSaveDirty));
            }
        }
    }

    /// <summary>最近一次从磁盘读到 / 写入磁盘的覆写文本，判断草稿是否有未保存修改。</summary>
    private string EditorSavedText
    {
        set
        {
            _editorSavedText = value;
            OnPropertyChanged(nameof(IsDirty));
            OnPropertyChanged(nameof(CanSaveDirty));
        }
    }

    public bool IsDirty => _editorDraft != _editorSavedText;

    /// <summary>保存按钮可用态：有未保存修改且非远程只读。</summary>
    public bool CanSaveDirty => IsDirty && !_isRemote;

    public bool IsSaving
    {
        get => _isSaving;
        private set => SetProperty(ref _isSaving, value);
    }

    /// <summary>最近合并状态行文案（null = 隐藏；源：SubscriptionMergeStatus）。</summary>
    public string? StatusText
    {
        get => _statusText;
        private set
        {
            if (SetProperty(ref _statusText, value))
            {
                OnPropertyChanged(nameof(HasStatus));
            }
        }
    }

    /// <summary>状态行等级（ok/error），XAML DataTrigger 用。</summary>
    public string StatusLevel
    {
        get => _statusLevel;
        private set => SetProperty(ref _statusLevel, value);
    }

    public bool HasStatus => StatusText is { Length: > 0 };

    public ICommand RevertCommand { get; }

    public ICommand SaveCommand { get; }

    /// <summary>
    /// 打开配置的覆写编辑：读既有覆写（无则注释模板引导，保存时才落盘）。
    /// 配置不存在时返回 false（入口不响应）。
    /// </summary>
    public bool OpenFor(string configName)
    {
        string? path = _configPathResolver(configName);
        if (path is null)
        {
            return false;
        }

        try
        {
            EditorDraft = _service.LoadOverrideYaml(path) ?? SubscriptionMergeService.EmptyOverrideTemplate;
        }
        catch (Exception error)
        {
            MarkFailed(error.Message);
            EditorDraft = SubscriptionMergeService.EmptyOverrideTemplate;
        }

        EditorSavedText = EditorDraft;
        EditorConfigName = configName;
        return true;
    }

    /// <summary>关闭编辑窗：清理草稿（状态行保留最近一次合并结果；源：closeSubscriptionMergeEditor）。</summary>
    public void Close()
    {
        EditorConfigName = null;
        EditorDraft = string.Empty;
        EditorSavedText = string.Empty;
    }

    /// <summary>合并产物已应用（源：markApplied——状态行 + 日志）。</summary>
    public void MarkApplied(string configName)
    {
        StatusText = ClashBarX.Core.L10n.CoreL10n.T(
            "merge.status.applied", configName, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss"));
        StatusLevel = "ok";
    }

    /// <summary>合并失败（源：markSubscriptionMergeFailed——状态行 + 日志归因）。</summary>
    public void MarkFailed(string message)
    {
        StatusText = ClashBarX.Core.L10n.CoreL10n.T("merge.status.failed", message);
        StatusLevel = "error";
        _log($"[merge] {ClashBarX.Core.L10n.CoreL10n.T("log.merge.failed", message)}");
    }

    private async Task SaveDraftAsync()
    {
        if (_editorConfigName is not { } configName || !IsDirty || IsSaving)
        {
            return;
        }

        string? path = _configPathResolver(configName);
        if (path is null)
        {
            return;
        }

        IsSaving = true;
        try
        {
            _service.WriteOverride(EditorDraft, path);
            EditorSavedText = EditorDraft;
            OverrideFileChanged?.Invoke();
            if (_canHotReload())
            {
                // 保存后组装链重新合并（内核在跑时热重载；失败语义在链内）
                await _hotReload();
            }
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            MarkFailed(error.Message);
        }
        finally
        {
            IsSaving = false;
        }
    }

    public event PropertyChangedEventHandler? PropertyChanged;

    private void OnPropertyChanged([CallerMemberName] string? propertyName = null) =>
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(propertyName));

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
