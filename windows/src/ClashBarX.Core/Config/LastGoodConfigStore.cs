using System.Text.Json;
using System.Text.Json.Serialization;
using System.Text.Json.Serialization.Metadata;
using ClashBarX.Core.Json;

namespace ClashBarX.Core.Config;

/// <summary>本地配置修订快照（W2，对齐 Mac LocalConfigRevision）：配置名＋完整字节。</summary>
public sealed record LocalConfigRevision(string Name, byte[] Data)
{
    /// <summary>空白判定（对齐 Mac isBlank：仅空格 / 制表 / LF / CR）。</summary>
    public bool IsBlank => Array.TrueForAll(Data, b => b is 32 or 9 or 10 or 13);
}

/// <summary>last-good 持久化载荷（JSON 单文件；byte[] 序列化为 base64）。</summary>
public sealed record LastGoodRevision(string Name, byte[] Data);

/// <summary>
/// last-good 配置回滚存储（W2，对齐 Mac AppViewModel+ConfigRecovery.swift）：
/// 内核实际跑起来且字节复核一致时记 last-good（save）；重载/启动失败时回滚（restore）。
/// 三条护栏一条不少（对齐 Mac restoreConfig/recoverableConfig）——
/// ①当前字节≠失败版本拒绝回滚（保护用户失败后的未保存编辑）；
/// ②被拒编辑归档 rejected-&lt;uuid&gt;.yaml 且归档前字节复核；
/// ③reparse point（symlink/junction/mount point）与父目录逃逸防护。
/// 存储为单文件 JSON（.tmp+Move 原子写，Windows 写入面单一，无需 Mac NSFileCoordinator 语义）。
/// </summary>
public sealed class LastGoodConfigStore
{
    private readonly string _directory;
    private readonly string _lastGoodPath;
    private readonly string[] _allowedDirectories;

    /// <summary>
    /// 构造。<paramref name="directory"/>＝recovery 目录（App 层传 AppDataRoot()/recovery）；
    /// <paramref name="allowedDirectories"/>＝允许回滚落点的配置目录集合（configs 目录＋数据根——
    /// 默认 config.yaml 直接位于数据根），restore 目标必须落在其一之下。
    /// </summary>
    public LastGoodConfigStore(string directory, params string[] allowedDirectories)
    {
        if (allowedDirectories.Length == 0)
        {
            throw new ArgumentException("至少需要一个允许回滚的配置目录", nameof(allowedDirectories));
        }

        _directory = directory;
        _lastGoodPath = Path.Combine(directory, "last-good.json");
        _allowedDirectories = allowedDirectories;
    }

    /// <summary>读取 last-good；文件缺失 / 损坏（JSON 坏、IO 失败）一律返回 null（回滚无从谈起即放弃）。</summary>
    public LocalConfigRevision? ReadLastGood()
    {
        try
        {
            if (!File.Exists(_lastGoodPath))
            {
                return null;
            }

            // GetTypeInfo 显式解析 source-gen 元数据（AOT 净形，不进泛型反射入口）
            JsonTypeInfo typeInfo = JsonSharedOptions.Json.GetTypeInfo(typeof(LastGoodRevision));
            LastGoodRevision? revision = JsonSerializer.Deserialize(File.ReadAllBytes(_lastGoodPath), typeInfo) as LastGoodRevision;
            return revision is null ? null : new LocalConfigRevision(revision.Name, revision.Data);
        }
        catch (Exception error) when (error is IOException or JsonException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    /// <summary>保存 last-good（.tmp+Move 原子写；recovery 目录按需创建）。</summary>
    public void SaveLastGood(LocalConfigRevision revision)
    {
        Directory.CreateDirectory(_directory);
        JsonTypeInfo typeInfo = JsonSharedOptions.Json.GetTypeInfo(typeof(LastGoodRevision));
        byte[] payload = JsonSerializer.SerializeToUtf8Bytes(
            new LastGoodRevision(revision.Name, revision.Data), typeInfo);
        string temporaryPath = _lastGoodPath + ".tmp";
        File.WriteAllBytes(temporaryPath, payload);
        File.Move(temporaryPath, _lastGoodPath, overwrite: true);
    }

    /// <summary>删配置联动清理：last-good 记的就是该配置才删除（对齐 Mac discardLastGoodConfig）。</summary>
    public void DiscardLastGood(string name)
    {
        if (ReadLastGood()?.Name == name && File.Exists(_lastGoodPath))
        {
            File.Delete(_lastGoodPath);
        }
    }

    /// <summary>
    /// 回滚写回（三条护栏；对齐 Mac restoreConfig）：成功返回归档路径（archiveEdit 时）或 null。
    /// 护栏失败抛 <see cref="InvalidOperationException"/>（当前字节≠失败版本 / reparse point / 逃逸）。
    /// </summary>
    public string? RestoreConfig(byte[] data, string configPath, byte[] rejected, bool archiveEdit)
    {
        string fullPath = Path.GetFullPath(configPath);
        GuardTargetPath(fullPath);

        // 护栏①：当前字节必须等于失败版本——失败后用户又编辑过的文件绝不被覆盖
        RequireBytesMatch(fullPath, rejected, "配置文件在失败后已被编辑，拒绝回滚（保护未保存修改）");

        string? archived = null;
        if (archiveEdit)
        {
            Directory.CreateDirectory(_directory);
            string archivePath = Path.Combine(_directory, $"rejected-{Guid.NewGuid():N}.yaml");
            using (FileStream stream = new(archivePath, FileMode.CreateNew, FileAccess.Write))
            {
                stream.Write(rejected);
            }

            archived = archivePath;

            // 护栏②复核：归档后、覆盖前再验一次字节（对齐 Mac 第二次 Data(contentsOf) == rejected）
            RequireBytesMatch(fullPath, rejected, "配置文件在归档与回滚之间被编辑，已中止回滚");
        }

        // 原子写（同链既有 .tmp+Move 形态）
        string temporaryPath = fullPath + ".tmp";
        File.WriteAllBytes(temporaryPath, data);
        File.Move(temporaryPath, fullPath, overwrite: true);
        return archived;
    }

    /// <summary>护栏③：目标链上任一 reparse point 拒绝＋规整后必须落在许可配置目录内。</summary>
    private void GuardTargetPath(string fullPath)
    {
        string? ancestor = Path.GetDirectoryName(fullPath);
        while (ancestor is not null)
        {
            var directory = new DirectoryInfo(ancestor);
            if (directory.Exists && (directory.Attributes & FileAttributes.ReparsePoint) != 0)
            {
                throw new InvalidOperationException(
                    $"回滚目标目录链含 reparse point（symlink/junction），拒绝执行：{ancestor}");
            }

            ancestor = Path.GetDirectoryName(ancestor);
        }

        var file = new FileInfo(fullPath);
        if (file.Exists && (file.Attributes & FileAttributes.ReparsePoint) != 0)
        {
            throw new InvalidOperationException($"回滚目标是 reparse point（symlink），拒绝执行：{fullPath}");
        }

        string parent = Path.GetFullPath(Path.GetDirectoryName(fullPath)!).TrimEnd(
            Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);
        bool allowed = _allowedDirectories.Any(directory =>
        {
            string normalized = Path.GetFullPath(directory).TrimEnd(
                Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);
            return parent.Equals(normalized, StringComparison.OrdinalIgnoreCase)
                || parent.StartsWith(normalized + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase);
        });
        if (!allowed)
        {
            throw new InvalidOperationException($"回滚目标越出配置目录，拒绝执行：{parent}");
        }
    }

    private static void RequireBytesMatch(string path, byte[] expected, string failureMessage)
    {
        byte[] current = File.ReadAllBytes(path);
        if (!current.AsSpan().SequenceEqual(expected))
        {
            throw new InvalidOperationException(failureMessage);
        }
    }
}
