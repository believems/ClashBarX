using System.Text.Json;
using System.Diagnostics.CodeAnalysis;

namespace ClashBarX.Core.ServiceChecks;

/// <summary>
/// 服务连通性仓库（源：ServiceCheckStore）：条目增删改启停、JSON 持久化（损坏数据容错回空）、
/// 面板打开期间「立即全量刷 + 60s 周期」、关面板即停（取消周期与在途探测）、
/// generation 防竞态（旧探测回调不得写状态）。纯观察不动作：任何结果零联动
///（不改代理设置、不触碰守护、不发通知）。方法约定在 UI 线程调用；
/// StatusChanged 可能从探测线程发出，UI 编组由订阅方承担。
/// 持久化走委托注入（App 层桥接既有 settings 存储，key 语义 service_checks.entries.v1）。
/// </summary>
public sealed class ServiceCheckStore : IDisposable
{
    internal static readonly JsonSerializerOptions JsonOptions = new()
    {
        // camelCase 输出 + 大小写不敏感读：对齐 Mac Codable 的字段形态（id/name/url/isEnabled）
        TypeInfoResolver = Json.ClashBarJsonContext.Default,
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        PropertyNameCaseInsensitive = true,
    };

    private readonly IServiceCheckProber _prober;
    private readonly Func<string>? _loadJson;
    private readonly Action<string>? _persistJson;
    private readonly object _gate = new();

    private List<ServiceCheckEntry> _entries = new();
    private readonly Dictionary<Guid, ServiceCheckStatus> _statuses = new();
    private readonly Dictionary<Guid, (int Generation, CancellationTokenSource Cancellation)> _probes = new();
    private int _nextProbeGeneration;
    private System.Threading.Timer? _refreshTimer;
    private bool _panelPresented;
    private DateTimeOffset? _lastRefreshAt;

    /// <summary>条目列表或启停变化（增删改/启停后）。</summary>
    public event Action? EntriesChanged;

    /// <summary>某条目状态变化（可能从后台线程发出）。</summary>
    public event Action<Guid>? StatusChanged;

    public ServiceCheckStore(
        IServiceCheckProber prober,
        Func<string>? loadJson = null,
        Action<string>? persistJson = null)
    {
        _prober = prober;
        _loadJson = loadJson;
        _persistJson = persistJson;
        Load();
        foreach (ServiceCheckEntry entry in _entries.Where(entry => !entry.IsEnabled))
        {
            _statuses[entry.Id] = ServiceCheckStatus.Disabled;
        }
    }

    public IReadOnlyList<ServiceCheckEntry> Entries
    {
        get
        {
            lock (_gate)
            {
                return _entries.ToList();
            }
        }
    }

    public ServiceCheckEntry? FindEntry(Guid id)
    {
        lock (_gate)
        {
            return _entries.FirstOrDefault(entry => entry.Id == id);
        }
    }

    /// <summary>条目状态（无记录时 Pending，源：statusFor）。</summary>
    public ServiceCheckStatus StatusOf(Guid id)
    {
        lock (_gate)
        {
            return _statuses.GetValueOrDefault(id) ?? ServiceCheckStatus.Pending;
        }
    }

    public void AddEntry(ServiceCheckEntry entry)
    {
        string? snapshot = null;
        lock (_gate)
        {
            if (_entries.Exists(item => item.Id == entry.Id))
            {
                return;
            }

            _entries.Add(entry);
            _statuses[entry.Id] = entry.IsEnabled ? ServiceCheckStatus.Pending : ServiceCheckStatus.Disabled;
            snapshot = PersistLocked();
        }

        Persist(snapshot);
        EntriesChanged?.Invoke();
        if (IsPanelPresented && entry.IsEnabled)
        {
            _ = StartProbeAsync(entry);
        }
    }

    public void UpdateEntry(ServiceCheckEntry entry)
    {
        string? snapshot = null;
        lock (_gate)
        {
            int index = _entries.FindIndex(item => item.Id == entry.Id);
            if (index < 0)
            {
                return;
            }

            CancelProbeLocked(entry.Id);
            _entries[index] = entry;
            _statuses[entry.Id] = entry.IsEnabled ? ServiceCheckStatus.Pending : ServiceCheckStatus.Disabled;
            snapshot = PersistLocked();
        }

        Persist(snapshot);
        EntriesChanged?.Invoke();
        if (IsPanelPresented && entry.IsEnabled)
        {
            _ = StartProbeAsync(entry);
        }
    }

    public void RemoveEntry(Guid id)
    {
        string? snapshot = null;
        lock (_gate)
        {
            CancelProbeLocked(id);
            _statuses.Remove(id);
            _entries.RemoveAll(entry => entry.Id == id);
            snapshot = PersistLocked();
        }

        Persist(snapshot);
        EntriesChanged?.Invoke();
    }

    public void ToggleEnabled(Guid id)
    {
        string? snapshot = null;
        ServiceCheckEntry? toggled = null;
        lock (_gate)
        {
            int index = _entries.FindIndex(entry => entry.Id == id);
            if (index < 0)
            {
                return;
            }

            CancelProbeLocked(id);
            _entries[index] = _entries[index] with { IsEnabled = !_entries[index].IsEnabled };
            toggled = _entries[index];
            _statuses[id] = toggled.IsEnabled ? ServiceCheckStatus.Pending : ServiceCheckStatus.Disabled;
            snapshot = PersistLocked();
        }

        Persist(snapshot);
        EntriesChanged?.Invoke();
        if (toggled is { IsEnabled: true } && IsPanelPresented)
        {
            _ = StartProbeAsync(toggled);
        }
    }

    /// <summary>当前面板是否打开（增改条目的立即探测开关）。</summary>
    public bool IsPanelPresented
    {
        get
        {
            lock (_gate)
            {
                return _panelPresented;
            }
        }
    }

    /// <summary>
    /// 面板可见性挂钩（源：setPanelPresented）：开=立即全量刷+周期刷，关=停周期与在途探测；
    /// 重复同值幂等。
    /// </summary>
    public void SetPanelPresented(bool presented)
    {
        lock (_gate)
        {
            if (_panelPresented == presented)
            {
                return;
            }

            _panelPresented = presented;
        }

        if (presented)
        {
            StartPeriodicRefresh();
        }
        else
        {
            StopPeriodicRefresh();
        }
    }

    /// <summary>启动周期刷新（源：startPeriodicRefresh——先全量一次再 60s 循环）。</summary>
    private void StartPeriodicRefresh()
    {
        StopPeriodicRefresh();
        RefreshAll();
        lock (_gate)
        {
            _refreshTimer = new System.Threading.Timer(
                _ => RefreshIfDue(), null, ServiceCheckConstants.RefreshInterval, ServiceCheckConstants.RefreshInterval);
        }
    }

    private void StopPeriodicRefresh()
    {
        lock (_gate)
        {
            _refreshTimer?.Dispose();
            _refreshTimer = null;
            _nextProbeGeneration++;   // 旧探测回调的 generation 校验随之失效
            foreach ((_, var cancellation) in _probes.Values)
            {
                // Cancel 的回调同步完成后才 Dispose（先 Cancel 后 Dispose 是安全序）；
                // continuation 侧只读 IsCancellationRequested（dispose 后可读）
                cancellation.Cancel();
                cancellation.Dispose();
            }

            _probes.Clear();
        }
    }

    private void RefreshIfDue()
    {
        bool due;
        lock (_gate)
        {
            due = ServiceCheckSchedule.ShouldRefresh(
                _panelPresented, _lastRefreshAt, DateTimeOffset.Now, ServiceCheckConstants.RefreshInterval);
        }

        if (due)
        {
            RefreshAll();
        }
    }

    private void RefreshAll()
    {
        List<(ServiceCheckEntry Entry, bool ShouldProbe)> plan;
        lock (_gate)
        {
            if (!_panelPresented)
            {
                return;
            }

            plan = _entries
                .Select(entry => (entry, entry.IsEnabled))
                .ToList();
            _lastRefreshAt = DateTimeOffset.Now;
            foreach ((ServiceCheckEntry entry, bool _) in plan.Where(item => !item.Item2))
            {
                _statuses[entry.Id] = ServiceCheckStatus.Disabled;
            }
        }

        foreach ((ServiceCheckEntry entry, bool shouldProbe) in plan)
        {
            if (shouldProbe)
            {
                _ = StartProbeAsync(entry);
            }
            else
            {
                StatusChanged?.Invoke(entry.Id);
            }
        }
    }

    /// <summary>
    /// 单条探测（源：startProbe）：旧探测取消 + generation 递增防旧结果覆盖；
    /// 回调写入前四重校验（未取消 + 面板仍开 + generation 匹配 + 条目仍存在），
    /// 关面板后旧回调不得再写状态。
    /// </summary>
    private async Task StartProbeAsync(ServiceCheckEntry entry)
    {
        (int generation, CancellationTokenSource cancellation, bool started) = BeginProbe(entry.Id);
        if (!started)
        {
            cancellation.Dispose();
            return;
        }

        StatusChanged?.Invoke(entry.Id);   // Pending 态（lock 外发）
        ServiceCheckStatus status;
        try
        {
            status = await _prober.ProbeAsync(entry.Url, cancellation.Token).ConfigureAwait(false);
        }
        finally
        {
            // CTS 不在此 dispose：清理方（Cancel/关面板）先 Cancel 后 Dispose，
            // continuation 侧 Dispose 会与清理方 Cancel 竞出 ObjectDisposedException
        }

        lock (_gate)
        {
            if (cancellation.IsCancellationRequested
                || !_panelPresented
                || !_probes.TryGetValue(entry.Id, out (int Generation, CancellationTokenSource _) probe)
                || probe.Generation != generation)
            {
                return;   // 旧代结果或已被新一轮/关面板取代，不覆盖状态（CTS 由清理方处置）
            }

            _probes.Remove(entry.Id);
            cancellation.Dispose();   // 本轮是唯一持有者（探测已完成），移除即释放
            if (!_entries.Exists(item => item.Id == entry.Id))
            {
                return;   // 条目已被删除
            }

            if (_statuses.GetValueOrDefault(entry.Id) != status)
            {
                _statuses[entry.Id] = status;
            }
        }

        StatusChanged?.Invoke(entry.Id);
    }

    private (int Generation, CancellationTokenSource Cancellation, bool Started) BeginProbe(Guid id)
    {
        lock (_gate)
        {
            if (_entries.All(entry => entry.Id != id))
            {
                return (0, new CancellationTokenSource(), false);
            }

            CancelProbeLocked(id);
            int generation = ++_nextProbeGeneration;
            var cancellation = new CancellationTokenSource();
            _statuses[id] = ServiceCheckStatus.Pending;
            _probes[id] = (generation, cancellation);
            return (generation, cancellation, true);
        }
    }

    private void CancelProbeLocked(Guid id)
    {
        if (_probes.Remove(id, out (int _, CancellationTokenSource cancellation) probe))
        {
            probe.cancellation.Cancel();
            probe.cancellation.Dispose();
        }
    }

    /// <summary>lock 内产出持久化快照（null = 无持久化通道或无变化）。</summary>
    [UnconditionalSuppressMessage("Trimming", "IL2026:RequiresUnreferencedCode",
        Justification = "JsonSerializerOptions 已配 ClashBarJsonContext source-gen resolver（批1 架构，JIT/AOT 同路径，未登记类型 JIT 即抛）；Encoder/命名策略等行为仅存在于 options，context 重载无法等价表达")]
    [UnconditionalSuppressMessage("Aot", "IL3050:RequiresDynamicCode",
        Justification = "同上：resolver 为 source-gen，无运行时代码生成")]
    private string? PersistLocked() =>
        _persistJson is null ? null : JsonSerializer.Serialize(_entries, JsonOptions);

    private void Persist(string? snapshot)
    {
        if (snapshot is null)
        {
            return;
        }

        try
        {
            _persistJson?.Invoke(snapshot);   // lock 外回调（App 层桥接 settings 存储）
        }
        catch (Exception error) when (error is IOException or JsonException)
        {
            // 持久化失败静默（源：try? 语义，运行不受影响）
        }
    }

    /// <summary>载入持久化条目（损坏 JSON 容错回空，源：loadEntries 的 try? 回空）。</summary>
    [UnconditionalSuppressMessage("Trimming", "IL2026:RequiresUnreferencedCode",
        Justification = "JsonSerializerOptions 已配 ClashBarJsonContext source-gen resolver（批1 架构，JIT/AOT 同路径，未登记类型 JIT 即抛）；Encoder/命名策略等行为仅存在于 options，context 重载无法等价表达")]
    [UnconditionalSuppressMessage("Aot", "IL3050:RequiresDynamicCode",
        Justification = "同上：resolver 为 source-gen，无运行时代码生成")]
    private void Load()
    {
        if (_loadJson is null)
        {
            return;
        }

        lock (_gate)
        {
            try
            {
                string json = _loadJson();
                if (!string.IsNullOrWhiteSpace(json))
                {
                    List<ServiceCheckEntry>? entries =
                        JsonSerializer.Deserialize<List<ServiceCheckEntry>>(json, JsonOptions);
                    if (entries != null)
                    {
                        _entries = entries;
                    }
                }
            }
            catch (Exception error) when (error is JsonException or InvalidOperationException)
            {
                // 损坏数据按空列表处理
            }
        }
    }

    public void Dispose()
    {
        StopPeriodicRefresh();
    }
}
