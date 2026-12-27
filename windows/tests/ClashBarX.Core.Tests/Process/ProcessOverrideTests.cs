using ClashBarX.Core.Models;
using ClashBarX.Core.Process;

namespace ClashBarX.Core.Tests.Process;

/// <summary>W7 进程覆写 L1：合成前插序位（D2）＋anchor/merge key 双路径＋坏 YAML 阻断＋
/// 两段式事务三态＋/rules 读回 fail-closed＋账本校验（源 Mac ProcessOverrideTests 核心用例重写）。</summary>
public class ProcessOverrideTests
{
    private const string PlainYaml =
        "mode: rule\nrules:\n  - 'DOMAIN,example.com,DIRECT'\n  - 'MATCH,DIRECT'\n";

    private const string AnchorYaml =
        "common: &base\n  type: select\nproxies:\n  - name: n1\n    <<: *base\nrules:\n  - 'DOMAIN,example.com,DIRECT'\n  - 'MATCH,DIRECT'\n";

    private static ProcessEntry Entry(string value, string target, ProcessKey? original = null) =>
        new(Guid.NewGuid(), original, new ProcessKey(ProcessKinds.Name, value, Array.Empty<string>()),
            new ProcessTarget(ProcessTarget.Basic, target), true, null, null);

    private static ProcessBook Book(bool enabled, params ProcessEntry[] records) =>
        new(1, 0, enabled, records);

    // ---- 合成前插序位 ----

    [Fact]
    public void 前插_D2最高序位压原规则()
    {
        var source = new ProcessSource(PlainYaml);
        ProcessOutput output = source.Merge(Book(true, Entry("app.exe", "DIRECT")));

        Assert.Equal("PROCESS-NAME,app.exe,DIRECT", output.Rules[0]);
        Assert.Equal("DOMAIN,example.com,DIRECT", output.Rules[1]);
        Assert.Contains("PROCESS-NAME,app.exe,DIRECT", output.Yaml);
    }

    [Fact]
    public void 前插_移除原手写PROCESS行()
    {
        string yaml = "rules:\n  - 'PROCESS-NAME,app.exe,REJECT'\n  - 'MATCH,DIRECT'\n";
        var source = new ProcessSource(yaml);
        var original = new ProcessKey(ProcessKinds.Name, "app.exe", Array.Empty<string>());
        ProcessOutput output = source.Merge(Book(true, Entry("app.exe", "DIRECT", original)));

        Assert.Equal(new[] { "PROCESS-NAME,app.exe,DIRECT", "MATCH,DIRECT" }, output.Rules);
        Assert.DoesNotContain("REJECT", output.Yaml);
    }

    [Fact]
    public void 账本关闭_规则不变返回原yaml()
    {
        var source = new ProcessSource(PlainYaml);
        ProcessOutput output = source.Merge(Book(false, Entry("app.exe", "DIRECT")));

        Assert.Equal(PlainYaml, output.Yaml);
        Assert.Equal(source.Rules, output.Rules);
    }

    [Fact]
    public void 目标不存在_记invalid不前插()
    {
        var source = new ProcessSource(PlainYaml);
        ProcessOutput output = source.Merge(Book(true, Entry("app.exe", "NOPE")));

        Assert.Single(output.Invalid);
        Assert.Equal(source.Rules, output.Rules);
    }

    // ---- anchor/merge key 双路径 ----

    [Fact]
    public void anchor配置_字符串路径保anchor()
    {
        var source = new ProcessSource(AnchorYaml);
        ProcessOutput output = source.Merge(Book(true, Entry("app.exe", "DIRECT")));

        Assert.Equal("PROCESS-NAME,app.exe,DIRECT", output.Rules[0]);
        Assert.Contains("&base", output.Yaml);   // anchor 原样保留
        Assert.Contains("*base", output.Yaml);   // alias 保留
        Assert.Contains("<<:", output.Yaml);     // merge key 保留
        // 重解析校验 fail-closed 不变
        Assert.Equal(output.Rules, new ProcessSource(output.Yaml).Rules);
    }

    [Fact]
    public void 通用图路径_无anchor重写rules()
    {
        var source = new ProcessSource(PlainYaml);
        ProcessOutput output = source.Merge(Book(true, Entry("app.exe", "DIRECT")));
        Assert.Equal(output.Rules, new ProcessSource(output.Yaml).Rules);
    }

    [Fact]
    public void off配置_覆写启用_强制always()
    {
        // BOSS 真机 2026-12-27 Mac 同族：源配置 off＋覆写启用⇒合成输出必须 always，否则规则永不命中。
        string offYaml = "find-process-mode: 'off'\n" + PlainYaml;
        var source = new ProcessSource(offYaml);
        Assert.True(source.DetectionOff);
        ProcessOutput output = source.Merge(Book(true, Entry("app.exe", "DIRECT")));
        Assert.Contains("find-process-mode: always", output.Yaml);
        Assert.DoesNotContain("'off'", output.Yaml);
        // 账本关闭⇒不碰源配置的 off。
        Assert.Equal(offYaml, source.Merge(Book(false, Entry("app.exe", "DIRECT"))).Yaml);
    }

    [Fact]
    public void off配置_anchor路径_强制always保anchor()
    {
        string offAnchor = "find-process-mode: 'off'\n" + AnchorYaml;
        var source = new ProcessSource(offAnchor);
        ProcessOutput output = source.Merge(Book(true, Entry("app.exe", "DIRECT")));
        Assert.Contains("find-process-mode: always", output.Yaml);
        Assert.Contains("&base", output.Yaml);
    }

    [Fact]
    public void 重复键_fail_closed拒()
    {
        string yaml = "mode: rule\nmode: global\nrules:\n  - 'MATCH,DIRECT'\n";
        Assert.Throws<ProcessIssueException>(() => new ProcessSource(yaml).Merge(Book(true, Entry("a", "DIRECT"))));
    }

    // ---- 坏 YAML 阻断 ----

    [Fact]
    public void 坏YAML_构造阻断() =>
        Assert.Throws<ProcessIssueException>(() => new ProcessSource("mode: [unclosed"));

    [Fact]
    public void 空配置_构造阻断() =>
        Assert.Throws<ProcessIssueException>(() => new ProcessSource(""));

    [Fact]
    public void rules非sequence_构造阻断() =>
        Assert.Throws<ProcessIssueException>(() => new ProcessSource("rules: notaseq\n"));

    [Fact]
    public void rules含非scalar_构造阻断() =>
        Assert.Throws<ProcessIssueException>(() => new ProcessSource("rules:\n  - [a, b]\n"));

    // ---- /rules 读回 fail-closed ----

    [Fact]
    public void verify_count不匹配抛Unverified()
    {
        var output = new ProcessOutput(PlainYaml, new[] { "PROCESS-NAME,a,DIRECT" }, new HashSet<Guid>());
        Assert.Throws<ProcessIssueException>(() => output.Verify(Array.Empty<RuleItem>()));
    }

    [Fact]
    public void verify_process规则agree通过()
    {
        var output = new ProcessOutput(PlainYaml, new[] { "PROCESS-NAME,a,DIRECT" }, new HashSet<Guid>());
        output.Verify(new[] { new RuleItem("PROCESS-NAME", "a", "DIRECT") });
    }

    [Fact]
    public void verify_process规则policy不符抛()
    {
        var output = new ProcessOutput(PlainYaml, new[] { "PROCESS-NAME,a,DIRECT" }, new HashSet<Guid>());
        Assert.Throws<ProcessIssueException>(() => output.Verify(new[] { new RuleItem("PROCESS-NAME", "a", "REJECT") }));
    }

    [Fact]
    public void verify_ordinary_domain通过()
    {
        var output = new ProcessOutput(PlainYaml, new[] { "DOMAIN,example.com,DIRECT" }, new HashSet<Guid>());
        output.Verify(new[] { new RuleItem("DOMAIN", "example.com", "DIRECT") });
    }

    [Fact]
    public void verify_ordinary_match通过()
    {
        var output = new ProcessOutput(PlainYaml, new[] { "MATCH,DIRECT" }, new HashSet<Guid>());
        output.Verify(new[] { new RuleItem("MATCH", "", "DIRECT") });
    }

    [Fact]
    public void verify_ordinary_payload不符抛()
    {
        var output = new ProcessOutput(PlainYaml, new[] { "DOMAIN,example.com,DIRECT" }, new HashSet<Guid>());
        Assert.Throws<ProcessIssueException>(() => output.Verify(new[] { new RuleItem("DOMAIN", "other.com", "DIRECT") }));
    }

    // ---- 账本校验 ----

    [Fact]
    public void validate_重复输出键抛Duplicate()
    {
        var book = Book(true, Entry("a", "DIRECT"), Entry("a", "REJECT"));
        Assert.Throws<ProcessIssueException>(() => book.Validate());
    }

    [Fact]
    public void validate_非法键抛Expression()
    {
        var entry = new ProcessEntry(Guid.NewGuid(), null,
            new ProcessKey(ProcessKinds.Name, "bad,value", Array.Empty<string>()),
            ProcessTarget.Direct, true, null, null);
        Assert.Throws<ProcessIssueException>(() => Book(true, entry).Validate());
    }

    [Fact]
    public void validate_无目标且original不等于key抛Expression()
    {
        var entry = new ProcessEntry(Guid.NewGuid(),
            new ProcessKey(ProcessKinds.Name, "other", Array.Empty<string>()),
            new ProcessKey(ProcessKinds.Name, "a", Array.Empty<string>()),
            null, true, null, null);
        Assert.Throws<ProcessIssueException>(() => Book(true, entry).Validate());
    }

    [Fact]
    public void ProcessKey_正则非法invalid() =>
        Assert.False(new ProcessKey(ProcessKinds.NameRegex, "([", Array.Empty<string>()).Valid);

    [Fact]
    public void ProcessKey_选项白名单外invalid() =>
        Assert.False(new ProcessKey(ProcessKinds.Name, "a", new[] { "bogus" }).Valid);

    // ---- 两段式事务三态 ----

    private static CoreRuntimeState Record(string fingerprint = "fp", string controller = "127.0.0.1:9090") =>
        new(1, "boot", 42, 1000, "C:\\core\\mihomo.exe", "C:\\cfg.yaml", fingerprint, controller);

    private static CoreProcessSnapshot Snapshot(int pid = 42, long start = 1000) =>
        new(pid, start, "C:\\core\\mihomo.exe");

    [Fact]
    public void resolve_无record_None() =>
        Assert.Equal(CoreRuntimeStateResolution.None,
            CoreRuntimeStateEvaluator.Resolve(null, "boot", Snapshot(), "127.0.0.1:9090", "fp"));

    [Fact]
    public void resolve_pid或startTime不符_Ignore() =>
        Assert.Equal(CoreRuntimeStateResolution.Ignore,
            CoreRuntimeStateEvaluator.Resolve(Record(), "boot", Snapshot(pid: 43), "127.0.0.1:9090", "fp"));

    [Fact]
    public void resolve_boot不符_Ignore() =>
        Assert.Equal(CoreRuntimeStateResolution.Ignore,
            CoreRuntimeStateEvaluator.Resolve(Record(), "other", Snapshot(), "127.0.0.1:9090", "fp"));

    [Fact]
    public void resolve_指纹漂移_Replace() =>
        Assert.Equal(CoreRuntimeStateResolution.Replace,
            CoreRuntimeStateEvaluator.Resolve(Record(), "boot", Snapshot(), "127.0.0.1:9090", "different"));

    [Fact]
    public void resolve_controller不符_Replace() =>
        Assert.Equal(CoreRuntimeStateResolution.Replace,
            CoreRuntimeStateEvaluator.Resolve(Record(), "boot", Snapshot(), "127.0.0.1:9091", "fp"));

    [Fact]
    public void resolve_全匹配_Adopt() =>
        Assert.Equal(CoreRuntimeStateResolution.Adopt,
            CoreRuntimeStateEvaluator.Resolve(Record(), "boot", Snapshot(), "127.0.0.1:9090", "fp"));

    [Fact]
    public void fingerprint_sha256稳定() =>
        Assert.Equal(CoreRuntimeState.Fingerprint("abc"), CoreRuntimeState.Fingerprint("abc"));

    // ---- 事务存储 ----

    private static string TempDir() =>
        Directory.CreateDirectory(Path.Combine(Path.GetTempPath(), "clashbarx-w7-" + Guid.NewGuid().ToString("N"))).FullName;

    [Fact]
    public void store_confirm_成功落盘()
    {
        string dir = TempDir();
        var store = new CoreRuntimeStateStore(dir);
        var record = Record();
        store.Save(record with { ConfigFingerprint = "" });   // pending 态
        store.Confirm(record);
        Assert.Equal(record, store.Load());
    }

    [Fact]
    public void store_confirm_stale抛()
    {
        string dir = TempDir();
        var store = new CoreRuntimeStateStore(dir);
        Assert.Throws<ProcessIssueException>(() => store.Confirm(Record()));   // 磁盘无 pending
    }

    [Fact]
    public void store_invalidate清指纹()
    {
        string dir = TempDir();
        var store = new CoreRuntimeStateStore(dir);
        store.Save(Record());
        store.InvalidateConfigFingerprint(42);
        Assert.Equal("", store.Load()!.ConfigFingerprint);
    }

    [Fact]
    public void storage_stage_revision递增_commit落盘()
    {
        string dir = TempDir();
        var storage = new ProcessStorage(dir);
        ProcessStorage.StagedBook staged = storage.Stage(ProcessBook.Empty);
        Assert.Equal(1, staged.Book.Revision);
        staged.Commit();
        Assert.Equal(1, storage.Read().Revision);
    }

    [Fact]
    public void storage_read缺省Empty() =>
        Assert.Equal(ProcessBook.Empty, new ProcessStorage(TempDir()).Read());
}
