using System.Text.Json;
using System.Text.Json.Serialization;

namespace ClashBarX.Core.Process;

/// <summary>W7 进程覆写持久化 source-gen 上下文（ProcessBook＋CoreRuntimeState；AOT 净形）。</summary>
[JsonSourceGenerationOptions(WriteIndented = true)]
[JsonSerializable(typeof(ProcessBook))]
[JsonSerializable(typeof(CoreRuntimeState))]
internal sealed partial class ProcessJsonContext : JsonSerializerContext;

/// <summary>账本存储（JSON 落运行数据目录；stage/commit 原子，revision 递增；源：ProcessStorage）。</summary>
public sealed class ProcessStorage
{
    private readonly string _fileUrl;
    private readonly object _gate = new();

    public ProcessStorage(string stateDirectory) =>
        _fileUrl = Path.Combine(stateDirectory, "process-overrides.json");

    public ProcessBook Read()
    {
        lock (_gate)
        {
            try
            {
                return File.Exists(_fileUrl)
                    ? JsonSerializer.Deserialize(File.ReadAllText(_fileUrl), ProcessJsonContext.Default.ProcessBook) ?? ProcessBook.Empty
                    : ProcessBook.Empty;
            }
            catch (Exception error) when (error is JsonException or IOException)
            {
                throw new ProcessIssueException(ProcessIssue.Storage);
            }
        }
    }

    /// <summary>暂存（revision+1 写 .tmp）；commit 原子 Move 落盘；cleanup 删 .tmp。</summary>
    public StagedBook Stage(ProcessBook book)
    {
        lock (_gate)
        {
            ProcessBook staged = book with { Revision = book.Revision + 1 };
            Directory.CreateDirectory(Path.GetDirectoryName(_fileUrl)!);
            string tmp = _fileUrl + ".tmp";
            File.WriteAllText(tmp, JsonSerializer.Serialize(staged, ProcessJsonContext.Default.ProcessBook));
            return new StagedBook(staged, tmp, _fileUrl);
        }
    }

    public sealed class StagedBook
    {
        private readonly string _tmp;
        private readonly string _final;

        internal StagedBook(ProcessBook book, string tmp, string final)
        {
            Book = book;
            _tmp = tmp;
            _final = final;
        }

        public ProcessBook Book { get; }

        public void Commit() => File.Move(_tmp, _final, overwrite: true);

        public void Cleanup()
        {
            try
            {
                File.Delete(_tmp);
            }
            catch (IOException)
            {
            }
        }
    }
}
