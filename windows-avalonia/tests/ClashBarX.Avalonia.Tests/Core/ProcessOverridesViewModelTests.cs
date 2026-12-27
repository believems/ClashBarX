using ClashBarX.Avalonia.ViewModels;
using ClashBarX.Core.Process;

namespace ClashBarX.Avalonia.Tests.Core;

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
}
