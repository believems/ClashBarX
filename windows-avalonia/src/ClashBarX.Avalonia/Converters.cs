using System;
using System.Globalization;
using Avalonia;
using Avalonia.Data.Converters;

namespace ClashBarX.Avalonia;

/// <summary>
/// 页面绑定转换器（源：WPF 版 Converters.cs 收敛平移）：WPF 侧的
/// BoolToVis/StringToVis 作用于 Visibility 枚举，Avalonia 的 IsVisible 直绑 bool
/// （布尔面免转换），仅留字符串非空→可见与布尔反转两个语义。
/// </summary>
public sealed class StringNotEmptyToVisibleConverter : IValueConverter
{
    public static readonly StringNotEmptyToVisibleConverter Instance = new();

    public object? Convert(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is string text ? text.Length > 0 : false;

    public object? ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        AvaloniaProperty.UnsetValue;
}

public sealed class InverseBoolConverter : IValueConverter
{
    public static readonly InverseBoolConverter Instance = new();

    public object? Convert(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is bool flag ? !flag : AvaloniaProperty.UnsetValue;

    public object? ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is bool flag ? !flag : AvaloniaProperty.UnsetValue;
}

/// <summary>数值归零→true（源：WPF DataTrigger HasItems=False 的空态反演；Avalonia 走
/// ItemCount 数值绑定而非触发器）。</summary>
public sealed class ZeroToTrueConverter : IValueConverter
{
    public static readonly ZeroToTrueConverter Instance = new();

    public object? Convert(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is int count ? count == 0 : AvaloniaProperty.UnsetValue;

    public object? ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        AvaloniaProperty.UnsetValue;
}

/// <summary>字符串空→true（TextBox 模板 Watermark 层的显隐判定）。</summary>
public sealed class StringEmptyToTrueConverter : IValueConverter
{
    public static readonly StringEmptyToTrueConverter Instance = new();

    public object? Convert(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is not string { Length: > 0 };

    public object? ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        AvaloniaProperty.UnsetValue;
}

/// <summary>状态种类匹配（源：WPF DataTrigger StatusKind=Value 变色族的替代——Avalonia 无
/// 数据触发器，色值以叠层多实例+各自 DynamicResource 承载，本转换器只做种类命中判定）。</summary>
public sealed class KindMatchesConverter : IValueConverter
{
    public static readonly KindMatchesConverter Instance = new();

    public object? Convert(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is string kind && parameter is string expected
            ? string.Equals(kind, expected, StringComparison.OrdinalIgnoreCase)
            : false;

    public object? ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        AvaloniaProperty.UnsetValue;
}

/// <summary>字符串等值判定（ConverterParameter 命中→true；日志 pill 三色/来源 accent 用）。</summary>
public sealed class StringEqualsConverter : global::Avalonia.Data.Converters.IValueConverter
{
    public static readonly StringEqualsConverter Instance = new();

    public object Convert(object? value, Type targetType, object? parameter, System.Globalization.CultureInfo culture) =>
        string.Equals(value as string, parameter as string, StringComparison.OrdinalIgnoreCase);

    public object ConvertBack(object? value, Type targetType, object? parameter, System.Globalization.CultureInfo culture) =>
        throw new NotSupportedException();
}

/// <summary>字符串不属集合判定（ConverterParameter 逗号分隔；非命中档→true）。</summary>
public sealed class StringNotEqualsAnyConverter : global::Avalonia.Data.Converters.IValueConverter
{
    public static readonly StringNotEqualsAnyConverter Instance = new();

    public object Convert(object? value, Type targetType, object? parameter, System.Globalization.CultureInfo culture)
    {
        string? text = value as string;
        if (parameter is not string list || string.IsNullOrEmpty(list))
        {
            return true;
        }

        foreach (string item in list.Split(','))
        {
            if (string.Equals(text, item.Trim(), StringComparison.OrdinalIgnoreCase))
            {
                return false;
            }
        }

        return true;
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, System.Globalization.CultureInfo culture) =>
        throw new NotSupportedException();
}

/// <summary>数值减常量（B6：内层表 ScrollViewer 动态 MaxWidth = 页根宽 - 边框余量，不写死宽度）。</summary>
public sealed class SubtractConverter : IValueConverter
{
    public static readonly SubtractConverter Instance = new();

    public object? Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        if (value is double d && parameter is string s && double.TryParse(s, NumberStyles.Any, CultureInfo.InvariantCulture, out double sub))
        {
            return Math.Max(0, d - sub);
        }

        return value;
    }

    public object? ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        AvaloniaProperty.UnsetValue;
}

/// <summary>
/// KeyGesture → 人读快捷键串（B2/TL-08）：KeyGesture.ToString 直出键枚举名（Ctrl+OemComma），
/// 这里把 Oem 键映射回按键字符（Ctrl+,）；修饰键照 Ctrl/Shift/Alt/Win 拼接。
/// </summary>
public sealed class KeyGestureDisplayConverter : IValueConverter
{
    public static readonly KeyGestureDisplayConverter Instance = new();

    public object? Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        if (value is not global::Avalonia.Input.KeyGesture gesture)
        {
            return string.Empty;
        }

        var parts = new System.Collections.Generic.List<string>();
        if (gesture.KeyModifiers.HasFlag(global::Avalonia.Input.KeyModifiers.Control))
        {
            parts.Add("Ctrl");
        }

        if (gesture.KeyModifiers.HasFlag(global::Avalonia.Input.KeyModifiers.Shift))
        {
            parts.Add("Shift");
        }

        if (gesture.KeyModifiers.HasFlag(global::Avalonia.Input.KeyModifiers.Alt))
        {
            parts.Add("Alt");
        }

        if (gesture.KeyModifiers.HasFlag(global::Avalonia.Input.KeyModifiers.Meta))
        {
            parts.Add("Win");
        }

        parts.Add(KeyChar(gesture.Key));
        return string.Join("+", parts);
    }

    public object? ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        AvaloniaProperty.UnsetValue;

    private static string KeyChar(global::Avalonia.Input.Key key) => key switch
    {
        global::Avalonia.Input.Key.OemComma => ",",
        global::Avalonia.Input.Key.OemPeriod => ".",
        global::Avalonia.Input.Key.OemMinus => "-",
        global::Avalonia.Input.Key.OemPlus => "+",
        _ => key.ToString(),
    };
}
