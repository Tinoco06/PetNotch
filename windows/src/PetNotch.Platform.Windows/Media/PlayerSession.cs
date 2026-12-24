using PetNotch.Core.Platform;
using PetNotch.Platform.Windows.Shell;
using Windows.Media.Control;
using Windows.Storage.Streams;

namespace PetNotch.Platform.Windows.Media;

/// <summary>One player. Its track and artwork are read again only when they change.</summary>
internal sealed class PlayerSession : IDisposable
{
    private const uint MaximumArtwork = 4 * 1024 * 1024;

    private readonly Action _changed;
    private readonly Action<Exception> _failed;
    private readonly string _applicationName;
    private Track? _track;
    private volatile bool _isTrackOutdated = true;

    public PlayerSession(GlobalSystemMediaTransportControlsSession session, Action changed, Action<Exception> failed)
    {
        (Session, _changed, _failed, ApplicationId) = (session, changed, failed, session.SourceAppUserModelId);
        _applicationName = ApplicationNames.Find(ApplicationId);
        session.MediaPropertiesChanged += OnTrackChanged;
        session.PlaybackInfoChanged += OnPlaybackChanged;
        session.TimelinePropertiesChanged += OnTimelineChanged;
    }

    public GlobalSystemMediaTransportControlsSession Session { get; }
    public string ApplicationId { get; }

    /// <returns>Null when there is nothing worth showing.</returns>
    public async Task<MediaSession?> ReadAsync(CancellationToken stop)
    {
        if (_isTrackOutdated) await RefreshTrackAsync(stop);
        if (_track is not { } track || track is { Title: "", Artist: "" } || Session.GetPlaybackInfo() is not { } playback) return null;

        var isPlaying = playback.PlaybackStatus == GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing;
        return new(
            ApplicationId, _applicationName, track.Title, track.Artist, track.Album, track.Artwork, isPlaying,
            ControlsOf(playback.Controls), ReadTimeline(playback.PlaybackRate ?? 1));
    }

    public void Dispose()
    {
        Session.MediaPropertiesChanged -= OnTrackChanged;
        Session.PlaybackInfoChanged -= OnPlaybackChanged;
        Session.TimelinePropertiesChanged -= OnTimelineChanged;
    }

    private static MediaControls ControlsOf(GlobalSystemMediaTransportControlsSessionPlaybackControls controls) =>
        (controls.IsPlayEnabled || controls.IsPlayPauseToggleEnabled ? MediaControls.Play : 0)
        | (controls.IsPauseEnabled || controls.IsPlayPauseToggleEnabled ? MediaControls.Pause : 0)
        | (controls.IsPreviousEnabled ? MediaControls.Previous : 0)
        | (controls.IsNextEnabled ? MediaControls.Next : 0)
        | (controls.IsPlaybackPositionEnabled ? MediaControls.Seek : 0);

    private MediaTimeline? ReadTimeline(double rate)
    {
        var timeline = Session.GetTimelineProperties();
        return timeline is not null && timeline.EndTime > timeline.StartTime
            ? new(timeline.Position - timeline.StartTime, timeline.EndTime - timeline.StartTime, timeline.LastUpdatedTime, rate)
            : null;
    }

    private async Task RefreshTrackAsync(CancellationToken stop)
    {
        _isTrackOutdated = false;
        try
        {
            _track = await ReadTrackAsync(stop);
        }
        catch
        {
            _isTrackOutdated = true;
            throw;
        }
    }

    private async Task<Track> ReadTrackAsync(CancellationToken stop)
    {
        var properties = await Session.TryGetMediaPropertiesAsync().AsTask(stop);
        return new(properties.Title ?? "", properties.Artist ?? "", properties.AlbumTitle ?? "", await ReadArtworkAsync(properties.Thumbnail, stop));
    }

    /// <returns>Null without a cover. If it cannot be read, the rest of the track is still worth showing.</returns>
    private async Task<ReadOnlyMemory<byte>?> ReadArtworkAsync(IRandomAccessStreamReference? thumbnail, CancellationToken stop)
    {
        if (thumbnail is null) return null;
        try
        {
            using var stream = await thumbnail.OpenReadAsync().AsTask(stop);
            if (stream.Size is 0 or > MaximumArtwork) return null;
            using var reader = new DataReader(stream);
            var image = new byte[await reader.LoadAsync((uint)stream.Size).AsTask(stop)];
            reader.ReadBytes(image);
            return image;
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            _failed(error);
            return null;
        }
    }

    private void OnTrackChanged(GlobalSystemMediaTransportControlsSession session, MediaPropertiesChangedEventArgs _)
    {
        _isTrackOutdated = true;
        _changed();
    }

    private void OnPlaybackChanged(GlobalSystemMediaTransportControlsSession session, PlaybackInfoChangedEventArgs _) => _changed();
    private void OnTimelineChanged(GlobalSystemMediaTransportControlsSession session, TimelinePropertiesChangedEventArgs _) => _changed();

    private sealed record Track(string Title, string Artist, string Album, ReadOnlyMemory<byte>? Artwork);
}
