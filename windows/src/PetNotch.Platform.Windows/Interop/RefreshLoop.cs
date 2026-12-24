using System.Threading.Channels;

namespace PetNotch.Platform.Windows.Interop;

/// <summary>
/// Reads something slow in the background, one time after another. Windows reports changes in bursts:
/// all the requests made while it waits or reads become a single extra read.
/// </summary>
internal sealed class RefreshLoop : IDisposable
{
    private readonly Channel<bool> _requests = Channel.CreateBounded<bool>(new BoundedChannelOptions(1) { FullMode = BoundedChannelFullMode.DropWrite });
    private readonly CancellationTokenSource _stop = new();

    /// <param name="settle">How long to wait for the burst to end.</param>
    public RefreshLoop(Func<CancellationToken, Task> refresh, TimeSpan settle, Action<Exception> failed)
    {
        var stop = _stop.Token;
        Task.Run(async () =>
        {
            await foreach (var _ in _requests.Reader.ReadAllAsync(stop))
            {
                await Task.Delay(settle, stop);
                try
                {
                    await refresh(stop);
                }
                catch (Exception error) when (error is not OperationCanceledException)
                {
                    failed(error);
                }
            }
        }, stop);
    }

    public void Request() => _requests.Writer.TryWrite(true);

    public void Dispose()
    {
        _stop.Cancel();
        _stop.Dispose();
    }
}
