using Microsoft.Extensions.Time.Testing;
using PetNotch.Core.Platform;
using PetNotch.Modules.Media;

namespace PetNotch.Tests;

public sealed class MediaModuleTests : IDisposable
{
    private const MediaControls All = MediaControls.Play | MediaControls.Pause | MediaControls.Previous | MediaControls.Next | MediaControls.Seek;

    private readonly FakeTimeProvider _time = new(new DateTimeOffset(2026, 5, 4, 10, 0, 0, TimeSpan.Zero));
    private readonly FakeMedia _media = new();
    private readonly MediaModule _module;
    private readonly RecordingContext _context;

    public MediaModuleTests()
    {
        _module = new MediaModule(_media, _time, new ImmediateDispatcher());
        _context = _module.Run();
    }

    public void Dispose() => _module.Dispose();

    private MediaPanel Panel => Assert.IsType<MediaPanel>(_module.Panel);

    private MediaSession Song(string id = "a", bool isPlaying = true, MediaControls controls = All) => new(
        id, "Player " + id, "Title " + id, "Artist", "Album", null, isPlaying, controls,
        new(TimeSpan.FromSeconds(30), TimeSpan.FromSeconds(120), _time.GetUtcNow(), 1));

    [Fact]
    public void Playback_stays_in_the_island_until_it_pauses()
    {
        Assert.Null(_module.Panel);
        _media.Set(new([Song()]));
        Assert.Same(Panel, Assert.Single(_context.Pinned).Value);
        _media.Set(new([Song(isPlaying: false)]));
        Assert.Empty(_context.Pinned);
        Assert.Equal("Title a", Panel.Title);
    }

    [Fact]
    public void Position_moves_on_its_own_and_only_as_often_as_it_is_seen()
    {
        _media.Set(new([Song()]));
        var updates = 0;
        Panel.PropertyChanged += (_, change) => updates += change.PropertyName == nameof(MediaPanel.Position) ? 1 : 0;

        for (var second = 0; second < 10; second++) _time.Advance(TimeSpan.FromSeconds(1));
        Assert.Equal((2, 40, "0:40", "2:00"), (updates, Panel.Position, Panel.PositionText, Panel.DurationText));

        _module.SetPanelVisible(true);
        updates = 0;
        for (var second = 0; second < 10; second++) _time.Advance(TimeSpan.FromSeconds(1));
        Assert.Equal(10, updates);
        Assert.Equal(50.0 / 120, Panel.Progress);
    }

    [Fact]
    public void Nothing_wakes_up_while_paused()
    {
        _media.Set(new([Song(isPlaying: false)]));
        _module.SetPanelVisible(true);
        var updates = 0;
        Panel.PropertyChanged += (_, _) => updates++;
        _time.Advance(TimeSpan.FromMinutes(1));
        Assert.Equal((0, 30), (updates, Panel.Position));
    }

    [Fact]
    public async Task Controls_follow_what_the_application_supports()
    {
        _media.Set(new([Song(controls: MediaControls.Pause)]));
        Assert.True(Panel.TogglePlaybackCommand.CanExecute(null));
        Assert.False(Panel.SkipNextCommand.CanExecute(null));
        Assert.False(Panel.CanSeek);
        Panel.Position = 90;

        _media.Set(new([Song()]));
        await Panel.TogglePlaybackCommand.ExecuteAsync(null);
        await Panel.SkipNextCommand.ExecuteAsync(null);
        await Panel.SkipPreviousCommand.ExecuteAsync(null);
        Panel.Position = 90;
        Assert.Equal(["toggle a", "next a", "previous a", "seek a 90"], _media.Calls);
        Assert.Equal(90, Panel.Position);
    }

    [Fact]
    public void The_user_can_choose_among_players()
    {
        _media.Set(new([Song()]));
        Assert.False(Panel.HasOtherSessions);
        _media.Set(new([Song(), Song("b", isPlaying: false)]));
        Panel.SwitchSessionCommand.Execute(null);
        Assert.Equal("Album · Player b", Panel.Source);
        Assert.Empty(_context.Pinned);

        // The chosen one is gone, so it goes back to the one Windows prefers.
        _media.Set(new([Song()]));
        Assert.Equal("Album · Player a", Panel.Source);
    }

    [Fact]
    public void Without_an_album_only_the_player_is_named()
    {
        _media.Set(new([Song() with { Album = "" }]));
        Assert.Equal("Player a", Panel.Source);
    }

    [Fact]
    public void Live_streams_have_no_progress()
    {
        _media.Set(new([Song() with { Timeline = null }]));
        Assert.False(Panel.HasTimeline);
        Assert.Null(Panel.Progress);
        Assert.Equal((0, 0), (Panel.Position, Panel.Duration));
    }

    [Fact]
    public void Stopping_forgets_the_session()
    {
        _media.Set(new([Song()]));
        _module.Stop();
        Assert.Null(_module.Panel);
        Assert.Equal(1, _media.Stops);
    }
}
