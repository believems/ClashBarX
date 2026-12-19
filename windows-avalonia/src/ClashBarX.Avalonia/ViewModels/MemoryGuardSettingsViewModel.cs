using System.ComponentModel;
using System.Runtime.CompilerServices;
using ClashBarX.Core.L10n;
using ClashBarX.Core.MemoryGuard;

namespace ClashBarX.Avalonia.ViewModels;

/// <summary>
/// 内核内存守护设置区模型（IL3QHI，MEMORY 稿 §2.3：五档选择，默认关闭 BOSS 已拍 D1）。
/// 档位变更＝重新启用守护（App 层据此重置状态机＋持久化）；熔断后重设档位即恢复（D3）。
/// </summary>
public sealed class MemoryGuardSettingsViewModel : INotifyPropertyChanged
{
    private MemoryGuardLevel _level = MemoryGuardLevel.Off;

    public IReadOnlyList<EnumOption<MemoryGuardLevel>> LevelOptions { get; } = Enum.GetValues<MemoryGuardLevel>()
        .Select(level => new EnumOption<MemoryGuardLevel>(CoreL10n.T(level.LabelKey()), level))
        .ToList();

    /// <summary>档位变化（参数为新档位）——App 层据此重置状态机并持久化。</summary>
    public event Action<MemoryGuardLevel>? LevelChanged;

    public EnumOption<MemoryGuardLevel>? SelectedLevelOption
    {
        get => LevelOptions.FirstOrDefault(option => option.Value == _level);
        set
        {
            if (value is { } option && SetProperty(ref _level, option.Value))
            {
                LevelChanged?.Invoke(option.Value);
            }
        }
    }

    /// <summary>从持久化设置恢复初始状态（不触发 LevelChanged 事件）。</summary>
    public void Restore(MemoryGuardLevel level)
    {
        _level = level;
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(SelectedLevelOption)));
    }

    /// <summary>持久化值解析：Windows 枚举名 ToString（大小写不敏感），无效值回退 Off（批 A 同型）。</summary>
    internal static MemoryGuardLevel ParseLevel(string? value) =>
        Enum.TryParse(value, ignoreCase: true, out MemoryGuardLevel level) && Enum.IsDefined(level)
            ? level
            : MemoryGuardLevel.Off;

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
