using Microsoft.Extensions.Logging;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using PetNotch.Platform.Windows.Interop;
using Windows.Media.Control;

namespace PetNotch.Platform.Windows.Media;

/// <summary>Follows the players that report to the media controls of Windows. Those that do not are invisible to it.</summary>
public sealed partial class MediaService(IUiDispatcher ui, ILogger<MediaService> logger) : StateSource<MediaState>(ui, MediaState.Empty), IMediaService
{
    private static readonly TimeSpan Settle = TimeSpan.FromMilliseconds(120);

    private readonly Lock _gate = new();
    private GlobalSystemMediaTransportControlsSessionManager? _manager;
    private IReadOnlyList<PlayerSession> _players = [];
    private RefreshLoop? _refresh;
    private volatile bool _isListOutdated;

    public Task TogglePlaybackAsync(string sessionId) => SendAsync(sessionId, async session => await session.TryTogglePlayPauseAsync());
    public Task SkipPreviousAsync(string sessionId) => SendAsync(sessionId, async session => await session.TrySkipPreviousAsync());
    public Task SkipNextAsync(string sessionId) => SendAsync(sessionId, async session => await session.TrySkipNextAsync());
    public Task SeekAsync(string sessionId, TimeSpan position) => SendAsync(sessionId, async session =>
    {
        // Not every track starts at zero, but the island shows them as if they did.
        var start = session.GetTimelineProperties()?.StartTime ?? TimeSpan.Zero;
        await session.TryChangePlaybackPositionAsync((start + position).Ticks);
    });

    protected override MediaState Start()
    {
        _refresh = new RefreshLoop(RefreshAsync, Settle, error => LogFailure(logger, error));
        _isListOutdated = true;
        _refresh.Request();
        return MediaState.Empty;
    }

    protected override void Stop()
    {
        _refresh?.Dispose();
        lock (_gate)
        {
            if (_manager is not null)
            {
                _manager.SessionsChanged -= OnSessionsChanged;
                _manager.CurrentSessionChanged -= OnCurrentChanged;
                _manager = null;
            }
            Replace([]);
        }
    }

    private async Task RefreshAsync(CancellationToken stop)
    {
        var manager = await ConnectAsync(stop);
        lock (_gate)
        {
            if (stop.IsCancellationRequested) return;
            if (_isListOutdated)
            {
                // Cleared first, so that a change while reading asks for another reading.
                _isListOutdated = false;
                Replace([.. manager.GetSessions().Select(session => new PlayerSession(session, RequestRefresh, error => LogFailure(logger, error)))]);
            }
        }

        var current = manager.GetCurrentSession()?.SourceAppUserModelId;
        var states = new List<MediaSession>();
        foreach (var player in _players.OrderByDescending(player => player.ApplicationId == current))
        {
            if (await ReadAsync(player, stop) is { } state) states.Add(state);
        }
        // Two windows of the same application share its identifier. The first one is the one that can be controlled.
        Publish(new(states.DistinctBy(state => state.Id).ToEquatableList()));
    }

    /// <summary>One player that fails must not hide the others.</summary>
    private async Task<MediaSession?> ReadAsync(PlayerSession player, CancellationToken stop)
    {
        try
        {
            return await player.ReadAsync(stop);
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            LogFailure(logger, error);
            return null;
        }
    }

    private async Task<GlobalSystemMediaTransportControlsSessionManager> ConnectAsync(CancellationToken stop)
    {
        if (_manager is { } connected) return connected;
        var manager = await GlobalSystemMediaTransportControlsSessionManager.RequestAsync().AsTask(stop);
        lock (_gate)
        {
            stop.ThrowIfCancellationRequested();
            manager.SessionsChanged += OnSessionsChanged;
            manager.CurrentSessionChanged += OnCurrentChanged;
            return _manager = manager;
        }
    }

    private void Replace(IReadOnlyList<PlayerSession> players)
    {
        foreach (var player in _players) player.Dispose();
        _players = players;
    }

    private void OnSessionsChanged(GlobalSystemMediaTransportControlsSessionManager manager, SessionsChangedEventArgs _)
    {
        _isListOutdated = true;
        RequestRefresh();
    }

    private void OnCurrentChanged(GlobalSystemMediaTransportControlsSessionManager manager, CurrentSessionChangedEventArgs _) => RequestRefresh();
    private void RequestRefresh() => _refresh?.Request();

    private async Task SendAsync(string sessionId, Func<GlobalSystemMediaTransportControlsSession, Task> command)
    {
        if (_players.FirstOrDefault(player => player.ApplicationId == sessionId) is not { } player) return;
        try
        {
            await command(player.Session);
        }
        catch (Exception error)
        {
            // The player may close, or refuse what it said it could do.
            LogFailure(logger, error);
        }
    }

    [LoggerMessage(LogLevel.Information, "A media player did not answer")]
    private static partial void LogFailure(ILogger logger, Exception error);
}
