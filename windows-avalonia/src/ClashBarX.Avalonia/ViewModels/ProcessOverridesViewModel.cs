using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Runtime.CompilerServices;
using ClashBarX.Core.Process;

namespace ClashBarX.Avalonia.ViewModels;

/// <summary>进程选择项（枚举产物 pid＋路径）。</summary>
public sealed record ProcessChoiceViewModel(int Pid, string Path);

/// <summary>账本条目行 VM（kind/value/target/enabled）。</summary>
public sealed class ProcessEntryViewModel : INotifyPropertyChanged
{
    private bool _enabled;
    private string _target;

    public ProcessEntryViewModel(ProcessEntry entry)
    {
        Id = entry.Id;
        Kind = entry.Key.Kind;
        Value = entry.Key.Value;
        Original = entry.Original;
        _enabled = entry.Enabled;
        _target = entry.Target?.Name ?? "DIRECT";
        AppName = entry.AppName;
        Path = entry.Path;
    }

    public Guid Id { get; }
    public string Kind { get; }
    public string Value { get; }
    public ProcessKey? Original { get; }
    public string? AppName { get; }
    public string? Path { get; }

    public bool Enabled
    {
        get => _enabled;
        set => SetProperty(ref _enabled, value);
    }

    public string Target
    {
        get => _target;
        set => SetProperty(ref _target, value);
    }

    public ProcessEntry ToEntry() =>
        new(Id, Original, new ProcessKey(Kind, Value, Array.Empty<string>()),
            new ProcessTarget(ProcessTarget.Basic, Target), Enabled, AppName, Path);

    public event PropertyChangedEventHandler? PropertyChanged;

    private bool SetProperty<T>(ref T field, T value, [CallerMemberName] string? name = null)
    {
        if (EqualityComparer<T>.Default.Equals(field, value))
        {
            return false;
        }

        field = value;
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
        return true;
    }
}

/// <summary>W7 进程覆写账本 VM（源：AppViewModel+ProcessOverrides 等价语义：draft/revision/save）。
/// 保存委托/枚举委托/读账本委托注入（可测）。</summary>
public sealed class ProcessOverridesViewModel : INotifyPropertyChanged
{
    private bool _enabled;
    private int _revision;
    private string _message = "";

    public Func<ProcessBook>? ReadBook { get; set; }
    public Func<IReadOnlyList<ProcessChoiceViewModel>>? EnumerateProcesses { get; set; }
    public Func<ProcessBook, Task<bool>>? SaveRequested { get; set; }

    public ObservableCollection<ProcessEntryViewModel> Entries { get; } = new();
    public ObservableCollection<ProcessChoiceViewModel> Choices { get; } = new();

    public bool Enabled
    {
        get => _enabled;
        set => SetProperty(ref _enabled, value);
    }

    public int Revision
    {
        get => _revision;
        private set => SetProperty(ref _revision, value);
    }

    public string Message
    {
        get => _message;
        private set => SetProperty(ref _message, value);
    }

    public void Load(ProcessBook book)
    {
        _enabled = book.Enabled;
        _revision = book.Revision;
        Entries.Clear();
        foreach (ProcessEntry entry in book.Records)
        {
            Entries.Add(new ProcessEntryViewModel(entry));
        }

        OnPropertyChanged(nameof(Enabled));
        OnPropertyChanged(nameof(Revision));
    }

    public void RefreshChoices()
    {
        Choices.Clear();
        if (EnumerateProcesses is null)
        {
            return;
        }

        foreach (ProcessChoiceViewModel choice in EnumerateProcesses())
        {
            Choices.Add(choice);
        }
    }

    public void AddEntry(string kind, string value, string target, string? path = null)
    {
        var entry = new ProcessEntry(Guid.NewGuid(), null,
            new ProcessKey(kind, value, Array.Empty<string>()),
            new ProcessTarget(ProcessTarget.Basic, target), true, null, path);
        Entries.Add(new ProcessEntryViewModel(entry));
    }

    public void RemoveEntry(Guid id)
    {
        ProcessEntryViewModel? row = Entries.FirstOrDefault(e => e.Id == id);
        if (row is not null)
        {
            Entries.Remove(row);
        }
    }

    public ProcessBook BuildDraft() =>
        new(1, Revision, Enabled, Entries.Select(e => e.ToEntry()).ToList());

    public async Task<bool> SaveAsync()
    {
        if (SaveRequested is null)
        {
            return false;
        }

        bool ok = await SaveRequested(BuildDraft());
        Message = ok ? "saved" : "failed";
        if (ok && ReadBook is not null)
        {
            Load(ReadBook());
        }

        return ok;
    }

    public event PropertyChangedEventHandler? PropertyChanged;

    private void OnPropertyChanged(string? name) =>
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));

    private bool SetProperty<T>(ref T field, T value, [CallerMemberName] string? name = null)
    {
        if (EqualityComparer<T>.Default.Equals(field, value))
        {
            return false;
        }

        field = value;
        OnPropertyChanged(name);
        return true;
    }
}
