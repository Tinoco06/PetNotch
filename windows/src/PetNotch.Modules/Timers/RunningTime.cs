using PetNotch.Core.Threading;

namespace PetNotch.Modules.Timers;

/// <param name="Accumulated">Time counted before the current run.</param>
/// <param name="RunningSince">Start of the current run, or null while paused.</param>
public sealed record RunningTimeState(TimeSpan Accumulated, DateTimeOffset? RunningSince)
{
    public static readonly RunningTimeState Zero = new(TimeSpan.Zero, null);
}

/// <summary>
/// Counts time that passes while it runs. It follows the monotonic clock, so changing the time of
/// the computer does not affect it, and the wall clock across sleep and restarts.
/// </summary>
public sealed class RunningTime(TimeProvider time)
{
    private RunningTimeState _state = RunningTimeState.Zero;
    private TimeSpan _anchor;

    public bool IsRunning => _state.RunningSince is not null;
    public TimeSpan Elapsed => _state.Accumulated + (IsRunning ? time.GetMonotonicNow() - _anchor : TimeSpan.Zero);

    public void Start()
    {
        if (!IsRunning) Set(new(_state.Accumulated, time.GetUtcNow()));
    }

    public void Pause() => Set(new(Elapsed, null));
    public void Reset() => Set(RunningTimeState.Zero);

    /// <summary>The state to save, with its wall clock corrected if the user changed the time.</summary>
    public RunningTimeState Save() => IsRunning ? new(Elapsed, time.GetUtcNow()) : _state;

    /// <summary>Continues a saved state, counting the time that has passed since then.</summary>
    public void Restore(RunningTimeState state)
    {
        var missed = state.RunningSince is { } since ? time.GetUtcNow() - since : TimeSpan.Zero;
        var accumulated = state.Accumulated + (missed > TimeSpan.Zero ? missed : TimeSpan.Zero);
        Set(new(accumulated > TimeSpan.Zero ? accumulated : TimeSpan.Zero, state.RunningSince is null ? null : time.GetUtcNow()));
    }

    private void Set(RunningTimeState state) => (_state, _anchor) = (state, time.GetMonotonicNow());
}
