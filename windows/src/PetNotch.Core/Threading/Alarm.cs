namespace PetNotch.Core.Threading;

/// <summary>
/// One pending wake-up on the UI thread. Setting it again replaces the previous one, and nothing runs
/// while it is unset: this is what keeps the application asleep when idle.
/// </summary>
public sealed class Alarm : IDisposable
{
    private readonly ITimer _timer;
    private int _generation;

    public Alarm(TimeProvider time, IUiDispatcher ui, Action ring)
    {
        _timer = time.CreateTimer(_ =>
        {
            var generation = Volatile.Read(ref _generation);
            ui.Post(() =>
            {
                // Replaced or canceled while waiting for the UI thread.
                if (generation == _generation) ring();
            });
        }, null, Timeout.InfiniteTimeSpan, Timeout.InfiniteTimeSpan);
    }

    public void Set(TimeSpan? delay)
    {
        Interlocked.Increment(ref _generation);
        var due = delay is { } wait ? TimeSpan.FromMilliseconds(Math.Ceiling(Math.Max(0, wait.TotalMilliseconds))) : Timeout.InfiniteTimeSpan;
        _timer.Change(due, Timeout.InfiniteTimeSpan);
    }

    public void Dispose()
    {
        Interlocked.Increment(ref _generation);
        _timer.Dispose();
    }
}

public static class TimeProviderExtensions
{
    /// <summary>Time that never goes backwards, unaffected by clock or time zone changes.</summary>
    public static TimeSpan GetMonotonicNow(this TimeProvider time) => time.GetElapsedTime(0);

    /// <summary>
    /// What is left until the clock of the wall shows a moment. On the days when that clock changes it is
    /// not the difference between the two.
    /// </summary>
    public static TimeSpan GetTimeUntil(this TimeProvider time, DateTime local)
    {
        var (zone, now) = (time.LocalTimeZone, time.GetUtcNow().UtcDateTime);
        // One hour of the year happens twice.
        TimeSpan[] offsets = zone.IsAmbiguousTime(local) ? zone.GetAmbiguousTimeOffsets(local) : [zone.GetUtcOffset(local)];
        return offsets.Select(offset => local - now - offset).Where(wait => wait > TimeSpan.Zero).DefaultIfEmpty().Min();
    }
}
