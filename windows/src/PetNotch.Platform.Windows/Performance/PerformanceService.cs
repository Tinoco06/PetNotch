using Microsoft.Extensions.Logging;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;

namespace PetNotch.Platform.Windows.Performance;

public sealed partial class PerformanceService(IUiDispatcher ui, ILogger<PerformanceService> logger)
    : StateSource<PerformanceSample?>(ui, null), IPerformanceService
{
    /// <summary>The first sample needs some time to compare with, but not to keep the user waiting.</summary>
    private static readonly TimeSpan FirstInterval = TimeSpan.FromMilliseconds(300), Interval = TimeSpan.FromSeconds(1);

    private CancellationTokenSource? _stop;

    protected override PerformanceSample? Start()
    {
        _stop = new CancellationTokenSource();
        var stop = _stop.Token;
        Task.Run(() => MeasureAsync(stop), stop);
        return null;
    }

    protected override void Stop()
    {
        _stop?.Cancel();
        _stop?.Dispose();
    }

    private async Task MeasureAsync(CancellationToken stop)
    {
        try
        {
            using var counters = new SystemCounters();
            await Task.Delay(FirstInterval, stop);
            using var timer = new PeriodicTimer(Interval);
            do Publish(counters.Sample());
            while (await timer.WaitForNextTickAsync(stop));
        }
        catch (OperationCanceledException)
        {
            // Nobody is looking any more.
        }
        catch (Exception error)
        {
            LogFailure(logger, error);
        }
    }

    [LoggerMessage(LogLevel.Error, "Performance cannot be measured")]
    private static partial void LogFailure(ILogger logger, Exception error);
}
