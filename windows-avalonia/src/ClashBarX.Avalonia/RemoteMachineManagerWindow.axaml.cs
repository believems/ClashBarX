using Avalonia.Controls;
using Avalonia.Threading;
using Avalonia.Interactivity;
using ClashBarX.Avalonia.ViewModels;
using ClashBarX.Core.Remote;

namespace ClashBarX.Avalonia;

/// <summary>
/// 远程机器管理窗（FR-W03+W04 / WPF RemoteMachineManagerWindow 平移）：列表视图
/// （本机行+机器行状态点+添加）与编辑表单互斥切换；增删改/切换目标经事件上抛 App
/// 装配层。开窗起 5s 周期连通性探测（源 onAppear/onDisappear），关窗即停。
/// </summary>
public partial class RemoteMachineManagerWindow : Window
{
    private RemoteMachineManagerViewModel _viewModel = null!;
    private RemoteMachineStore _store = null!;

    /// <summary>用户保存表单（既有 id 走更新，新 id 走新增，由 App 层判定）。</summary>
    public event Action<RemoteMachine>? MachineSaved;

    /// <summary>用户请求删除机器。</summary>
    public event Action<Guid>? MachineDeleted;

    /// <summary>用户请求切换目标（null = 本机）。</summary>
    public event Action<Guid?>? SwitchTargetRequested;

    public RemoteMachineManagerWindow()
    {
        InitializeComponent();
    }

    /// <summary>装配 store 并模态显示前的整备（无参 ctor 供 XAML 运行时加载器兼容）。</summary>
    public void Attach(RemoteMachineStore store)
    {
        _store = store;
        _viewModel = new RemoteMachineManagerViewModel();
        _viewModel.SaveRequested += machine => MachineSaved?.Invoke(machine);
        _viewModel.DeleteRequested += id => MachineDeleted?.Invoke(id);
        _viewModel.SwitchTargetRequested += id => SwitchTargetRequested?.Invoke(id);
        _store.MachinesChanged += OnMachinesChanged;
        _store.StatusChanged += OnStatusChanged;

        DataContext = _viewModel;
        LocalControllerText.Text = "127.0.0.1:9090";
        RebuildRows();
        _store.CheckAllConnectivity();
        _store.StartPeriodicChecks();

        Closed += (_, _) =>
        {
            _store.MachinesChanged -= OnMachinesChanged;
            _store.StatusChanged -= OnStatusChanged;
            _store.StopPeriodicChecks();
        };
    }

    // 状态事件可能自探测线程发出：编组进 UI 线程再动行集合（源注释约定）

    private void OnMachinesChanged() => Dispatcher.UIThread.Post(RebuildRows);

    private void OnStatusChanged(Guid machineId) => Dispatcher.UIThread.Post(() =>
        _viewModel.ApplyStatus(machineId, _store.StatusOf(machineId), _store.ActiveMachineId));

    private void RebuildRows() =>
        _viewModel.RebuildRows(_store.Machines, _store.ActiveMachineId, _store.StatusOf);

    private void OnAddClick(object? sender, RoutedEventArgs e) => _viewModel.BeginAdd();

    private void OnRowEditClick(object? sender, RoutedEventArgs e)
    {
        if ((sender as Control)?.DataContext is RemoteMachineRowViewModel row)
        {
            _viewModel.BeginEdit(row.Machine);
        }
    }

    private void OnRowDeleteClick(object? sender, RoutedEventArgs e)
    {
        if ((sender as Control)?.DataContext is RemoteMachineRowViewModel row)
        {
            _viewModel.RequestDelete(row.Id);
        }
    }

    private void OnRowSwitchClick(object? sender, RoutedEventArgs e)
    {
        if ((sender as Control)?.DataContext is RemoteMachineRowViewModel row)
        {
            _viewModel.RequestSwitchTarget(row.Id);
        }
    }

    private void OnSwitchLocalClick(object? sender, RoutedEventArgs e) =>
        _viewModel.RequestSwitchTarget(null);

    private void OnBackClick(object? sender, RoutedEventArgs e) => _viewModel.CancelEdit();

    private void OnSaveClick(object? sender, RoutedEventArgs e) => _viewModel.Save();

    private void OnCloseClick(object? sender, RoutedEventArgs e) => Close();
}
