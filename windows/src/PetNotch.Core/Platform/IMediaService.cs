using PetNotch.Core.Threading;

namespace PetNotch.Core.Platform;

[Flags]
public enum MediaControls { None = 0, Play = 1, Pause = 2, Previous = 4, Next = 8, Seek = 16 }

/// <param name="Position">Where playback was at <paramref name="PositionTakenAt"/>.</param>
public sealed record MediaTimeline(TimeSpan Position, TimeSpan Duration, DateTimeOffset PositionTakenAt, double Rate)
{
    public TimeSpan PositionAt(DateTimeOffset now, bool isPlaying)
    {
        var elapsed = isPlaying ? (now - PositionTakenAt) * Rate : TimeSpan.Zero;
        return TimeSpan.FromTicks(Math.Clamp((Position + elapsed).Ticks, 0, Duration.Ticks));
    }
}

/// <param name="Artwork">Encoded image, shared between states while the track is the same.</param>
/// <param name="Timeline">Missing for live streams and applications that do not report it.</param>
public sealed record MediaSession(
    string Id, string ApplicationName, string Title, string Artist, string Album,
    ReadOnlyMemory<byte>? Artwork, bool IsPlaying, MediaControls Controls, MediaTimeline? Timeline);

/// <param name="Sessions">The one Windows considers current goes first.</param>
public sealed record MediaState(EquatableList<MediaSession> Sessions)
{
    public static readonly MediaState Empty = new(EquatableList<MediaSession>.Empty);
}

public interface IMediaService : IStateSource<MediaState>
{
    Task TogglePlaybackAsync(string sessionId);
    Task SkipPreviousAsync(string sessionId);
    Task SkipNextAsync(string sessionId);
    Task SeekAsync(string sessionId, TimeSpan position);
}
