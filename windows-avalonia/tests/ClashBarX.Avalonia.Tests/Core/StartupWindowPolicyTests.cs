using ClashBarX.Avalonia.Services;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>启动主窗呈现判定规格测试（--minimized 显式静默 × 静默开关 × 组合形态）。</summary>
public class StartupWindowPolicyTests
{
    [Theory]
    [InlineData(true, true, false)]    // 自启 --minimized + 开关开：静默（显式参数恒优先）
    [InlineData(true, false, false)]   // 自启 --minimized + 开关关：仍静默（自启静默为 b90e56f 定稿行为）
    [InlineData(false, true, false)]   // 手动启动 + 开关开（默认）：静默进托盘（IL28TK 主行为）
    [InlineData(false, false, true)]   // 手动启动 + 开关关：弹主窗（回退现行为）
    public void 启动主窗呈现判定按参数组合(bool hasMinimizedArgument, bool silentStartupEnabled, bool expected)
    {
        Assert.Equal(expected, StartupWindowPolicy.ShouldShowMainWindow(hasMinimizedArgument, silentStartupEnabled));
    }
}
