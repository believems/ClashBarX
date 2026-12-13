using Avalonia.Media;

namespace ClashBarX.Avalonia;

/// <summary>菜单图标工厂（G5/规格 §5.1、§8）：16×16 线稿 Path，ico 类供次色描边 1.4；
/// 实心图标（i-stop/i-play/i-dots）走 solid（填充去描边），危险项走 err（红）。
/// 与订阅右键 personalize 既有写法同构（global::Path + Geometry.Parse）。</summary>
internal static class MenuIcon
{
    public static global::Avalonia.Controls.Shapes.Path Create(string geo, bool filled = false, bool danger = false)
    {
        var p = new global::Avalonia.Controls.Shapes.Path { Classes = { "ico" }, Data = Geometry.Parse(geo) };
        if (filled)
        {
            p.Classes.Add("solid");
        }

        if (danger)
        {
            p.Classes.Add("err");
        }

        return p;
    }
}
