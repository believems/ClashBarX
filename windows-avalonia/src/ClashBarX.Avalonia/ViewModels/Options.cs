namespace ClashBarX.Avalonia.ViewModels;

/// <summary>枚举下拉选项（源：WPF 版 ConnectionsPageViewModel.cs 的同名 record 平移；
/// ComboBox 经 ItemTemplate 显 Label、SelectedItem 绑定适配属性取 Value——Avalonia 无
/// WPF 的 DisplayMemberPath/SelectedValuePath，选项对象直选）。</summary>
public sealed record EnumOption<TEnum>(string Label, TEnum Value)
    where TEnum : struct, Enum;

/// <summary>字符串值下拉选项（源：WPF 版 RulesPageViewModel.cs 的同名 record 平移）。</summary>
public sealed record PolicyOption(string Label, string? Value);
