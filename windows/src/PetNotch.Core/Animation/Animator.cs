namespace PetNotch.Core.Animation;

/// <summary>Advances every running animation. Whoever owns the frame clock calls <see cref="Step"/>.</summary>
public sealed class Animator : IAnimationService
{
    /// <summary>A stalled frame advances at most this much, so motion never jumps to its end.</summary>
    private const double LongestFrame = 1.0 / 15;

    private readonly Dictionary<string, Track> _tracks = [];

    /// <summary>Raised when the first animation starts, to wake the frame clock.</summary>
    public event Action? Started;

    public double Speed { get; set; } = 1;
    public bool ReducedMotion { get; set; }
    public bool IsActive => _tracks.Count > 0;

    public void Animate(
        string key, double[] from, double[] to, Motion motion, Action<double[]> apply, Action? completed = null)
    {
        ArgumentOutOfRangeException.ThrowIfNotEqual(to.Length, from.Length);

        var interrupted = _tracks.GetValueOrDefault(key);
        var start = interrupted?.Values ?? from;
        if (motion is SpringMotion && ReducedMotion || start.AsSpan().SequenceEqual(to) && interrupted is null)
        {
            _tracks.Remove(key);
            apply([.. to]);
            completed?.Invoke();
            return;
        }

        var wasIdle = !IsActive;
        _tracks[key] = new Track([.. start], [.. to], interrupted?.Velocities ?? new double[to.Length], motion, apply, completed);
        if (wasIdle) Started?.Invoke();
    }

    public void Cancel(string key) => _tracks.Remove(key);

    public void Step(TimeSpan elapsed)
    {
        var seconds = Math.Min(elapsed.TotalSeconds, LongestFrame) * Speed;
        // Callbacks may start or cancel animations, so this frame works on a copy.
        foreach (var (key, track) in _tracks.ToArray())
        {
            if (_tracks.GetValueOrDefault(key) != track) continue;
            var finished = track.Advance(seconds);
            if (finished) _tracks.Remove(key);
            track.Apply([.. track.Values]);
            if (finished) track.Completed?.Invoke();
        }
    }

    private sealed class Track(
        double[] values, double[] target, double[] velocities, Motion motion, Action<double[]> apply, Action? completed)
    {
        private readonly double[] _start = [.. values];
        private double _elapsed;

        public double[] Values { get; } = values;
        public double[] Velocities { get; } = velocities;
        public Action<double[]> Apply { get; } = apply;
        public Action? Completed { get; } = completed;

        /// <returns>Whether the target has been reached.</returns>
        public bool Advance(double seconds)
        {
            _elapsed += seconds;
            var finished = motion switch
            {
                SpringMotion spring => AdvanceSpring(spring, seconds),
                FadeMotion fade => AdvanceFade(fade),
                _ => true,
            };
            if (finished) target.CopyTo(Values, 0);
            return finished;
        }

        private bool AdvanceSpring(SpringMotion spring, double seconds)
        {
            var settled = true;
            for (var i = 0; i < Values.Length; i++)
            {
                var next = Spring.Step(new(Values[i] - target[i], Velocities[i]), spring.Response, spring.Damping, seconds);
                Values[i] = target[i] + next.Offset;
                Velocities[i] = next.Velocity;
                settled &= Math.Abs(next.Offset) < spring.Precision && Math.Abs(next.Velocity) < spring.Precision * 10;
            }
            return settled;
        }

        private bool AdvanceFade(FadeMotion fade)
        {
            var progress = (_elapsed - fade.Delay.TotalSeconds) / fade.Duration.TotalSeconds;
            for (var i = 0; i < Values.Length; i++)
                Values[i] = double.Lerp(_start[i], target[i], FadeMotion.Ease(progress));
            return progress >= 1;
        }
    }
}
