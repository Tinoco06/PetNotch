using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;

namespace PetNotch.Modules.Timers;

/// <summary>What survives a restart.</summary>
public sealed record TimersState
{
    public RunningTimeState Countdown { get; init; } = RunningTimeState.Zero;
    public int CountdownMinutes { get; init; }
    public RunningTimeState Stopwatch { get; init; } = RunningTimeState.Zero;
    public RunningTimeState Pomodoro { get; init; } = RunningTimeState.Zero;
    public PomodoroPhase Phase { get; init; }
    public int Round { get; init; } = 1;
}

public sealed class TimersModule : ModuleBase
{
    private const string StateName = "timers";

    private readonly ISettingsService _settings;
    private readonly ISessionService _session;
    private readonly IStateStore _store;
    private readonly IUserNotifier _notifier;
    private readonly FocusMode _focus;
    private readonly ILocalizationService _text;
    private readonly CountdownTimer _countdown;
    private readonly StopwatchTimer _stopwatch;
    private readonly PomodoroTimer _pomodoro;
    private readonly TimersPanel _panel;
    private readonly Alarm _alarm;
    private bool _needsFocusMode, _turnedFocusModeOn;

    public TimersModule(
        TimeProvider time, IUiDispatcher ui, ISettingsService settings, ISessionService session,
        IStateStore store, IUserNotifier notifier, FocusMode focus, ILocalizationService text)
        : base(new(ModuleIds.Timers, IconKind.Stopwatch, new(1, 0), IslandPriority.Medium, TimeSpan.FromSeconds(6), PanelPage.Focus, 0))
    {
        (_settings, _session, _store, _notifier, _focus, _text) = (settings, session, store, notifier, focus, text);
        (_countdown, _stopwatch, _pomodoro) = (new(time, text), new(time, text), new(time, settings, text));
        _panel = new TimersPanel([_countdown, _stopwatch, _pomodoro], focus);
        _alarm = NewAlarm(time, ui, Update);
        foreach (var timer in _panel.Timers) timer.Changed += OnUserChange;
    }

    public override object? Panel => _panel;

    public override Glance? Glance => _panel.Timers.FirstOrDefault(timer => timer.IsRunning) is { } timer
        ? new(timer.Icon, timer.Display, Tone.Accent)
        : null;

    protected override void OnStart()
    {
        Restore();
        // The time asleep counts, but only the wall clock knows how long it was.
        WatchChanges(_session, (before, after) =>
        {
            if (after.ResumeCount != before.ResumeCount) Restore();
            else Update();
        });
        WatchChanges(_settings, (_, _) => Refresh());
        Watch(_focus, isOn =>
        {
            _turnedFocusModeOn &= isOn;
            _panel.RefreshFocusMode();
        });
        Listen(handler => _session.ClockChanged += handler, handler => _session.ClockChanged -= handler, Save);
        Listen(handler => _text.Changed += handler, handler => _text.Changed -= handler, Refresh);
    }

    protected override void OnStop()
    {
        Save();
        HoldFocusMode(false);
    }

    private void Restore()
    {
        var state = _store.Load<TimersState>(StateName) ?? new() { CountdownMinutes = _countdown.Minutes };
        _countdown.Restore(state.Countdown, state.CountdownMinutes);
        _stopwatch.Time.Restore(state.Stopwatch);
        _pomodoro.Restore(state.Pomodoro, state.Phase, state.Round);
        Refresh();
    }

    private void Save() => _store.Save(StateName, new TimersState
    {
        Countdown = _countdown.Time.Save(),
        CountdownMinutes = _countdown.Minutes,
        Stopwatch = _stopwatch.Time.Save(),
        Pomodoro = _pomodoro.Time.Save(),
        Phase = _pomodoro.Phase,
        Round = _pomodoro.Round,
    });

    private void OnUserChange()
    {
        Save();
        Update();
        NotifyChanged();
    }

    private void Refresh()
    {
        foreach (var timer in _panel.Timers) timer.Refresh();
        Update();
    }

    /// <summary>Finishes what is over, shows what is running, and decides when to look again.</summary>
    private void Update()
    {
        foreach (var timer in _panel.Timers)
        {
            if (timer is { IsRunning: true, Remaining: { Ticks: 0 } }) Finish(timer);
            if (timer.IsRunning) Context.Pin(KeyOf(timer), timer);
            else Context.Remove(KeyOf(timer));
            timer.Tick();
        }
        HoldFocusMode(_pomodoro is { IsRunning: true, Phase: PomodoroPhase.Focus } && _settings.Current.Productivity.FocusModeWhileWorking);

        // Seconds only matter while someone can see them.
        var running = _panel.Timers.Where(timer => timer.IsRunning).ToArray();
        _alarm.Set(_session.Current.IsActive ? running.Min(timer => (TimeSpan?)timer.UntilNextSecond) : running.Min(timer => timer.Remaining));
    }

    private void Finish(TimerActivity timer)
    {
        var (title, detail) = timer.Finish();
        Context.Show($"{KeyOf(timer)}.Done", new CompactPresentation(timer.Icon, title, detail, Tone: Tone.Accent), IslandPriority.High);
        _notifier.Alert(title, detail);
        timer.Refresh();
        Save();
        NotifyChanged();
    }

    /// <summary>What the user does with focus mode in the meantime is respected, and what they had turned on is never turned off.</summary>
    private void HoldFocusMode(bool isNeeded)
    {
        if (isNeeded == _needsFocusMode) return;
        _needsFocusMode = isNeeded;
        if (isNeeded && !_focus.Value) _focus.Value = _turnedFocusModeOn = true;
        else if (!isNeeded && _turnedFocusModeOn) _focus.Value = _turnedFocusModeOn = false;
    }

    private static string KeyOf(TimerActivity timer) => timer.GetType().Name;
}
