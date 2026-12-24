using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;

namespace PetNotch.Modules.Timers;

/// <summary>Something that counts time and can be started, paused, and reset from the island.</summary>
public abstract partial class TimerActivity(TimeProvider time, ILocalizationService text) : ObservableObject, IHasProgress
{
    /// <summary>The user or the end of a phase changed it. Not raised as time passes.</summary>
    internal event Action? Changed;

    public abstract string Name { get; }
    public virtual string Title => Name;
    public abstract IconKind Icon { get; }
    public bool IsRunning => Time.IsRunning;
    public bool IsStarted => IsRunning || Time.Elapsed > TimeSpan.Zero;
    public IconKind ToggleIcon => IsRunning ? IconKind.Pause : IconKind.Play;
    public string ToggleText => Text[IsRunning ? "Timer.Pause" : IsStarted ? "Timer.Resume" : "Timer.Start"];

    /// <summary>Null when it has no end.</summary>
    public abstract TimeSpan? Duration { get; }
    public double? Progress => Duration is { } duration ? Math.Clamp(Time.Elapsed / duration, 0, 1) : null;

    /// <summary>Remaining time, or elapsed when it has no end.</summary>
    public string Display => TextFormats.Clock(Remaining is { } left ? TimeSpan.FromSeconds(Math.Ceiling(left.TotalSeconds)) : Time.Elapsed);

    internal RunningTime Time { get; } = new(time);
    internal TimeSpan? Remaining => Duration is { } duration ? duration > Time.Elapsed ? duration - Time.Elapsed : TimeSpan.Zero : null;

    /// <summary>When what it shows changes.</summary>
    internal TimeSpan UntilNextSecond => TimeSpan.FromTicks(TimeSpan.TicksPerSecond - Time.Elapsed.Ticks % TimeSpan.TicksPerSecond);

    protected ILocalizationService Text { get; } = text;

    internal void Tick()
    {
        OnPropertyChanged(nameof(Display));
        OnPropertyChanged(nameof(Progress));
    }

    internal void Refresh()
    {
        OnPropertyChanged(string.Empty);
        ResetCommand.NotifyCanExecuteChanged();
    }

    /// <summary>Moves on once the time is over.</summary>
    /// <returns>What to tell the user.</returns>
    internal virtual (string Title, string Detail) Finish()
    {
        Time.Reset();
        return (Name, "");
    }

    protected void NotifyChanged()
    {
        Refresh();
        Changed?.Invoke();
    }

    [RelayCommand]
    private void Toggle()
    {
        if (IsRunning) Time.Pause();
        else Time.Start();
        NotifyChanged();
    }

    [RelayCommand(CanExecute = nameof(IsStarted))]
    protected virtual void Reset()
    {
        Time.Reset();
        NotifyChanged();
    }
}

public sealed class StopwatchTimer(TimeProvider time, ILocalizationService text) : TimerActivity(time, text)
{
    public override string Name => Text["Timer.Stopwatch"];
    public override IconKind Icon => IconKind.Stopwatch;
    public override TimeSpan? Duration => null;
}
