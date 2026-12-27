using Avalonia.Threading;
using ClashBarX.Core.Process;
using ClashBarX.Core.Rules;
using ClashBarX.Avalonia.Interop;
using ClashBarX.Avalonia.Persistence;
using ClashBarX.Avalonia.ViewModels;

namespace ClashBarX.Avalonia;

/// <summary>v1.4.0 W7 进程覆写 App 层：合成前插（D2）＋两段式事务接线＋VM/UI 装配。
/// 进程枚举 Win API 落 Interop（Core 零 P/Invoke）。</summary>
internal sealed partial class AppHost
{
    private static readonly string BootIdentifier = Guid.NewGuid().ToString("N");
    private ProcessStorage? _processStorage;
    private CoreRuntimeStateStore? _processStateStore;
    private ProcessBook _processBook = ProcessBook.Empty;
    private ProcessOverridesViewModel? _processSection;
    private string? _processLaunchPath;

    private void SetupProcessOverrides()
    {
        string stateDir = Path.Combine(ClashBarXPaths.AppDataRoot(), "state");
        _processStorage = new ProcessStorage(stateDir);
        _processStateStore = new CoreRuntimeStateStore(stateDir);
        _processBook = _processStorage.Read();
        _processSection = new ProcessOverridesViewModel
        {
            ReadBook = () => _processBook,
            EnumerateProcesses = () => ProcessEnumerator.Enumerate()
                .Select(p => new ProcessChoiceViewModel(p.Pid, p.Path)).ToList(),
            SaveRequested = book => _ = SaveProcessBookAsync(book),
            ReadTargets = ReadSessionTargets,
        };
        _processSection.LoadTargets();
        _processSection.Load(_processBook);
        _mainWindow.SetProcessSection(_processSection);
    }

    /// <summary>W7 会话目标集（ProcessSource.Targets：direct/reject＋生效配置 group/node 全集）；坏配置兜底 basic 二元。</summary>
    private IReadOnlyList<ProcessTarget> ReadSessionTargets()
    {
        try
        {
            string? path = _subscriptions?.GetSelectedConfigPath() ?? ClashBarXPaths.DefaultConfigPath();
            if (path is not null && File.Exists(path))
            {
                return new ProcessSource(File.ReadAllText(path)).Targets;
            }
        }
        catch (Exception error) when (error is ProcessIssueException or IOException)
        {
        }

        return new[] { ProcessTarget.Direct, ProcessTarget.Reject };
    }

    /// <summary>W7 D2：账本前插合成（规则覆写后、tun 前）。解析失败阻断不降级（throw 穿透启动链）。</summary>
    private (string LaunchPath, string? WorkingDirectory) ApplyProcessOverridesToLaunch(string launchPath, string? workingDirectory)
    {
        if (_processStorage is null)
        {
            return (launchPath, workingDirectory);
        }

        ProcessBook book = _processStorage.Read();
        _processBook = book;
        if (book.Records.Count == 0)
        {
            return (launchPath, workingDirectory);
        }

        string yaml = File.ReadAllText(launchPath);
        var source = new ProcessSource(yaml);
        ProcessOutput output = source.Merge(book);   // ProcessIssueException 穿透＝阻断
        if (string.Equals(output.Yaml, yaml, StringComparison.Ordinal))
        {
            return (launchPath, workingDirectory);
        }

        string dir = Path.Combine(ClashBarXPaths.AppDataRoot(), "state", "process");
        Directory.CreateDirectory(dir);
        string target = Path.Combine(dir, "runtime-" + Path.GetFileNameWithoutExtension(launchPath) + ".yaml");
        string tmp = target + ".tmp";
        File.WriteAllText(tmp, output.Yaml, new System.Text.UTF8Encoding(false));
        File.Move(tmp, target, overwrite: true);
        _processLaunchPath = target;
        Dispatcher.UIThread.Post(() => AppendLog(L("log.process.synthesized", book.Records.Count)));
        return (target, workingDirectory);
    }

    /// <summary>W7 事务：启动成功后写运行态 pending（空指纹＝待 readiness 核验）。</summary>
    private void NoteCoreStartedForProcessTransaction(string launchPath)
    {
        if (_processStateStore is null || _processManager?.RunningProcessId is not { } pid)
        {
            return;
        }

        _processLaunchPath = launchPath;
        long startTime = ProcessEnumerator.ReadStartTime(pid) ?? 0;
        var record = new CoreRuntimeState(
            CoreRuntimeState.CurrentSchemaVersion,
            BootIdentifier,
            pid,
            startTime,
            ClashBarXPaths.CoreDirectory() + Path.DirectorySeparatorChar + "mihomo.exe",
            launchPath,
            "",   // pending 态：空指纹＝待 readiness /rules 读回核验后 confirm（源：CoreRuntimeStateStore 两段式）
            ResolveActiveController().Controller);
        _processStateStore.Save(record);
    }

    /// <summary>W7 事务：readiness 后 /rules 读回核验（含账本条目＝fail-closed）→confirm；缺失 invalidate＋告警。</summary>
    private async Task VerifyProcessRulesOnReadyAsync()
    {
        if (_processStateStore is null || _processLaunchPath is not { } launchPath || _rulesBoard is null)
        {
            return;
        }

        CoreRuntimeState? record = _processStateStore.Load();
        if (record is null || !string.IsNullOrEmpty(record.ConfigFingerprint))
        {
            return;   // 无运行态或已 confirmed（指纹非空）→幂等跳过；仅 pending（空指纹）待核验
        }

        try
        {
            string yaml = File.ReadAllText(launchPath);
            var source = new ProcessSource(yaml);
            RulesBoard board = await _rulesBoard.RefreshAsync();
            new ProcessOutput(yaml, source.Rules, new HashSet<Guid>()).Verify(board.Rules);
            _processStateStore.Confirm(record with { ConfigFingerprint = CoreRuntimeState.FingerprintOfContentsAt(launchPath) });
        }
        catch (Exception error) when (error is ProcessIssueException or IOException)
        {
            _processStateStore.InvalidateConfigFingerprint(record.Pid);
            Dispatcher.UIThread.Post(() => AppendLog(L("log.process.unverified")));
        }
    }

    /// <summary>W7 事务：重载/停止 invalidate（崩溃安全）。</summary>
    private void InvalidateProcessTransaction()
    {
        if (_processStateStore is null || _processManager?.RunningProcessId is not { } pid)
        {
            return;
        }

        _processStateStore.InvalidateConfigFingerprint(pid);
    }

    /// <summary>W7 L2：保存账本（stage→合成校验→commit；运行核吃产物经 PUT payload＋读回 confirm）。</summary>
    private Task<bool> SaveProcessBookAsync(ProcessBook draft)
    {
        if (_processStorage is null || _isSwitchingMachine || _remoteStore?.IsRemoteTarget == true)
        {
            return Task.FromResult(false);
        }

        try
        {
            draft.Validate();
            ProcessStorage.StagedBook staged = _processStorage.Stage(draft);
            try
            {
                string? configPath = _subscriptions?.GetSelectedConfigPath();
                if (configPath is not null && File.Exists(configPath))
                {
                    var source = new ProcessSource(File.ReadAllText(configPath));
                    source.Merge(draft);   // 合成校验 fail-closed（坏 YAML/anchor 歧义阻断）
                }

                staged.Commit();
                _processBook = staged.Book;
                _processSection?.Load(staged.Book);
                return Task.FromResult(true);
            }
            catch
            {
                staged.Cleanup();
                throw;
            }
        }
        catch (Exception error) when (error is ProcessIssueException or IOException)
        {
            Dispatcher.UIThread.Post(() => AppendLog(L("log.process.save_failed", error.Message)));
            return Task.FromResult(false);
        }
    }
}
