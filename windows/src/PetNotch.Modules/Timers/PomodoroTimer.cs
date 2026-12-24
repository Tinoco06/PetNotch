using CommunityToolkit.Mvvm.Input;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Settings;

namespace PetNotch.Modules.Timers;

public enum PomodoroPhase { Focus, ShortBreak, LongBreak }

/// <summary>Alternates work and breaks, with a longer break after several rounds.</summary>
public sealed partial class PomodoroTimer(TimeProvider time, ISettingsService settings, ILocalizationService text)
    : TimerActivity(time, text)
{
    private ProductivitySettings Settings => settings.Current.Productivity;

    public PomodoroPhase Phase { get; private set; }

    /// <summary>From 1 to <see cref="Rounds"/>.</summary>
    public int Round { get; private set; } = 1;
    public int Rounds => Settings.RoundsBeforeLongBreak;
    public string RoundText => Text.Format("Pomodoro.Round", Round, Rounds);

    public override string Name => Text["Timer.Pomodoro"];
    public override string Title => Text[$"Pomodoro.{Phase}"];
    public override IconKind Icon => Phase == PomodoroPhase.Focus ? IconKind.Focus : IconKind.Break;
    public override TimeSpan? Duration => TimeSpan.FromMinutes(Phase switch
    {
        PomodoroPhase.Focus => Settings.FocusMinutes,
        PomodoroPhase.ShortBreak => Settings.ShortBreakMinutes,
        _ => Settings.LongBreakMinutes,
    });

    internal override (string Title, string Detail) Finish()
    {
        var finished = Phase;
        MoveOn();
        if (Settings.StartsNextPhaseAutomatically) Time.Start();
        return (Text[$"Pomodoro.{finished}Done"], Text.Format("Pomodoro.Next", Title));
    }

    internal void Restore(RunningTimeState time, PomodoroPhase phase, int round)
    {
        Phase = Enum.IsDefined(phase) ? phase : PomodoroPhase.Focus;
        Round = Math.Clamp(round, 1, Rounds);
        Time.Restore(time);
    }

    /// <summary>Leaves the current phase without waiting for its end.</summary>
    [RelayCommand]
    private void Skip()
    {
        var wasRunning = IsRunning;
        MoveOn();
        if (wasRunning) Time.Start();
        NotifyChanged();
    }

    /// <summary>Back to the first round.</summary>
    protected override void Reset()
    {
        (Phase, Round) = (PomodoroPhase.Focus, 1);
        base.Reset();
    }

    private void MoveOn()
    {
        (Phase, Round) = Phase switch
        {
            PomodoroPhase.Focus => (Round >= Rounds ? PomodoroPhase.LongBreak : PomodoroPhase.ShortBreak, Round),
            PomodoroPhase.ShortBreak => (PomodoroPhase.Focus, Round + 1),
            _ => (PomodoroPhase.Focus, 1),
        };
        Time.Reset();
    }
}
