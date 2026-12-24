using CommunityToolkit.Mvvm.ComponentModel;
using PetNotch.Core.Island;

namespace PetNotch.Modules.Timers;

/// <summary>Chooses which timer to look at. The others keep running.</summary>
public sealed partial class TimersPanel(IReadOnlyList<TimerActivity> timers, FocusMode focus) : ObservableObject
{
    public IReadOnlyList<TimerActivity> Timers { get; } = timers;

    [ObservableProperty]
    public partial TimerActivity Selected { get; set; } = timers[0];

    public bool IsFocusModeOn
    {
        get => focus.Value;
        set => focus.Value = value;
    }

    internal void RefreshFocusMode() => OnPropertyChanged(nameof(IsFocusModeOn));
}
