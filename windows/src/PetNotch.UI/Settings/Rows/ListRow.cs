using CommunityToolkit.Mvvm.Input;
using PetNotch.Core.Threading;

namespace PetNotch.UI.Settings.Rows;

/// <param name="Id">What tells it apart from the others when it has to be removed.</param>
public sealed record ListEntry(object Id, string Title, string? Detail = null);

/// <summary>Things that the user adds and removes.</summary>
public abstract partial class ListRow(string title, string? description) : SettingsRow(title, description)
{
    /// <summary>The same list while nothing changes, so the button in use is not replaced.</summary>
    public EquatableList<ListEntry> Entries { get; private set; } = [];

    public override void Refresh()
    {
        if (Read() is var latest && !latest.Equals(Entries)) Entries = latest;
        base.Refresh();
    }

    protected abstract EquatableList<ListEntry> Read();

    [RelayCommand]
    protected abstract void Remove(ListEntry entry);
}
