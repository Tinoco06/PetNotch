using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;

namespace PetNotch.UI.Settings.Rows;

/// <summary>Something to do rather than to choose.</summary>
/// <param name="confirmation">Asked on the button itself before doing what cannot be undone.</param>
public sealed partial class ActionRow(string title, string? description, string label, Action action, string? confirmation = null)
    : SettingsRow(title, description)
{
    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(Label))]
    private partial bool IsWaiting { get; set; }

    public string Label => IsWaiting ? confirmation! : label;

    /// <summary>The user went on to something else, so the question no longer stands.</summary>
    public override void Refresh()
    {
        IsWaiting = false;
        base.Refresh();
    }

    [RelayCommand]
    private void Run()
    {
        IsWaiting = confirmation is not null && !IsWaiting;
        if (!IsWaiting) action();
    }
}
