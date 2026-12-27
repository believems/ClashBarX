using ClashBarX.ViewModels;
using ClashBarX.Core.Process;

namespace ClashBarX.Tests.Core;

/// <summary>W7 L2：进程覆写 VM 草稿/revision/保存流程（委托注入可测）。</summary>
public class ProcessOverridesViewModelTests
{
    private static ProcessBook Book(bool enabled, int revision, params ProcessEntry[] records) =>
        new(1, revision, enabled, records);

    private static ProcessEntry Entry(string value) =>
        new(Guid.NewGuid(), null, new ProcessKey(ProcessKinds.Name, value, Array.Empty<string>()),
            ProcessTarget.Direct, true, null, null);

    [Fact]
    public void Load_映射entries与enabled与revision()
    {
        var vm = new ProcessOverridesViewModel();
        vm.Load(Book(true, 3, Entry("a.exe"), Entry("b.exe")));

        Assert.True(vm.Enabled);
        Assert.Equal(3, vm.Revision);
        Assert.Equal(2, vm.Entries.Count);
        Assert.Equal("a.exe", vm.Entries[0].Value);
    }

    [Fact]
    public void AddRemove_编辑草稿()
    {
        var vm = new ProcessOverridesViewModel();
        vm.Load(Book(false, 0));
        vm.AddEntry(ProcessKinds.Name, "c.exe", "DIRECT");
        Assert.Single(vm.Entries);

        Guid id = vm.Entries[0].Id;
        vm.RemoveEntry(id);
        Assert.Empty(vm.Entries);
    }

    [Fact]
    public void BuildDraft_保留revision与enabled()
    {
        var vm = new ProcessOverridesViewModel();
        vm.Load(Book(true, 5, Entry("a.exe")));
        vm.Enabled = false;
        ProcessBook draft = vm.BuildDraft();

        Assert.Equal(5, draft.Revision);
        Assert.False(draft.Enabled);
        Assert.Single(draft.Records);
    }

    [Fact]
    public async Task SaveAsync_成功_commit并reload()
    {
        var saved = new List<ProcessBook>();
        var vm = new ProcessOverridesViewModel
        {
            SaveRequested = book =>
            {
                saved.Add(book);
                return Task.FromResult(true);
            },
            ReadBook = () => Book(true, 1, Entry("a.exe")),
        };
        vm.Load(Book(false, 0, Entry("a.exe")));

        bool ok = await vm.SaveAsync();

        Assert.True(ok);
        Assert.Single(saved);
        Assert.Equal(1, vm.Revision);   // reload 后 revision 递增
        Assert.Equal("saved", vm.Message);
    }

    [Fact]
    public async Task SaveAsync_失败_message为failed()
    {
        var vm = new ProcessOverridesViewModel
        {
            SaveRequested = _ => Task.FromResult(false),
        };
        vm.Load(Book(false, 0));

        Assert.False(await vm.SaveAsync());
        Assert.Equal("failed", vm.Message);
    }

    [Fact]
    public void RefreshChoices_注入枚举()
    {
        var vm = new ProcessOverridesViewModel
        {
            EnumerateProcesses = () => new List<ProcessChoiceViewModel> { new(1, "C:\\a.exe"), new(2, "C:\\b.exe") },
        };
        vm.RefreshChoices();
        Assert.Equal(2, vm.Choices.Count);
    }

    [Fact]
    public void EditKind_往返_BuildDraft反映新kind()
    {
        var vm = new ProcessOverridesViewModel();
        vm.Load(Book(true, 0, Entry("a.exe")));
        vm.Entries[0].Kind = ProcessKinds.Path;
        Assert.Equal(ProcessKinds.Path, vm.BuildDraft().Records[0].Key.Kind);
    }

    [Fact]
    public void EditValue_往返_BuildDraft反映新值()
    {
        var vm = new ProcessOverridesViewModel();
        vm.Load(Book(true, 0, Entry("a.exe")));
        vm.Entries[0].Value = "C:\\b.exe";
        Assert.Equal("C:\\b.exe", vm.BuildDraft().Records[0].Key.Value);
    }

    [Fact]
    public void EditTarget_group目标带kind_非硬编码basic()
    {
        var vm = new ProcessOverridesViewModel();
        vm.Load(Book(true, 0, Entry("a.exe")));
        vm.Entries[0].SelectedTarget = new ProcessTarget(ProcessTarget.Group, "PROXY");
        ProcessTarget? target = vm.BuildDraft().Records[0].Target;
        Assert.Equal(ProcessTarget.Group, target?.Kind);
        Assert.Equal("PROXY", target?.Name);
    }

    [Fact]
    public void EditTarget_node目标保留kind()
    {
        var vm = new ProcessOverridesViewModel();
        vm.Load(Book(true, 0, Entry("a.exe")));
        vm.Entries[0].SelectedTarget = new ProcessTarget(ProcessTarget.Node, "n1");
        ProcessTarget? target = vm.BuildDraft().Records[0].Target;
        Assert.Equal(ProcessTarget.Node, target?.Kind);
        Assert.Equal("n1", target?.Name);
    }

    [Fact]
    public void LoadTargets_暴露会话目标集()
    {
        var vm = new ProcessOverridesViewModel
        {
            ReadTargets = () => new List<ProcessTarget>
            {
                ProcessTarget.Direct, ProcessTarget.Reject,
                new(ProcessTarget.Group, "PROXY"), new(ProcessTarget.Node, "n1"),
            },
        };
        vm.LoadTargets();
        Assert.Equal(4, vm.Targets.Count);
        Assert.Contains(vm.Targets, t => t.Kind == ProcessTarget.Group && t.Name == "PROXY");
    }

    [Fact]
    public void AddEntry_resolve目标_group按名解析()
    {
        var vm = new ProcessOverridesViewModel
        {
            ReadTargets = () => new List<ProcessTarget> { ProcessTarget.Direct, new(ProcessTarget.Group, "PROXY") },
        };
        vm.LoadTargets();
        vm.AddEntry(ProcessKinds.Name, "x.exe", "PROXY");
        Assert.Equal(ProcessTarget.Group, vm.Entries[0].SelectedTarget.Kind);
        Assert.Equal("PROXY", vm.Entries[0].SelectedTarget.Name);
    }

    [Fact]
    public void Kinds_六类键暴露()
    {
        var vm = new ProcessOverridesViewModel();
        Assert.Equal(6, vm.Kinds.Count);
        Assert.Contains(ProcessKinds.Name, vm.Kinds);
        Assert.Contains(ProcessKinds.Path, vm.Kinds);
    }

    [Fact]
    public void IsAdding_默认收起_可切换()
    {
        var vm = new ProcessOverridesViewModel();
        Assert.False(vm.IsAdding);
        vm.IsAdding = true;
        Assert.True(vm.IsAdding);
        vm.IsAdding = false;
        Assert.False(vm.IsAdding);
    }

    [Fact]
    public void ShouldPromptEnableOnAdd_首添且关闭_true()
    {
        var vm = new ProcessOverridesViewModel();
        vm.Load(Book(false, 0));
        Assert.True(vm.ShouldPromptEnableOnAdd);
    }

    [Fact]
    public void ShouldPromptEnableOnAdd_已有条目_false()
    {
        var vm = new ProcessOverridesViewModel();
        vm.Load(Book(false, 0, Entry("a.exe")));
        Assert.False(vm.ShouldPromptEnableOnAdd);
    }

    [Fact]
    public void ShouldPromptEnableOnAdd_覆写已开启_false()
    {
        var vm = new ProcessOverridesViewModel();
        vm.Load(Book(true, 0));
        Assert.False(vm.ShouldPromptEnableOnAdd);
    }

    [Fact]
    public void ShouldPromptEnableOnAdd_添加后_false()
    {
        var vm = new ProcessOverridesViewModel();
        vm.Load(Book(false, 0));
        Assert.True(vm.ShouldPromptEnableOnAdd);
        vm.AddEntry(ProcessKinds.Name, "a.exe", "DIRECT");
        Assert.False(vm.ShouldPromptEnableOnAdd);
    }

    [Fact]
    public void SetChoices_填充全集与过滤集()
    {
        var vm = new ProcessOverridesViewModel();
        vm.SetChoices(new List<ProcessChoiceViewModel> { new(1, "C:\\a.exe"), new(2, "C:\\b.exe") });
        Assert.Equal(2, vm.Choices.Count);
        Assert.Equal(2, vm.FilteredChoices.Count);
    }

    [Fact]
    public void SearchText_按路径过滤_大小写不敏感()
    {
        var vm = new ProcessOverridesViewModel();
        vm.SetChoices(new List<ProcessChoiceViewModel>
        {
            new(1, "C:\\Windows\\notepad.exe"), new(2, "C:\\Tools\\NOTEpad.exe"), new(3, "C:\\other.exe"),
        });
        vm.SearchText = "notepad";
        Assert.Equal(2, vm.FilteredChoices.Count);
        Assert.Equal(3, vm.Choices.Count);
    }

    [Fact]
    public void SearchText_清空_恢复全显()
    {
        var vm = new ProcessOverridesViewModel();
        vm.SetChoices(new List<ProcessChoiceViewModel> { new(1, "C:\\a.exe"), new(2, "C:\\b.exe") });
        vm.SearchText = "a.exe";
        Assert.Single(vm.FilteredChoices);
        vm.SearchText = "";
        Assert.Equal(2, vm.FilteredChoices.Count);
    }

    [Fact]
    public void IsRefreshing_默认false_可切换()
    {
        var vm = new ProcessOverridesViewModel();
        Assert.False(vm.IsRefreshing);
        vm.IsRefreshing = true;
        Assert.True(vm.IsRefreshing);
    }

    [Fact]
    public void PickerDisplayPath_未选为空_选中反映路径()
    {
        var vm = new ProcessOverridesViewModel();
        Assert.Equal("", vm.PickerDisplayPath);
        vm.SelectedChoice = new ProcessChoiceViewModel(1, "C:\\a.exe");
        Assert.Equal("C:\\a.exe", vm.PickerDisplayPath);
        vm.SelectedChoice = null;
        Assert.Equal("", vm.PickerDisplayPath);
    }

    [Fact]
    public void SetChoices_按路径去重并排序()
    {
        var vm = new ProcessOverridesViewModel();
        vm.SetChoices(new List<ProcessChoiceViewModel>
        {
            new(1, "C:\\Windows\\svchost.exe"), new(2, "C:\\Windows\\svchost.exe"),
            new(3, "C:\\Windows\\svchost.exe"), new(4, "C:\\a.exe"), new(5, "C:\\b.exe"),
        });
        Assert.Equal(3, vm.Choices.Count);
        Assert.Equal("C:\\a.exe", vm.Choices[0].Path);
        Assert.Equal("C:\\b.exe", vm.Choices[1].Path);
        Assert.Equal("C:\\Windows\\svchost.exe", vm.Choices[2].Path);
    }
}
