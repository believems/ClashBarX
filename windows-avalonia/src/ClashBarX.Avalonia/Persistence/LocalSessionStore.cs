using System.IO;
using System.Text.Json;

namespace ClashBarX.Avalonia.Persistence;

/// <summary>v1.4.0 W4（源：AppViewModel+RemoteMachine.swift LocalSessionState）：切纯远程模式前
/// 捕获的本地会话快照，切回时恢复（启动核→恢复开关→恢复节点选择）。六字段对齐 Mac。
/// settings 复用 AppSettings 快照（source-gen 同上下文嵌套生成）。</summary>
public sealed record LocalSessionState(
    bool WasRunning,
    string? ConfigName,
    AppSettings? Settings,
    bool SystemProxyEnabled,
    string? TunStack,
    IReadOnlyDictionary<string, string> Selections);

/// <summary>本地会话快照落盘（随数据根重定向，取证隔离）；切回恢复后清除。</summary>
public sealed class LocalSessionStore
{
    private readonly string _path;
    private readonly object _gate = new();

    public LocalSessionStore(string? filePath = null) =>
        _path = filePath ?? Path.Combine(ClashBarXPaths.AppDataRoot(), "state", "local-session.json");

    public LocalSessionState? Load()
    {
        lock (_gate)
        {
            try
            {
                return File.Exists(_path)
                    ? JsonSerializer.Deserialize(File.ReadAllText(_path), AppSettingsJsonContext.Default.LocalSessionState)
                    : null;
            }
            catch (Exception error) when (error is JsonException or IOException)
            {
                return null;
            }
        }
    }

    public void Save(LocalSessionState state)
    {
        lock (_gate)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(_path)!);
            File.WriteAllText(_path, JsonSerializer.Serialize(state, AppSettingsJsonContext.Default.LocalSessionState));
        }
    }

    public void Clear()
    {
        lock (_gate)
        {
            try
            {
                File.Delete(_path);
            }
            catch (IOException)
            {
            }
        }
    }
}
