namespace PetNotch.Core.Animation;

/// <summary>Distance from the target and speed of a damped spring.</summary>
public readonly record struct SpringState(double Offset, double Velocity);

/// <summary>Exact solution of a damped spring, stable for any frame length.</summary>
public static class Spring
{
    /// <param name="response">Seconds an undamped oscillation would take.</param>
    /// <param name="damping">1 settles without overshoot; lower values bounce.</param>
    public static SpringState Step(SpringState state, double response, double damping, double seconds)
    {
        var omega = 2 * Math.PI / response;
        var (offset, velocity) = state;

        if (damping >= 1)
        {
            var drift = velocity + omega * offset;
            var decay = Math.Exp(-omega * seconds);
            return new((offset + drift * seconds) * decay, (velocity - drift * omega * seconds) * decay);
        }

        var damped = omega * Math.Sqrt(1 - damping * damping);
        var amplitude = (velocity + damping * omega * offset) / damped;
        var envelope = Math.Exp(-damping * omega * seconds);
        var (sin, cos) = Math.SinCos(damped * seconds);
        return new(
            envelope * (offset * cos + amplitude * sin),
            envelope * ((amplitude * damped - offset * damping * omega) * cos
                        - (offset * damped + amplitude * damping * omega) * sin));
    }
}
