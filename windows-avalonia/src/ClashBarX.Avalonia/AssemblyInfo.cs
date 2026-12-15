// 声明工程为 Windows 专属（托盘/注册表/wininet P/Invoke），消除 net8.0 TFM 下的 CA1416
using System.Runtime.Versioning;

[assembly: SupportedOSPlatform("windows")]
[assembly: System.Runtime.CompilerServices.InternalsVisibleTo("ClashBarX.Avalonia.Tests")]
