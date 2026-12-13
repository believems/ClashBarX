using Avalonia.Controls;

namespace ClashBarX.Avalonia;

// x:Class 落点（AOT 必需，终验实证）：运行时 new ResourceInclude 走 uri 动态加载，NativeAOT
// 下抛 XamlLoadException「No precompiled XAML found」（JIT 有反射回退掩盖）；语言字典挂
// x:Class（文件名=类名，Avalonia 类型加载按名推 uri）+ ctor 调 Load(this)（类型加载链，
// 窗体同款），AppearanceManager 直接实例化替换，标记键整本替换语义不变。

public partial class StringsZhHans : ResourceDictionary
{
    public StringsZhHans() => global::Avalonia.Markup.Xaml.AvaloniaXamlLoader.Load(this);
}

public partial class StringsEn : ResourceDictionary
{
    public StringsEn() => global::Avalonia.Markup.Xaml.AvaloniaXamlLoader.Load(this);
}
