using System.Windows.Input;

namespace ClashBarX.Avalonia.ViewModels;

/// <summary>简版命令（UI 交互转发到页面模型）。源：WPF 版同名类平移——WPF 实现经
/// CommandManager.RequerySuggested 做焦点驱动失效，Avalonia 无对应全局服务且
/// canExecute 一律 true（WPF 版同样如此），事件退化为普通存储即可。</summary>
public sealed class RelayCommand : ICommand
{
    private readonly Func<object?, Task> _execute;

    public RelayCommand(Func<object?, Task> execute)
    {
        _execute = execute;
    }

#pragma warning disable CS0067 // Avalonia 无 CommandManager，事件无订阅方属预期
    public event EventHandler? CanExecuteChanged;
#pragma warning restore CS0067

    public bool CanExecute(object? parameter) => true;

    public void Execute(object? parameter) => _ = _execute(parameter);
}
