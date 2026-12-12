namespace ClashBarX.Avalonia;

/// <summary>图标双轨：Segoe Fluent 码点（规格 §2 主轨，MDL2 兜底）+ 原型线稿 Path（Segoe 无
/// 对应或需保真者）。码点来源：learn.microsoft.com Segoe Fluent Icons 字表（2026-12 查证）。
/// 注意两处与常见误记相反：ChevronDown=U+E70D、ChevronUp=U+E70E；Clock=U+E917。</summary>
public static class Icons
{
    // 方向
    public const string ChevronDown = "\uE70D";
    public const string ChevronUp = "\uE70E";
    public const string ChevronRight = "\uE76C";
    public const string Forward = "\uE72A";

    // 通用操作
    public const string Search = "\uE721";
    public const string Add = "\uE710";
    public const string Info = "\uE946";
    public const string Check = "\uE73E";
    public const string More = "\uE712";
    public const string Blocked = "\uE733";

    // 系统与功能
    public const string Settings = "\uE713";
    public const string PowerButton = "\uE7E8";
    public const string Refresh = "\uE72C";
    public const string Play = "\uE768";
    public const string Stop = "\uE71A";
    public const string Pause = "\uE769";
    public const string Copy = "\uE8C8";
    public const string Edit = "\uE70F";
    public const string Delete = "\uE74D";
    public const string Download = "\uE896";
    public const string Pin = "\uE718";
    public const string Pinned = "\uE840";
    public const string Hide = "\uE7B3";
    public const string Warning = "\uE7BA";
    public const string Clock = "\uE917";
    public const string Bolt = "\uE945";

    // 网络域
    public const string Globe = "\uE774";
    public const string Link = "\uE71B";
    public const string Wifi = "\uE701";
    public const string Document = "\uE8A5";
    public const string Folder = "\uE8B7";
    public const string Cloud = "\uE753";
    public const string Devices = "\uE772";
    public const string Cpu = "\uEEA1";
    public const string Ram = "\uEEA0";

    // 窗控
    public const string ChromeMinimize = "\uE921";
    public const string ChromeMaximize = "\uE922";
    public const string ChromeRestore = "\uE923";
    public const string ChromeClose = "\uE8BB";
}

/// <summary>原型线稿直译（design-mockup/index.html:604-659 symbol 库，16×16 视口 stroke1.4）。
/// 用于 Segoe 无对应/外观不确定的图标：logo、主题日月、规则列表、网络弧、测速表、信号脉冲、
/// 分层、链接拆断、数据库、服务器、盾牌、菱形、流量箭头、退出。线帽圆角由 Path.ico 样式统一提供。</summary>
public static class Geo
{
    public const string Logo = "M2.5 5.5h9M11.5 5.5 9 3M11.5 5.5 9 8M13.5 10.5h-9M4.5 10.5 7 8M4.5 10.5 7 13";
    public const string Sun = "M8 4.8a3.2 3.2 0 1 0 0 6.4 3.2 3.2 0 1 0 0-6.4M8 1.5v1.6M8 12.9v1.6M1.5 8h1.6M12.9 8h1.6M3.4 3.4l1.1 1.1M11.5 11.5l1.1 1.1M12.6 3.4l-1.1 1.1M4.5 11.5l-1.1 1.1";
    public const string Moon = "M13.5 9.8A5.8 5.8 0 0 1 6.2 2.5a5.8 5.8 0 1 0 7.3 7.3Z";
    public const string Rules = "M5.5 4h8M5.5 8h8M5.5 12h8M2.6 4h0.01M2.6 8h0.01M2.6 12h0.01";
    public const string Network = "M1.8 6.2a9 9 0 0 1 12.4 0M4.2 8.8a5.6 5.6 0 0 1 7.6 0M6.5 11.3a2.4 2.4 0 0 1 3 0M7.2 13.2a0.8 0.8 0 1 0 1.6 0 0.8 0.8 0 1 0-1.6 0";
    public const string Gauge = "M2.6 11.5a6 6 0 1 1 10.8 0M8 11.5 10.8 6.6M7 11.5a1 1 0 1 0 2 0 1 1 0 1 0-2 0";
    public const string Layers = "M8 2.2 13.8 5.2 8 8.2 2.2 5.2ZM2.2 8.4l5.8 3 5.8-3M2.2 11.2l5.8 3 5.8-3";
    public const string Unlink = "M7.5 4.8 9 3.3a2.5 2.5 0 0 1 3.6 3.6L11 8.4M8.5 11.2 7 12.7a2.5 2.5 0 0 1-3.6-3.6L5 7.6M2.6 2.6l10.8 10.8";
    public const string Pulse = "M1.8 8h3l1.7-4.4 3 8.8L11.2 8h3";
    public const string Db = "M2.8 3.8a5.2 2 0 1 0 10.4 0 5.2 2 0 1 0-10.4 0M2.8 3.8v8.4c0 1.1 2.3 2 5.2 2s5.2-0.9 5.2-2V3.8M2.8 8c0 1.1 2.3 2 5.2 2s5.2-0.9 5.2-2";
    public const string Server = "M3.6 2.6h8.8a1.2 1.2 0 0 1 1.2 1.2v2a1.2 1.2 0 0 1-1.2 1.2H3.6a1.2 1.2 0 0 1-1.2-1.2v-2a1.2 1.2 0 0 1 1.2-1.2ZM3.6 9h8.8a1.2 1.2 0 0 1 1.2 1.2v2a1.2 1.2 0 0 1-1.2 1.2H3.6a1.2 1.2 0 0 1-1.2-1.2v-2A1.2 1.2 0 0 1 3.6 9ZM5 6.5h0.01M5 12.9h0.01";
    public const string Shield = "M8 1.8 13 3.6v4c0 3.2-2.1 5.4-5 6.6-2.9-1.2-5-3.4-5-6.6v-4ZM5.8 7.8l1.6 1.6 2.8-3";
    public const string Diamond = "M8 1.8 14.2 8 8 14.2 1.8 8ZM8 5.4 10.6 8 8 10.6 5.4 8Z";
    public const string Up = "M8 13V3M8 3 5.2 5.8M8 3l2.8 2.8";
    public const string Down = "M8 3v10M8 13l-2.8-2.8M8 13l2.8-2.8";
    public const string Exit = "M6.4 2.6H3.8a1.2 1.2 0 0 0-1.2 1.2v8.4a1.2 1.2 0 0 0 1.2 1.2h2.6M10.6 5.2 13.4 8l-2.8 2.8M13.4 8H6";
}
