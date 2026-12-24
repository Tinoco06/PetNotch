using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using PetNotch.Core.Island;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Modules.Reminders;
using PetNotch.Modules.Timers;
using PetNotch.UI.Island;
using PetNotch.UI.Theming;

namespace PetNotch.Tests;

[Collection(nameof(WpfHost))]
public sealed class IslandTests(WpfHost host)
{
    /// <summary>What can happen, and some text that it has to show.</summary>
    private static readonly Dictionary<string, (Action<Scene> Happen, string[] Texts)> Events = new()
    {
        ["nothing"] = (_ => { }, ["10:42 AM"]),
        ["the date"] = (scene => scene.Settings.Update(s => s with { Clock = s.Clock with { ShowsDate = true } }), ["Wed, Dec 23"]),
        ["volume"] = (scene => scene.Audio.SetLevel(0.62), ["62%"]),
        ["muted"] = (scene => scene.Audio.SetMuted(true), ["Muted"]),
        ["another output"] = (scene => scene.Audio.Set(new("headset", "Headset of someone with a very long name", 0.3, false)), []),
        ["low battery"] = (scene => scene.Power.Set(new(true, 18, false, false, false, TimeSpan.FromMinutes(25))), ["18%"]),
        ["charging"] = (scene =>
        {
            scene.Power.Set(new(true, 40, false, false, false, null));
            scene.Power.Set(new(true, 40, true, true, false, null));
        }, ["40%"]),
        ["no network"] = (scene => scene.Network.Set(new(NetworkKind.None, null, false)), []),
        ["headphones"] = (scene => scene.Bluetooth.Set([new("b", "Headphones", 80)]), ["Headphones"]),
        ["a song"] = (scene => scene.Media.Set(new([Samples.Song("Clair de lune", "Claude Debussy")])), ["Clair de lune", "Claude Debussy"]),
        ["a long song"] = (scene => scene.Media.Set(new([Samples.Song(new('A', 200), new('B', 200))])), []),
        ["a timer"] = (scene => Start(scene, 0), []),
        ["a stopwatch"] = (scene => Start(scene, 1), []),
        ["a pomodoro"] = (scene => Start(scene, 2), []),
        ["a reminder"] = (scene => scene.Get<ReminderList>().Add("Water the plants", new(2026, 12, 23, 10, 42, 1), Repetition.Once), ["Water the plants"]),
    };

    public static TheoryData<string> Names => [.. Events.Keys];

    [Theory, MemberData(nameof(Names))]
    public void Everything_that_happens_is_readable_and_fits(string name) => host.Run(scene =>
    {
        scene.Network.Set(new(NetworkKind.WiFi, "Home", true));
        scene.Bluetooth.Set([]);
        var (happen, texts) = Events[name];
        happen(scene);
        scene.Wait(1.2);
        Assert.All(texts, text => Assert.Contains(text, scene.Window.Texts()));
        scene.AssertFits();

        scene.Get<IslandStage>().RaiseEvent(new MouseEventArgs(Mouse.PrimaryDevice, 0) { RoutedEvent = UIElement.MouseEnterEvent });
        scene.Wait(0.5);
        Assert.Equal(IslandState.HoverPreview, scene.Island.Snapshot.State);
        scene.AssertFits();

        scene.Preferences.Set(scene.Preferences.Current with { TextScale = 2.25 });
        scene.Wait(0.5);
        scene.AssertFits();
    });

    [Theory]
    [InlineData(RestMode.Clock, PetSize.Large, 1.5)]
    [InlineData(RestMode.Pet, PetSize.Medium, 1)]
    [InlineData(RestMode.Minimized, PetSize.Small, 1)]
    [InlineData(RestMode.Clock, PetSize.Small, 2.25)]
    public void Any_way_to_rest_stays_still(RestMode mode, PetSize size, double textScale) => host.Run(scene =>
    {
        scene.Preferences.Set(scene.Preferences.Current with { TextScale = textScale });
        scene.Settings.Update(s => s with { Appearance = s.Appearance with { RestMode = mode }, Pet = s.Pet with { Size = size } });
        scene.Wait(1);
        scene.AssertFits();
        Assert.False(scene.IsMoving);
    });

    [Fact]
    public void New_content_rises_to_its_place() => host.Run(scene =>
    {
        var layers = scene.Window.Find<ContentControl>().Where(layer => VisualTreeHelper.GetParent(layer) is Canvas).Select(layer => layer.RenderTransform).ToList();
        var hasMoved = false;
        foreach (var place in layers) place.Changed += (_, _) => hasMoved |= !place.Value.IsIdentity;

        scene.Audio.SetLevel(0.62);
        scene.Settle();
        Assert.True(hasMoved);
        Assert.All(layers, place => Assert.True(place.Value.IsIdentity));
    });

    [Fact]
    public void Around_the_island_the_window_is_transparent() => host.Run(scene =>
    {
        scene.Settings.Update(s => s with { Appearance = s.Appearance with { Opacity = 1 } });
        scene.Settle();
        var image = new RenderTargetBitmap(480, 544, 96, 96, PixelFormats.Pbgra32);
        image.Render((Visual)scene.Window.Content);
        byte Alpha(double x, double y)
        {
            var pixel = new byte[4];
            image.CopyPixels(new((int)x, (int)y, 1, 1), pixel, 4, 0);
            return pixel[3];
        }

        var island = scene.Outline.Bounds;
        Assert.Equal(255, Alpha(island.X + island.Width / 2, island.Y + 6));
        Assert.All(
            [(island.X - 3, island.Y + 10), (island.Right + 3, island.Y + 10), (island.X + 1, island.Y + 1), (island.X + 50, island.Bottom + 3), (2.0, 540.0)],
            point => Assert.Equal(0, Alpha(point.Item1, point.Item2)));
    });

    [Fact]
    public void Every_theme_can_be_used_while_it_runs() => host.Run(scene =>
    {
        foreach (var theme in new[] { AppTheme.Light, AppTheme.Dark })
        {
            scene.Settings.Update(s => s with { Appearance = s.Appearance with { Theme = theme } });
            scene.Settle();
            Assert.Equal(theme == AppTheme.Dark, scene.Get<IThemeService>().Palette.IsDark);
        }
    });

    private static void Start(Scene scene, int timer)
    {
        var panel = (TimersPanel)scene.Module<TimersModule>().Panel!;
        if (panel.Timers[timer] is CountdownTimer countdown) countdown.StartPresetCommand.Execute(5);
        else panel.Timers[timer].ToggleCommand.Execute(null);
    }
}
