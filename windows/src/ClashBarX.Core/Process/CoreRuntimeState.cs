using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace ClashBarX.Core.Process;

/// <summary>v1.4.0 W7（源：Services/CoreRuntimeState.swift 逐符号）：内核运行态两段式确认事务——崩溃安全核心。
/// 磁盘记录本 App 拉起的核心进程；后续启动据此区分自己的孤儿核与外来进程（PID/句柄只活在内存）。</summary>
public sealed record CoreRuntimeState(
    int SchemaVersion,
    string BootIdentifier,
    int Pid,
    long ProcessStartTime,
    string BinaryPath,
    string ConfigPath,
    string ConfigFingerprint,
    string Controller)
{
    public const int CurrentSchemaVersion = 1;

    public static string Fingerprint(string yaml) =>
        Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(yaml))).ToLowerInvariant();

    public static string FingerprintOfContentsAt(string path) =>
        Convert.ToHexString(SHA256.HashData(File.ReadAllBytes(path))).ToLowerInvariant();
}

/// <summary>进程快照（pid＋startTime＋可执行路径；startTime 防 PID 复用误杀）。</summary>
public sealed record CoreProcessSnapshot(int Pid, long StartTime, string ExecutablePath);

public enum CoreRuntimeStateResolution
{
    None,
    Adopt,
    Replace,
    Ignore,
}

/// <summary>事务判定（源：CoreRuntimeStateEvaluator.resolve）。</summary>
public static class CoreRuntimeStateEvaluator
{
    public static CoreRuntimeStateResolution Resolve(
        CoreRuntimeState? recorded,
        string bootIdentifier,
        CoreProcessSnapshot? process,
        string expectedController,
        string configFingerprint)
    {
        if (recorded is null)
        {
            return CoreRuntimeStateResolution.None;
        }

        if (recorded.SchemaVersion != CoreRuntimeState.CurrentSchemaVersion
            || recorded.BootIdentifier != bootIdentifier
            || process is null
            || process.Pid != recorded.Pid
            || process.StartTime != recorded.ProcessStartTime
            || !NormalizedPath(process.ExecutablePath).Equals(NormalizedPath(recorded.BinaryPath), StringComparison.OrdinalIgnoreCase))
        {
            return CoreRuntimeStateResolution.Ignore;
        }

        if (string.IsNullOrEmpty(recorded.ConfigFingerprint)
            || recorded.ConfigFingerprint != configFingerprint
            || recorded.Controller != expectedController)
        {
            return CoreRuntimeStateResolution.Replace;
        }

        return CoreRuntimeStateResolution.Adopt;
    }

    public static string NormalizedPath(string path) => path.Trim().Replace('\\', '/');
}

/// <summary>事务存储（load/save 原子/invalidate/confirm/clear；源：CoreRuntimeStateStore）。</summary>
public sealed class CoreRuntimeStateStore
{
    private readonly string _fileUrl;
    private readonly object _gate = new();

    public CoreRuntimeStateStore(string stateDirectory) =>
        _fileUrl = Path.Combine(stateDirectory, "core-runtime-state.json");

    public CoreRuntimeState? Load()
    {
        lock (_gate)
        {
            try
            {
                return File.Exists(_fileUrl)
                    ? JsonSerializer.Deserialize(File.ReadAllText(_fileUrl), ProcessJsonContext.Default.CoreRuntimeState)
                    : null;
            }
            catch (Exception error) when (error is JsonException or IOException)
            {
                return null;
            }
        }
    }

    public void Save(CoreRuntimeState state)
    {
        lock (_gate)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(_fileUrl)!);
            string tmp = _fileUrl + ".tmp";
            File.WriteAllText(tmp, JsonSerializer.Serialize(state, ProcessJsonContext.Default.CoreRuntimeState));
            File.Move(tmp, _fileUrl, overwrite: true);
        }
    }

    /// <summary>PUT 与 commit 之间崩溃必须强制从最后保存规则重启（清指纹）。</summary>
    public void InvalidateConfigFingerprint(int runningPid)
    {
        lock (_gate)
        {
            CoreRuntimeState? state = Load();
            if (state is null || state.Pid != runningPid || string.IsNullOrEmpty(state.ConfigFingerprint))
            {
                return;
            }

            Save(state with { ConfigFingerprint = "" });
        }
    }

    /// <summary>两段式确认：pending＝record 清指纹；须 record 指纹非空且磁盘==pending 才落 record（否则 stale）。</summary>
    public void Confirm(CoreRuntimeState record)
    {
        lock (_gate)
        {
            CoreRuntimeState pending = record with { ConfigFingerprint = "" };
            if (string.IsNullOrEmpty(record.ConfigFingerprint) || !Equals(Load(), pending))
            {
                throw new ProcessIssueException(ProcessIssue.Stale);
            }

            Save(record);
        }
    }

    public void Clear()
    {
        lock (_gate)
        {
            try
            {
                File.Delete(_fileUrl);
            }
            catch (IOException)
            {
            }
        }
    }
}
