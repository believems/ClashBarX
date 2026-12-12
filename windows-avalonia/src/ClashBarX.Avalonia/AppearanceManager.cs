using Avalonia;
using Avalonia.Controls;
using Avalonia.Markup.Xaml;
using Avalonia.Markup.Xaml.Styling;
using Avalonia.Styling;
using ClashBarX.Avalonia.ViewModels;
using ClashBarX.Core.L10n;
// 根命名空间 ClashBarX.Avalonia 与框架 Avalonia 撞名：ThemeVariant 走全局限定别名（批2 同款口径）
using ThemeVariant = global::Avalonia.Styling.ThemeVariant;

namespace ClashBarX.Avalonia;

/// <summary>
/// 外观/语言应用器（源：WPF 版 AppearanceManager 平移）。主题走 Avalonia
/// RequestedThemeVariant（System=null 跟随系统实时切换，Light/Dark 强制），色板由批2
/// Theme.axaml 的 ThemeDictionaries 按变体取用；语言沿用 WPF 的标记键整本替换法——
/// 在 Application.Resources.MergedDictionaries 中找含标记键的字典换成本语言字典，
/// DynamicResource 即时重解析（与 WPF ReplaceDictionary 同语义）。
/// </summary>
internal static class AppearanceManager
{
    /// <summary>语言字典标记键（WPF 版同名键平移；字典整本替换的定位锚）。</summary>
    private const string StringsMarkerKey = "ClashBarX.Strings";

    private static readonly Uri ZhHansUri = new("avares://ClashBarX.Avalonia/Strings/zh-Hans.axaml");
    private static readonly Uri EnUri = new("avares://ClashBarX.Avalonia/Strings/en.axaml");

    public static void ApplyTheme(AppAppearanceMode mode)
    {
        if (Application.Current is null)
        {
            return;
        }

        // System = 清除强制（跟随系统深浅，切换即时生效）；显式 Light/Dark 强制
        Application.Current.RequestedThemeVariant = mode switch
        {
            AppAppearanceMode.Light => ThemeVariant.Light,
            AppAppearanceMode.Dark => ThemeVariant.Dark,
            _ => null,
        };
        FatalLog.Info($"theme-applied mode={mode} variant={Application.Current.ActualThemeVariant}");
    }

    public static void ApplyLanguage(AppLanguage language)
    {
        if (Application.Current is null)
        {
            return;
        }

        Uri uri = language == AppLanguage.English ? EnUri : ZhHansUri;
        // 构造参数是 baseUri（相对解析基准），Source 才是字典地址——漏设 Source 则
        // TryGetResource 即抛「ResourceInclude.Source must be set」（真机实证）
        var replacement = new ResourceInclude(uri) { Source = uri };
        ReplaceStringsDictionary(replacement);
        CoreL10n.Language = language == AppLanguage.English ? CoreLanguage.English : CoreLanguage.ChineseSimplified;
        FatalLog.Info($"language-applied {language} marker={CurrentLanguageMarker()}");
    }

    /// <summary>标记键定位整本替换（WPF ReplaceDictionary 同语义：找不到标记则追加）。
    /// MergedDictionaries 元素面为 IResourceProvider（ResourceInclude 加载态经 Loaded 取字典）。</summary>
    private static void ReplaceStringsDictionary(ResourceInclude replacement)
    {
        IList<IResourceProvider> merged = Application.Current!.Resources.MergedDictionaries;
        int index = IndexOfStringsDictionary(merged);
        if (index < 0)
        {
            merged.Add(replacement);
        }
        else
        {
            merged[index] = replacement;
        }
    }

    /// <summary>当前语言字典的标记值（zh-Hans / en；找不到返回 null）。</summary>
    public static string? CurrentLanguageMarker()
    {
        if (Application.Current is null)
        {
            return null;
        }

        IList<IResourceProvider> merged = Application.Current.Resources.MergedDictionaries;
        for (int i = 0; i < merged.Count; i++)
        {
            if (TryGetMarker(merged[i]) is { } marker)
            {
                return marker;
            }
        }

        return null;
    }

    private static int IndexOfStringsDictionary(IList<IResourceProvider> merged)
    {
        for (int i = 0; i < merged.Count; i++)
        {
            if (TryGetMarker(merged[i]) is not null)
            {
                return i;
            }
        }

        return -1;
    }

    private static string? TryGetMarker(IResourceProvider provider)
    {
        IResourceDictionary? dict = provider as IResourceDictionary
            ?? (provider as ResourceInclude)?.Loaded;
        return dict is not null
            && dict.TryGetResource(StringsMarkerKey, null, out object? value)
            && value is string marker
            ? marker
            : null;
    }
}
