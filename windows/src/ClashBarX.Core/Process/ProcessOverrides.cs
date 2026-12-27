using System.Text.RegularExpressions;

namespace ClashBarX.Core.Process;

/// <summary>v1.4.0 W7（源：Models/ProcessOverrides.swift）：进程覆写账本模型。
/// PROCESS-* 六类键＋目标＋启停；JSON 持久化到运行数据目录。</summary>
public static class ProcessKinds
{
    public const string Name = "PROCESS-NAME";
    public const string Path = "PROCESS-PATH";
    public const string NameWildcard = "PROCESS-NAME-WILDCARD";
    public const string PathWildcard = "PROCESS-PATH-WILDCARD";
    public const string NameRegex = "PROCESS-NAME-REGEX";
    public const string PathRegex = "PROCESS-PATH-REGEX";

    public static readonly string[] All =
    {
        Name, Path, NameWildcard, PathWildcard, NameRegex, PathRegex,
    };

    public static bool IsKind(string value) => Array.IndexOf(All, value) >= 0;
}

/// <summary>进程键（kind＋value＋options）。valid 校验逗号/换行/首尾空白/选项白名单/正则可编译。</summary>
public sealed record ProcessKey(string Kind, string Value, IReadOnlyList<string> Options)
{
    public static readonly string[] AllowedOptions = { "tcp", "udp", "src", "no-resolve" };

    public bool Valid
    {
        get
        {
            if (!ProcessKinds.IsKind(Kind)
                || string.IsNullOrEmpty(Value)
                || Value.Contains(',')
                || Value.Contains('\n')
                || Value.Contains('\r')
                || Value != Value.Trim())
            {
                return false;
            }

            foreach (string option in Options)
            {
                if (Array.IndexOf(AllowedOptions, option) < 0)
                {
                    return false;
                }
            }

            if (Kind is ProcessKinds.PathRegex or ProcessKinds.NameRegex)
            {
                try
                {
                    _ = new Regex(Value);
                }
                catch (ArgumentException)
                {
                    return false;
                }
            }

            return true;
        }
    }

    public string Rule(string target) =>
        string.Join(",", new[] { Kind, Value, target }.Concat(Options));

    public bool Matches(string path) =>
        Kind == ProcessKinds.PathRegex && Regex.IsMatch(path, Value);

    public bool Equals(ProcessKey? other) =>
        other is not null
        && Kind == other.Kind
        && Value == other.Value
        && Options.SequenceEqual(other.Options);

    public override int GetHashCode() => HashCode.Combine(Kind, Value, string.Join("|", Options));
}

/// <summary>覆写目标（basic=DIRECT/REJECT；group/node 名）。</summary>
public sealed record ProcessTarget(string Kind, string Name)
{
    public const string Basic = "basic";
    public const string Group = "group";
    public const string Node = "node";

    public static ProcessTarget Direct { get; } = new(Basic, "DIRECT");
    public static ProcessTarget Reject { get; } = new(Basic, "REJECT");

    public bool Equals(ProcessTarget? other) => other is not null && Kind == other.Kind && Name == other.Name;
    public override int GetHashCode() => HashCode.Combine(Kind, Name);
}

/// <summary>账本条目（original＝改写前的手写 PROCESS-* 键，用于移除原行）。</summary>
public sealed record ProcessEntry(
    Guid Id,
    ProcessKey? Original,
    ProcessKey Key,
    ProcessTarget? Target,
    bool Enabled,
    string? AppName,
    string? Path);

/// <summary>进程规则账本（version/revision/enabled/records）。validate fail-closed。</summary>
public sealed record ProcessBook(
    int Version,
    int Revision,
    bool Enabled,
    IReadOnlyList<ProcessEntry> Records)
{
    public static ProcessBook Empty { get; } = new(1, 0, false, Array.Empty<ProcessEntry>());

    /// <summary>校验（源：ProcessBook.validate）：version/revision 域＋键有效＋目标或原键一致＋id/原键/输出键不重。</summary>
    public void Validate()
    {
        if (Version != 1 || Revision < 0)
        {
            throw new ProcessIssueException(ProcessIssue.Storage);
        }

        var originals = new HashSet<ProcessKey>();
        var outputs = new HashSet<ProcessKey>();
        var ids = new HashSet<Guid>();
        foreach (ProcessEntry entry in Records)
        {
            if (!entry.Key.Valid
                || (entry.Original is not null && !entry.Original.Valid)
                || (entry.Target is null && !Equals(entry.Original, entry.Key)))
            {
                throw new ProcessIssueException(ProcessIssue.Expression);
            }

            if (!ids.Add(entry.Id)
                || (entry.Original is not null && !originals.Add(entry.Original))
                || !outputs.Add(entry.Key))
            {
                throw new ProcessIssueException(ProcessIssue.Duplicate);
            }
        }
    }
}

/// <summary>进程覆写错误分类（源：ProcessIssue）。</summary>
public enum ProcessIssue
{
    Storage,
    Expression,
    Duplicate,
    Source,
    Stale,
    Unverified,
    Recovery,
    Selection,
}

public sealed class ProcessIssueException : Exception
{
    public ProcessIssueException(ProcessIssue issue) : base(issue.ToString()) => Issue = issue;
    public ProcessIssue Issue { get; }
}
