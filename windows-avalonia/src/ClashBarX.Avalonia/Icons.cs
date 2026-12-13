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
/// 分层、链接拆断、数据库、服务器、盾牌、菱形、流量箭头、退出；批3 B-3 增设置页行图标
/// （电源/闭眼/下载/地球/对比度/多设备/链接/加号/芯片/文件夹/警示）。线帽圆角由 Path.ico 样式统一提供。</summary>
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
    public const string Power = "M8 2v6M11.4 4.2a5.4 5.4 0 1 1-6.8 0";
    public const string EyeOff = "M2 8s2.4-4 6-4 6 4 6 4-2.4 4-6 4-6-4-6-4ZM9.6 8a1.6 1.6 0 1 1-3.2 0 1.6 1.6 0 1 1 3.2 0M2.8 13.2 13.2 2.8";
    public const string Download = "M8 2.5v7.5M8 10 5.2 7.2M8 10l2.8-2.8M2.8 11.5v1.2a1 1 0 0 0 1 1h8.4a1 1 0 0 0 1-1v-1.2";
    public const string Globe = "M8 2.2a5.8 5.8 0 1 0 0 11.6 5.8 5.8 0 1 0 0-11.6M2.2 8h11.6M8 2.2c1.7 1.6 2.6 3.6 2.6 5.8S9.7 12.2 8 13.8c-1.7-1.6-2.6-3.6-2.6-5.8S6.3 3.8 8 2.2Z";
    public const string Contrast = "M8 2.2a5.8 5.8 0 1 0 0 11.6 5.8 5.8 0 1 0 0-11.6M8 2.2v11.6";
    /// <summary>i-contrast 第二元素：右半实心（原型 fill+stroke:none，须配 Path.ico.solid）。</summary>
    public const string ContrastHalf = "M8 2.2v11.6A5.8 5.8 0 0 0 8 2.2Z";
    public const string Devices = "M3 3h6.6a1.2 1.2 0 0 1 1.2 1.2v4a1.2 1.2 0 0 1-1.2 1.2H3a1.2 1.2 0 0 1-1.2-1.2v-4A1.2 1.2 0 0 1 3 3ZM4.6 12h3.4M6.3 9.4V12M12.5 6.6h1a0.9 0.9 0 0 1 0.9 0.9v3.6a0.9 0.9 0 0 1-0.9 0.9h-1a0.9 0.9 0 0 1-0.9-0.9V7.5a0.9 0.9 0 0 1 0.9-0.9Z";
    public const string Link = "M6.5 9.5 9.5 6.5M7.5 4.8 9 3.3a2.5 2.5 0 0 1 3.6 3.6L11 8.4M8.5 11.2 7 12.7a2.5 2.5 0 0 1-3.6-3.6L5 7.6";
    public const string Plus = "M8 3v10M3 8h10";
    public const string Chip = "M5.8 4.4h4.4a1.4 1.4 0 0 1 1.4 1.4v4.4a1.4 1.4 0 0 1-1.4 1.4H5.8a1.4 1.4 0 0 1-1.4-1.4V5.8a1.4 1.4 0 0 1 1.4-1.4ZM7.2 6.6h1.6a0.6 0.6 0 0 1 0.6 0.6v1.6a0.6 0.6 0 0 1-0.6 0.6H7.2a0.6 0.6 0 0 1-0.6-0.6V7.2a0.6 0.6 0 0 1 0.6-0.6ZM6.2 1.8v2.6M9.8 1.8v2.6M6.2 11.6v2.6M9.8 11.6v2.6M1.8 6.2h2.6M1.8 9.8h2.6M11.6 6.2h2.6M11.6 9.8h2.6";
    public const string Folder = "M2.2 4.6a1.4 1.4 0 0 1 1.4-1.4h3l1.6 1.8h4.2a1.4 1.4 0 0 1 1.4 1.4v5a1.4 1.4 0 0 1-1.4 1.4H3.6a1.4 1.4 0 0 1-1.4-1.4Z";
    public const string Alert = "M8 2.4 14.2 13H1.8ZM8 6.4v3.2M7.3 11.4a0.7 0.7 0 1 0 1.4 0 0.7 0.7 0 1 0-1.4 0";
    public const string Swap = "M3 5.5h9M12 5.5 9.5 3M12 5.5 9.5 8M13 10.5H4M4 10.5 6.5 8M4 10.5 6.5 13";
    public const string Log = "M4.4 2.2h7.2a1.6 1.6 0 0 1 1.6 1.6v8.4a1.6 1.6 0 0 1-1.6 1.6H4.4a1.6 1.6 0 0 1-1.6-1.6V3.8a1.6 1.6 0 0 1 1.6-1.6ZM5.4 5.4h5.2M5.4 8h5.2M5.4 10.6h3.2";
    /// <summary>i-settings 线稿（原型 tab 齿轮：圆 r2.4 + 八向辐条；批 A 0a 线稿替字体码位）。</summary>
    public const string Settings = "M8 5.6a2.4 2.4 0 1 0 0 4.8 2.4 2.4 0 1 0 0-4.8M8 1.8v1.8M8 12.4v1.8M1.8 8h1.8M12.4 8h1.8M3.6 3.6l1.3 1.3M11.1 11.1l1.3 1.3M12.4 3.6l-1.3 1.3M4.9 11.1l-1.3 1.3";

    // G5/G6 补齐（index.html:604-659 symbol 库缺项直译；rect/circle 转 path，实心者标注 Filled）
    public const string Min = "M3 8h10";
    public const string Max = "M4.8 3.2h6.4a1.6 1.6 0 0 1 1.6 1.6v6.4a1.6 1.6 0 0 1-1.6 1.6H4.8a1.6 1.6 0 0 1-1.6-1.6V4.8a1.6 1.6 0 0 1 1.6-1.6Z";
    public const string Close = "M4 4l8 8M12 4l-8 8";
    public const string Refresh = "M13.2 8a5.2 5.2 0 1 1-1.6-3.7M13.4 2.6v2.9h-2.9";
    public const string Search = "M11.4 7a4.4 4.4 0 1 1-8.8 0 4.4 4.4 0 1 1 8.8 0M10.3 10.3l3.2 3.2";
    public const string Info = "M13.8 8a5.8 5.8 0 1 1-11.6 0 5.8 5.8 0 1 1 11.6 0M8 7.4v3.4M8 5.1h0.01";
    public const string Check = "M3 8.4l3.2 3.2L13 4.8";
    public const string Clock = "M13.8 8a5.8 5.8 0 1 1-11.6 0 5.8 5.8 0 1 1 11.6 0M8 4.8V8l2.2 1.6";
    public const string ArrowRight = "M3 8h10M10 5l3 3-3 3";
    public const string Cloud = "M4.6 12.4a3 3 0 0 1-.4-6 4.2 4.2 0 0 1 8.1 1.1 2.5 2.5 0 0 1-.6 4.9Z";
    public const string Pin = "M9.8 2.2L13.8 6.2l-2.3.7-2.6 2.6.4 2.1-4.9-4.9 2.1.4L9.1 4.5ZM5.6 10.4L2.4 13.6";
    public const string ChevDown = "M4 6l4 4 4-4";
    public const string ChevUp = "M4 10l4-4 4 4";
    public const string ChevRight = "M6 4l4 4-4 4";
    public const string TermCmd = "M3.4 3h9.2a1.6 1.6 0 0 1 1.6 1.6v6.8a1.6 1.6 0 0 1-1.6 1.6H3.4a1.6 1.6 0 0 1-1.6-1.6V4.6A1.6 1.6 0 0 1 3.4 3ZM4.6 6.2l2 1.8-2 1.8M8 9.8h3.2";
    public const string TermPs = "M3 3h8.4l1.6 10H4.6ZM6 6.2l2 1.8-2 1.8";
    public const string TermBash = "M3.4 3h9.2a1.6 1.6 0 0 1 1.6 1.6v6.8a1.6 1.6 0 0 1-1.6 1.6H3.4a1.6 1.6 0 0 1-1.6-1.6V4.6A1.6 1.6 0 0 1 3.4 3ZM9.4 6.2c-.3-.8-1-1.3-1.9-1.3-1.1 0-1.9.7-1.9 1.6 0 2.1 3.9 1 3.9 3.2 0 1-.9 1.6-2 1.6-1 0-1.8-.5-2.1-1.3M7.6 3.9v8.2";
    public const string Copy = "M6.8 5.4h5.2a1.4 1.4 0 0 1 1.4 1.4v5.2a1.4 1.4 0 0 1-1.4 1.4H6.8a1.4 1.4 0 0 1-1.4-1.4V6.8a1.4 1.4 0 0 1 1.4-1.4ZM10.6 5.4V4a1.4 1.4 0 0 0-1.4-1.4H4A1.4 1.4 0 0 0 2.6 4v5.2A1.4 1.4 0 0 0 4 10.6h1.4";
    public const string Ban = "M13.8 8a5.8 5.8 0 1 1-11.6 0 5.8 5.8 0 1 1 11.6 0M4 4l8 8";
    public const string Edit = "M11.3 2.9l1.8 1.8L5.4 12.4l-2.5.7.7-2.5ZM9.8 4.4l1.8 1.8";
    public const string Trash = "M2.8 4.4h10.4M6.2 4.4V3.2a1 1 0 0 1 1-1h1.6a1 1 0 0 1 1 1v1.2M4.2 4.4l.6 8.2a1.2 1.2 0 0 0 1.2 1.1h4a1.2 1.2 0 0 0 1.2-1.1l.6-8.2M6.6 7v4M9.4 7v4";
    public const string Pause = "M5.6 3.4v9.2M10.4 3.4v9.2";
    public const string Bolt = "M8.8 1.8L3.6 9h3.6l-.8 5.2L11.6 7H8Z";

    /// <summary>实心图标（原型 fill=currentColor stroke=none；用法侧置 Fill 而非 Stroke）。</summary>
    public const string StopFilled = "M5.5 4h5a1.5 1.5 0 0 1 1.5 1.5v5a1.5 1.5 0 0 1-1.5 1.5h-5A1.5 1.5 0 0 1 4 10.5v-5A1.5 1.5 0 0 1 5.5 4Z";
    public const string PlayFilled = "M5 3.2L12.4 8 5 12.8Z";
    public const string DotsFilled = "M4.7 8a1.1 1.1 0 1 1-2.2 0 1.1 1.1 0 1 1 2.2 0M9.1 8a1.1 1.1 0 1 1-2.2 0 1.1 1.1 0 1 1 2.2 0M13.5 8a1.1 1.1 0 1 1-2.2 0 1.1 1.1 0 1 1 2.2 0";
}
