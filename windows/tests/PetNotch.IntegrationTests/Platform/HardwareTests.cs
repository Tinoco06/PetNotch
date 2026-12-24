using System.Collections.Concurrent;
using Microsoft.Extensions.Logging.Abstractions;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using PetNotch.Platform.Windows.Audio;
using PetNotch.Platform.Windows.Media;
using Windows.Media;
using Windows.Media.Playback;
using Windows.Storage.Streams;
using Windows.Win32;
using Windows.Win32.Media.Audio;
using Windows.Win32.Media.Audio.Endpoints;
using Windows.Win32.System.Com;

namespace PetNotch.Tests;

/// <summary>
/// What cannot be checked without being noticed: they move the volume for an instant, and put a silent
/// player among the media controls of Windows. They only run when they are asked for by their name.
/// </summary>
public sealed class HardwareTests
{
    private static readonly TimeSpan Patience = TimeSpan.FromSeconds(10);

    private readonly ImmediateDispatcher _ui = new();

    [Fact(Explicit = true)]
    public async Task The_volume_is_followed_when_another_program_changes_it()
    {
        using var audio = new AudioService(_ui, NullLogger<AudioService>.Instance);
        using var subscription = audio.Subscribe(_ => { });
        Assert.SkipWhen(audio.Current is null, "There is no audio output");

        var mixer = OpenMixer();
        mixer.GetMasterVolumeLevelScalar(out var before);
        var other = before > 0.5f ? before - 0.02f : before + 0.02f;
        try
        {
            mixer.SetMasterVolumeLevelScalar(other, Guid.Empty);
            await Until(audio, state => state!.Level == Math.Round(other, 2));
        }
        finally
        {
            mixer.SetMasterVolumeLevelScalar(before, Guid.Empty);
        }
        await Until(audio, state => state!.Level == Math.Round(before, 2));
    }

    [Fact(Explicit = true)]
    public async Task A_player_is_shown_and_does_what_it_is_told()
    {
        var title = $"Silence {Guid.NewGuid():N}";
        var cover = PetPackBuilder.Png(64, 64);
        var orders = new BlockingCollection<string>();
        using var player = new MediaPlayer();
        var controls = await ShowAsync(player, title, cover);
        controls.ButtonPressed += (_, e) => orders.Add(e.Button.ToString());
        controls.PlaybackPositionChangeRequested += (_, e) => orders.Add(e.RequestedPlaybackPosition.ToString("c"));

        using var media = new MediaService(_ui, NullLogger<MediaService>.Instance);
        using var subscription = media.Subscribe(_ => { });
        var shown = Find(await Until(media, state => Find(state) is { Timeline: not null, Artwork: not null }))!;
        Assert.Equal(("PetNotch tests", "Nothing", true), (shown.Artist, shown.Album, shown.IsPlaying));
        Assert.Equal(cover, shown.Artwork!.Value.ToArray());
        Assert.Equal((TimeSpan.FromSeconds(30), TimeSpan.FromSeconds(120)), (shown.Timeline!.Position, shown.Timeline.Duration));
        Assert.Equal(MediaControls.Play | MediaControls.Pause | MediaControls.Next | MediaControls.Previous | MediaControls.Seek, shown.Controls);

        async Task AssertObeys(string expected, Task order)
        {
            await order;
            Assert.True(orders.TryTake(out var received, Patience));
            Assert.Equal(expected, received);
        }

        await AssertObeys("Pause", media.TogglePlaybackAsync(shown.Id));
        await AssertObeys("Next", media.SkipNextAsync(shown.Id));
        await AssertObeys("Previous", media.SkipPreviousAsync(shown.Id));
        await AssertObeys("00:01:10", media.SeekAsync(shown.Id, TimeSpan.FromMinutes(1)));

        controls.IsEnabled = false;
        await Until(media, state => Find(state) is null);

        MediaSession? Find(MediaState state) => state.Sessions.FirstOrDefault(session => session.Title == title);
    }

    /// <summary>A track that begins at the second 10, as those of some radio stations do.</summary>
    private static async Task<SystemMediaTransportControls> ShowAsync(MediaPlayer player, string title, byte[] cover)
    {
        player.CommandManager.IsEnabled = false;
        var controls = player.SystemMediaTransportControls;
        controls.IsEnabled = controls.IsPlayEnabled = controls.IsPauseEnabled = controls.IsNextEnabled = controls.IsPreviousEnabled = true;
        var start = TimeSpan.FromSeconds(10);
        controls.UpdateTimelineProperties(new()
        {
            StartTime = start, MinSeekTime = start, Position = TimeSpan.FromSeconds(40),
            MaxSeekTime = TimeSpan.FromSeconds(130), EndTime = TimeSpan.FromSeconds(130),
        });

        var image = new InMemoryRandomAccessStream();
        using (var writer = new DataWriter(image.GetOutputStreamAt(0)))
        {
            writer.WriteBytes(cover);
            await writer.StoreAsync();
        }
        var display = controls.DisplayUpdater;
        display.Type = MediaPlaybackType.Music;
        (display.MusicProperties.Title, display.MusicProperties.Artist, display.MusicProperties.AlbumTitle) = (title, "PetNotch tests", "Nothing");
        display.Thumbnail = RandomAccessStreamReference.CreateFromStream(image);
        display.Update();
        controls.PlaybackStatus = MediaPlaybackStatus.Playing;
        return controls;
    }

    /// <summary>Services speak from threads of Windows.</summary>
    private static async Task<T> Until<T>(IStateSource<T> source, Func<T, bool> condition)
    {
        var found = new TaskCompletionSource<T>(TaskCreationOptions.RunContinuationsAsynchronously);
        using var subscription = source.Watch(state =>
        {
            if (condition(state)) found.TrySetResult(state);
        });
        return await found.Task.WaitAsync(Patience, TestContext.Current.CancellationToken);
    }

    /// <summary>Straight from Windows, as any other program would.</summary>
    private static IAudioEndpointVolume OpenMixer()
    {
        ((IMMDeviceEnumerator)new MMDeviceEnumerator()).GetDefaultAudioEndpoint(EDataFlow.eRender, ERole.eMultimedia, out var device);
        device.Activate(typeof(IAudioEndpointVolume).GUID, CLSCTX.CLSCTX_ALL, null, out var volume);
        return (IAudioEndpointVolume)volume;
    }
}
