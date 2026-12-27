using System.IO;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace ClashBarX.Avalonia.Persistence;

/// <summary>App 层持久化根类型的 AOT source-gen 上下文（批1 遗留死点 AppSettings 的批3 落点：
/// 无 options 兜底的 JsonSerializer 反射调用在 NativeAOT 下抛 PlatformNotSupportedException，
/// 与 settings.json 的 WPF 轨线格式逐字兼容——record 属性名即 JSON 属性名，双轨共用同一文件；
/// WriteIndented 编译进 source-gen options，Load/Save 双向都走 TypeInfo 重载）。</summary>
[JsonSourceGenerationOptions(WriteIndented = true)]
[JsonSerializable(typeof(AppSettings))]
[JsonSerializable(typeof(LocalSessionState))]   // W4：本地会话快照（嵌套 AppSettings 同上下文生成）
internal sealed partial class AppSettingsJsonContext : JsonSerializerContext;

/// <summary>应用设置（会话间持久化；新字段带默认值以兼容旧 JSON）。</summary>
public sealed record AppSettings(
    bool SystemProxyEnabled,
    bool ProxyGuardEnabled = false,
    int ProxyGuardIntervalSeconds = 300,
    bool RuleOverrideEnabled = false,
    IReadOnlyList<string>? SystemProxyBypassList = null,
    string AppearanceMode = "system",
    string Language = "zh-Hans",
    bool LaunchAtLogin = false,
    bool ShowTrafficOverview = true,
    bool CloseConnectionsOnSwitch = false,
    bool TunEnabled = false,
    string TunStack = "mixed",
    bool SsidStrategyEnabled = false,
    string SsidStrategyRulesJson = "[]",
    bool CoreSetupGuideShown = false,
    bool CorpProxyEnabled = false,
    string CorpProxyHost = "",
    int CorpProxyPort = 8080,
    string CorpProxyUsername = "",
    string CorpProxyPassword = "",
    string ServiceChecksEntriesJson = "[]",
    bool SilentStartupEnabled = true,
    bool AutoEnableSystemProxyOnLaunch = false,
    string SystemProxyLastServer = "",
    string ConnectionsTransportFilter = "all",
    string ConnectionsSortKey = "",
    bool ConnectionsSortDescending = true,
    string MemoryGuardLevel = "Off",
    bool SystemProxyQuitCleanupSucceeded = false,   // W9 D4：退出清理结果（成功+managed 前提才 true；reader 据此挂恢复意图）
    string StartupMode = "local")   // W4 A1：启动形态 local/dashboard（dashboard 纯远程不启本地核；随数据根重定向）
{
    public static readonly AppSettings Default = new(false);
}

/// <summary>设置的 JSON 文件存取（%APPDATA%\ClashBarX\settings.json）。</summary>
public sealed class AppSettingsStore
{
    private readonly string _path;
    private readonly object _gate = new();

    public AppSettingsStore(string? filePath = null)
    {
        _path = filePath ?? Path.Combine(ClashBarXPaths.AppDataRoot(), "settings.json");
    }

    public AppSettings Load()
    {
        lock (_gate)
        {
            try
            {
                if (!File.Exists(_path))
                {
                    return AppSettings.Default;
                }

                AppSettings? settings = JsonSerializer.Deserialize(
                    File.ReadAllText(_path), AppSettingsJsonContext.Default.AppSettings);
                return settings ?? AppSettings.Default;
            }
            catch (JsonException)
            {
                return AppSettings.Default;
            }
            catch (IOException)
            {
                return AppSettings.Default;
            }
        }
    }

    public void Save(AppSettings settings)
    {
        // 取证模式冻结写回（主题切换等只改实际呈现；两次取证运行数据态必须一致，VISUAL_ALIGN_PLAN §4.1-4）
        if (Services.ForensicMode.IsVisualDump)
        {
            return;
        }

        lock (_gate)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(_path)!);
            File.WriteAllText(_path, JsonSerializer.Serialize(settings, AppSettingsJsonContext.Default.AppSettings));
        }
    }
}
