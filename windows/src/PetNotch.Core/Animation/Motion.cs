namespace PetNotch.Core.Animation;

/// <summary>How a value travels to its target.</summary>
public abstract record Motion;

/// <summary>Physical movement. Skipped entirely when the user prefers reduced motion.</summary>
/// <param name="Precision">Distance at which the value counts as settled.</param>
public sealed record SpringMotion(double Response, double Damping, double Precision = 0.1) : Motion;

/// <summary>A timed change, meant for opacity. Kept with reduced motion because nothing moves.</summary>
public sealed record FadeMotion(TimeSpan Duration, TimeSpan Delay = default) : Motion
{
    public static double Ease(double progress) => 1 - Math.Pow(1 - Math.Clamp(progress, 0, 1), 3);
}

/// <summary>Every timing used by the interface.</summary>
public static class MotionTokens
{
    public static readonly SpringMotion Expand = new(0.42, 0.80);
    public static readonly SpringMotion Collapse = new(0.34, 0.95);
    public static readonly SpringMotion Morph = new(0.36, 0.78);
    public static readonly SpringMotion Tide = new(0.28, 1.0, 0.001);
    public static readonly SpringMotion Rise = new(0.32, 0.9, 0.01);
    public static readonly FadeMotion FadeIn = new(TimeSpan.FromMilliseconds(200), TimeSpan.FromMilliseconds(50));
    public static readonly FadeMotion FadeOut = new(TimeSpan.FromMilliseconds(110));
}
