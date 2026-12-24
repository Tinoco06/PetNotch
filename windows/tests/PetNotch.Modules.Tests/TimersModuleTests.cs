using Microsoft.Extensions.Time.Testing;
using PetNotch.Core.Island;
using PetNotch.Core.Modules;
using PetNotch.Modules.Timers;

namespace PetNotch.Tests;

public sealed class TimersModuleTests
{
    private readonly FakeTimeProvider _time = new(new DateTimeOffset(2026, 5, 4, 10, 0, 0, TimeSpan.Zero));
    private readonly ShiftedClock _clock;
    private readonly FakeSettings _settings = new();
    private readonly FakeSession _session = new();
    private readonly MemoryStore _store = new();
    private readonly RecordingNotifier _notifier = new();
    private readonly FocusMode _focus = new(new ImmediateDispatcher());

    public TimersModuleTests() => _clock = new(_time);

    private sealed record Running(TimersModule Module, RecordingContext Context)
    {
        public TimersPanel Panel => Assert.IsType<TimersPanel>(Module.Panel);
        public CountdownTimer Countdown => Assert.IsType<CountdownTimer>(Panel.Timers[0]);
        public StopwatchTimer Stopwatch => Assert.IsType<StopwatchTimer>(Panel.Timers[1]);
        public PomodoroTimer Pomodoro => Assert.IsType<PomodoroTimer>(Panel.Timers[2]);
    }

    private Running Start()
    {
        var module = new TimersModule(_clock, new ImmediateDispatcher(), _settings, _session, _store, _notifier, _focus, new KeyText());
        return new(module, module.Run());
    }

    private void Pass(int minutes, int seconds = 0) => _time.Advance(new TimeSpan(0, minutes, seconds));

    [Fact]
    public void Countdown_runs_shows_itself_and_ends_on_time()
    {
        var timers = Start();
        timers.Countdown.StartPresetCommand.Execute(5);
        Assert.Same(timers.Countdown, Assert.Single(timers.Context.Pinned).Value);

        Pass(1, 1);
        Assert.Equal(("3:59", 61.0 / 300), (timers.Countdown.Display, timers.Countdown.Progress));
        Assert.Equal("3:59", timers.Module.Glance!.Text);

        Pass(3, 58);
        Assert.Equal("0:01", timers.Countdown.Display);
        Assert.Empty(_notifier.Alerts);
        Pass(0, 1);
        Assert.Equal("Timer.CountdownDone|Timer.Minutes", Assert.Single(_notifier.Alerts));
        Assert.Equal(IslandPriority.High, Assert.Single(timers.Context.Shown).Priority);
        Assert.Empty(timers.Context.Pinned);
        Assert.Equal((false, "5:00"), (timers.Countdown.IsRunning, timers.Countdown.Display));
    }

    [Fact]
    public void Two_that_end_together_are_both_announced()
    {
        var timers = Start();
        timers.Countdown.StartPresetCommand.Execute(25);
        timers.Pomodoro.ToggleCommand.Execute(null);
        Pass(25);
        Assert.Equal(2, timers.Context.Shown.DistinctBy(shown => shown.Key).Count());
    }

    [Fact]
    public void Pausing_keeps_the_time_and_resetting_forgets_it()
    {
        var timers = Start();
        timers.Stopwatch.ToggleCommand.Execute(null);
        Pass(0, 10);
        timers.Stopwatch.ToggleCommand.Execute(null);
        Pass(5);
        Assert.Equal(("0:10", "Timer.Resume"), (timers.Stopwatch.Display, timers.Stopwatch.ToggleText));
        timers.Stopwatch.ToggleCommand.Execute(null);
        Pass(60);
        Assert.Equal("1:00:10", timers.Stopwatch.Display);
        timers.Stopwatch.ResetCommand.Execute(null);
        Assert.Equal(("0:00", false), (timers.Stopwatch.Display, timers.Stopwatch.ResetCommand.CanExecute(null)));
    }

    [Fact]
    public void Countdown_length_can_change_while_it_runs()
    {
        var timers = Start();
        timers.Countdown.StartPresetCommand.Execute(1);
        Pass(0, 30);
        timers.Countdown.AddMinuteCommand.Execute(null);
        Assert.Equal("1:30", timers.Countdown.Display);
        Pass(0, 45);
        timers.Countdown.RemoveMinuteCommand.Execute(null);
        Assert.Equal("0:45", timers.Countdown.Display);
    }

    [Fact]
    public void Timers_survive_a_restart_and_the_time_in_between_counts()
    {
        var before = Start();
        before.Countdown.StartPresetCommand.Execute(10);
        before.Stopwatch.ToggleCommand.Execute(null);
        Pass(2);
        before.Module.Dispose();

        Pass(3);
        var after = Start();
        Assert.Equal(("5:00", "5:00"), (after.Countdown.Display, after.Stopwatch.Display));
        Assert.Equal(2, after.Context.Pinned.Count);
    }

    [Fact]
    public void Countdown_that_ended_while_closed_is_announced_at_start()
    {
        var before = Start();
        before.Countdown.StartPresetCommand.Execute(1);
        before.Module.Dispose();
        Pass(30);
        Assert.False(Start().Countdown.IsRunning);
        Assert.Single(_notifier.Alerts);
    }

    [Fact]
    public void Changing_the_clock_does_not_affect_running_timers()
    {
        var timers = Start();
        timers.Countdown.StartPresetCommand.Execute(10);
        Pass(1);
        _clock.Shift = TimeSpan.FromHours(3);
        _session.ChangeClock();
        Assert.Equal("9:00", timers.Countdown.Display);

        // Not after sleeping either, which goes back to the saved wall clock.
        _session.Set(new(true, 1));
        Assert.Equal("9:00", timers.Countdown.Display);
    }

    [Fact]
    public void Time_asleep_counts()
    {
        var timers = Start();
        timers.Stopwatch.ToggleCommand.Execute(null);
        _session.Set(new(false, 0));
        // The monotonic clock may not advance during sleep; the wall clock does.
        _clock.Shift = TimeSpan.FromMinutes(20);
        _session.Set(new(true, 1));
        Assert.Equal("20:00", timers.Stopwatch.Display);
    }

    [Fact]
    public void Nothing_ticks_while_locked_but_the_end_is_not_missed()
    {
        var timers = Start();
        timers.Countdown.StartPresetCommand.Execute(5);
        _session.Set(new(false, 0));
        var updates = 0;
        timers.Countdown.PropertyChanged += (_, _) => updates++;
        Pass(4, 59);
        Assert.Equal(0, updates);
        Pass(0, 1);
        Assert.Single(_notifier.Alerts);
    }

    [Fact]
    public void Pomodoro_alternates_work_and_breaks()
    {
        _settings.Update(settings => settings with
        {
            Productivity = settings.Productivity with { RoundsBeforeLongBreak = 2, StartsNextPhaseAutomatically = true },
        });
        var timers = Start();
        timers.Pomodoro.ToggleCommand.Execute(null);

        var phases = new List<(PomodoroPhase, int)>();
        foreach (var minutes in new[] { 25, 5, 25, 15 })
        {
            phases.Add((timers.Pomodoro.Phase, timers.Pomodoro.Round));
            Pass(minutes);
        }
        phases.Add((timers.Pomodoro.Phase, timers.Pomodoro.Round));
        Assert.Equal(
            [(PomodoroPhase.Focus, 1), (PomodoroPhase.ShortBreak, 1), (PomodoroPhase.Focus, 2), (PomodoroPhase.LongBreak, 2), (PomodoroPhase.Focus, 1)],
            phases);
        Assert.Equal("Pomodoro.FocusDone|Pomodoro.Next", _notifier.Alerts[0]);
    }

    [Fact]
    public void Pomodoro_waits_for_the_user_between_phases_by_default()
    {
        var timers = Start();
        timers.Pomodoro.ToggleCommand.Execute(null);
        Pass(25);
        Assert.Equal((PomodoroPhase.ShortBreak, false, "5:00"), (timers.Pomodoro.Phase, timers.Pomodoro.IsRunning, timers.Pomodoro.Display));
        Assert.Equal(IconKind.Break, timers.Pomodoro.Icon);
        timers.Pomodoro.SkipCommand.Execute(null);
        Assert.Equal((PomodoroPhase.Focus, 2, IconKind.Focus), (timers.Pomodoro.Phase, timers.Pomodoro.Round, timers.Pomodoro.Icon));
        timers.Pomodoro.ToggleCommand.Execute(null);
        timers.Pomodoro.ResetCommand.Execute(null);
        Assert.Equal((PomodoroPhase.Focus, 1, false), (timers.Pomodoro.Phase, timers.Pomodoro.Round, timers.Pomodoro.IsRunning));
    }

    [Fact]
    public void Working_turns_focus_mode_on_and_resting_turns_it_off()
    {
        var timers = Start();
        timers.Pomodoro.ToggleCommand.Execute(null);
        Assert.True(_focus.Value);
        Assert.True(timers.Panel.IsFocusModeOn);
        Pass(25);
        Assert.False(_focus.Value);
    }

    [Fact]
    public void Focus_mode_chosen_by_the_user_is_respected()
    {
        _focus.Value = true;
        var timers = Start();
        timers.Pomodoro.ToggleCommand.Execute(null);
        timers.Pomodoro.ToggleCommand.Execute(null);
        Assert.True(_focus.Value);

        timers.Panel.IsFocusModeOn = false;
        _settings.Update(settings => settings with { Productivity = settings.Productivity with { FocusModeWhileWorking = false } });
        timers.Pomodoro.ToggleCommand.Execute(null);
        Assert.False(_focus.Value);
    }

    [Fact]
    public void Focus_mode_changed_by_the_user_during_the_work_is_left_alone()
    {
        Start().Pomodoro.ToggleCommand.Execute(null);
        _focus.Value = false;
        Pass(1);
        Assert.False(_focus.Value);
        _focus.Value = true;
        Pass(24);
        Assert.True(_focus.Value);
    }

    [Fact]
    public void Damaged_state_is_brought_back_to_a_usable_range()
    {
        _store.Save("timers", new TimersState { CountdownMinutes = -4, Countdown = new(TimeSpan.FromHours(-1), null), Phase = (PomodoroPhase)9, Round = 70 });
        var timers = Start();
        Assert.Equal(("1:00", PomodoroPhase.Focus, 4), (timers.Countdown.Display, timers.Pomodoro.Phase, timers.Pomodoro.Round));
    }
}
