using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;

namespace PetNotch.Modules.Media;

/// <summary>What is playing, both for the compact island and for the panel.</summary>
public sealed partial class MediaPanel(IMediaService media, TimeProvider time) : ObservableObject, IHasProgress
{
    private MediaState _state = MediaState.Empty;
    private MediaSession? _session;
    private string? _chosenId;

    internal event Action? SessionChosen;

    public bool HasSession => _session is not null;
    public string Title => _session?.Title ?? "";
    public string Artist => _session?.Artist ?? "";

    /// <summary>The album, if it has one, and the application that plays it.</summary>
    public string Source => _session is { } session ? string.Join(" · ", new[] { session.Album, session.ApplicationName }.Where(name => name.Length > 0)) : "";
    public ReadOnlyMemory<byte>? Artwork => _session?.Artwork;
    public bool IsPlaying => _session?.IsPlaying ?? false;
    public IconKind ToggleIcon => IsPlaying ? IconKind.Pause : IconKind.Play;
    public bool CanSeek => HasTimeline && Allows(MediaControls.Seek);

    /// <summary>Live streams have no timeline.</summary>
    public bool HasTimeline => _session?.Timeline is { Duration.Ticks: > 0 };
    public double Duration => _session?.Timeline?.Duration.TotalSeconds ?? 0;
    public string PositionText => TextFormats.Clock(CurrentPosition);
    public string DurationText => TextFormats.Clock(_session?.Timeline?.Duration ?? TimeSpan.Zero);
    public double? Progress => HasTimeline ? CurrentPosition / _session!.Timeline!.Duration : null;

    /// <summary>Seconds. Setting it moves playback there.</summary>
    public double Position
    {
        get => CurrentPosition.TotalSeconds;
        set
        {
            if (!CanSeek || Math.Abs(value - Position) < 1) return;
            var target = TimeSpan.FromSeconds(value);
            _session = _session! with { Timeline = _session.Timeline! with { Position = target, PositionTakenAt = time.GetUtcNow() } };
            UpdatePosition();
            _ = media.SeekAsync(_session.Id, target);
        }
    }

    public bool HasOtherSessions => _state.Sessions.Count > 1;

    internal void Update(MediaState state)
    {
        _state = state;
        _session = state.Sessions.FirstOrDefault(session => session.Id == _chosenId) ?? (state.Sessions is [var current, ..] ? current : null);
        OnPropertyChanged(string.Empty);
        TogglePlaybackCommand.NotifyCanExecuteChanged();
        SkipPreviousCommand.NotifyCanExecuteChanged();
        SkipNextCommand.NotifyCanExecuteChanged();
    }

    internal void UpdatePosition()
    {
        OnPropertyChanged(nameof(Position));
        OnPropertyChanged(nameof(PositionText));
        OnPropertyChanged(nameof(Progress));
    }

    private TimeSpan CurrentPosition => _session?.Timeline?.PositionAt(time.GetUtcNow(), IsPlaying) ?? TimeSpan.Zero;

    private bool Allows(MediaControls control) => _session?.Controls.HasFlag(control) ?? false;
    private bool CanTogglePlayback() => Allows(IsPlaying ? MediaControls.Pause : MediaControls.Play);
    private bool CanSkipPrevious() => Allows(MediaControls.Previous);
    private bool CanSkipNext() => Allows(MediaControls.Next);

    /// <summary>Goes to the next of the applications that can play something.</summary>
    [RelayCommand]
    private void SwitchSession()
    {
        var sessions = _state.Sessions.ToList();
        if (sessions.Count == 0) return;
        _chosenId = sessions[(sessions.FindIndex(session => session.Id == _session?.Id) + 1) % sessions.Count].Id;
        SessionChosen?.Invoke();
    }

    [RelayCommand(CanExecute = nameof(CanTogglePlayback))]
    private Task TogglePlaybackAsync() => media.TogglePlaybackAsync(_session!.Id);

    [RelayCommand(CanExecute = nameof(CanSkipPrevious))]
    private Task SkipPreviousAsync() => media.SkipPreviousAsync(_session!.Id);

    [RelayCommand(CanExecute = nameof(CanSkipNext))]
    private Task SkipNextAsync() => media.SkipNextAsync(_session!.Id);
}
