namespace PetNotch.Core.Animation;

/// <summary>
/// Chooses which frames to use when there are more than wanted. They do not come at a regular pace, so it
/// takes the one nearest to its time. Waiting for the first that is late would leave gaps twice as long.
/// </summary>
public sealed class FramePacer
{
    /// <summary>How much the last frame changes the idea of when the next one will come.</summary>
    private const double Smoothing = 0.2;

    private TimeSpan? _previous, _used;
    private TimeSpan _usualGap;

    /// <summary>The wanted time between frames.</summary>
    public TimeSpan Interval { get; set; }

    /// <summary>The next frame is the first of a movement.</summary>
    public void Restart() => (_previous, _used, _usualGap) = (null, null, default);

    /// <returns>The time since the last frame that was used, or null when this one must be skipped.</returns>
    public TimeSpan? Take(TimeSpan now)
    {
        var gap = now - (_previous ?? now);
        _usualGap += Smoothing * ((gap < Interval ? gap : Interval) - _usualGap);
        _previous = now;
        if (now - _used < Interval - _usualGap / 2) return null;
        var elapsed = now - (_used ?? now);
        _used = now;
        return elapsed;
    }
}
