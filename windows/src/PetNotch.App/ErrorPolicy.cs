using Microsoft.Extensions.Logging;
using PetNotch.Core.Threading;

namespace PetNotch.App;

/// <summary>
/// Decides what to do with an error that nobody expected. One is written down and the application goes
/// on. Several in a short time mean that it no longer works, and so does one while it is starting: what
/// remained would be running where nobody can see it.
/// </summary>
public sealed partial class ErrorPolicy(TimeProvider time, ILogger<ErrorPolicy> logger)
{
    public const int Tolerated = 5;
    public static readonly TimeSpan Memory = TimeSpan.FromMinutes(1);

    private readonly Queue<TimeSpan> _recent = [];
    private bool _hasStarted;

    public void MarkStarted() => _hasStarted = true;

    /// <returns>Whether it makes sense to go on.</returns>
    public bool Accept(Exception error)
    {
        LogUnexpected(logger, error);
        var now = time.GetMonotonicNow();
        while (_recent.TryPeek(out var oldest) && now - oldest > Memory) _recent.Dequeue();
        _recent.Enqueue(now);
        return _hasStarted && _recent.Count <= Tolerated;
    }

    /// <summary>For errors that arrive when it is too late to choose.</summary>
    public void Record(Exception error) => LogUnexpected(logger, error);

    [LoggerMessage(LogLevel.Error, "Unexpected error")]
    private static partial void LogUnexpected(ILogger logger, Exception error);
}
