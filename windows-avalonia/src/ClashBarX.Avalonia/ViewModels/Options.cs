namespace ClashBarX.Avalonia.ViewModels;

/// <summary>下拉选项公共基（批 A G2：ComboBox 无 ItemTemplate 时 ContentPresenter 回退
/// ToString 显文案——基类覆写 ToString 为 Label，选中项/下拉项/UIA 名三通；
/// 泛型 EnumOption 无法作 x:DataType（编译绑定不支持泛型实例化），基类亦供共享模板取 Label）。</summary>
public abstract record OptionBase(string Label)
{
    public override string ToString() => Label;
}

/// <summary>枚举下拉选项（源：WPF 版 ConnectionsPageViewModel.cs 的同名 record 平移；
/// ComboBox 经 ItemTemplate 显 Label、SelectedItem 绑定适配属性取 Value——Avalonia 无
/// WPF 的 DisplayMemberPath/SelectedValuePath，选项对象直选）。</summary>
public sealed record EnumOption<TEnum>(string Label, TEnum Value) : OptionBase(Label)
    where TEnum : struct, Enum
{
    // 派生 record 会合成自己的 ToString 覆写（打印全属性）盖过基类——必须显式再覆写
    public override string ToString() => Label;
}

/// <summary>字符串值下拉选项（源：WPF 版 RulesPageViewModel.cs 的同名 record 平移）。</summary>
public sealed record PolicyOption(string Label, string? Value) : OptionBase(Label)
{
    public override string ToString() => Label;
}
