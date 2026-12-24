namespace PetNotch.Core.Animation;

/// <summary>The only place where interface values change over time.</summary>
public interface IAnimationService
{
    /// <summary>
    /// Moves a set of values together. Reusing a <paramref name="key"/> interrupts the animation in
    /// progress and continues from its current position and speed; its callback is then never called.
    /// </summary>
    void Animate(string key, double[] from, double[] to, Motion motion, Action<double[]> apply, Action? completed = null);

    void Cancel(string key);
}

public static class AnimationServiceExtensions
{
    public static void Animate(
        this IAnimationService service, string key, double from, double to, Motion motion,
        Action<double> apply, Action? completed = null) =>
        service.Animate(key, [from], [to], motion, values => apply(values[0]), completed);
}
