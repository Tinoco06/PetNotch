using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using PetNotch.Core.Animation;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Modules.Timers;
using PetNotch.UI.Animation;
using PetNotch.UI.Controls;
using PetNotch.UI.Settings;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.Tests;

/// <summary>The controls of our own, used with a mouse and a keyboard that are not there.</summary>
[Collection(nameof(WpfHost))]
public sealed class ControlTests(WpfHost host)
{
    [Fact]
    public void The_song_jumps_only_when_the_slider_is_released() => host.Run(scene =>
    {
        scene.Fill();
        scene.Island.Open();
        scene.Settle();
        var slider = scene.Window.Find<SeekSlider>().Single();
        var thumb = slider.Find<Thumb>().Single();

        thumb.RaiseEvent(new DragStartedEventArgs(0, 0));
        slider.Value = 150;
        scene.Wait(2);
        Assert.Equal(150, slider.Value);
        Assert.Empty(scene.Media.Calls);

        thumb.RaiseEvent(new DragCompletedEventArgs(40, 0, canceled: false));
        Assert.Equal(["seek player 150"], scene.Media.Calls);
    });

    [Fact]
    public void An_option_is_chosen_with_a_click_even_without_the_focus() => host.Run(scene =>
    {
        scene.Island.Open();
        scene.Panel.SelectedTab = scene.Panel.Tabs.Single(tab => tab.Page == PanelPage.Focus);
        scene.Settle();
        var timers = (TimersPanel)scene.Module<TimersModule>().Panel!;
        var option = scene.Window.Find<ListBoxItem>().Single(item => item.DataContext == timers.Timers[^1]);
        Assert.NotEqual(timers.Timers[^1], timers.Selected);
        option.RaiseEvent(new MouseButtonEventArgs(Mouse.PrimaryDevice, 0, MouseButton.Left) { RoutedEvent = UIElement.MouseLeftButtonDownEvent });
        Assert.Equal(timers.Timers[^1], timers.Selected);
    });

    [Fact]
    public void A_shortcut_is_listened_to_until_the_user_goes_elsewhere() => host.Run(scene =>
    {
        scene.OpenSettings("General");
        var button = scene.SettingsWindow!.Find<ShortcutButton>().First();
        var row = (ShortcutRow)button.DataContext;
        button.Press(Key.Tab, UIElement.PreviewKeyDownEvent);
        Assert.Null(row.Problem);

        row.RecordCommand.Execute(null);
        button.Press(Key.Tab, UIElement.PreviewKeyDownEvent);
        Assert.Equal((false, true), (row.IsRecording, row.Problem is not null));

        row.RecordCommand.Execute(null);
        button.RaiseEvent(new KeyboardFocusChangedEventArgs(Keyboard.PrimaryDevice, 0, button, null) { RoutedEvent = UIElement.LostKeyboardFocusEvent });
        Assert.False(row.IsRecording);
    });

    [Fact]
    public void Animations_advance_with_the_frames_of_the_monitor() => host.Run((Application _) =>
    {
        var (frame, opacity) = (new DispatcherFrame(), new List<double>());
        using var animations = CreateAnimations(new FakeSettings(), new FakePreferences());
        var patience = new DispatcherTimer(TimeSpan.FromSeconds(10), DispatcherPriority.Send, (_, _) => frame.Continue = false, Dispatcher.CurrentDispatcher);
        animations.Animate("test", [0], [1], new FadeMotion(TimeSpan.FromMilliseconds(200)), values => opacity.Add(values[0]), () => frame.Continue = false);
        Dispatcher.PushFrame(frame);
        patience.Stop();

        Assert.Equal(1, opacity[^1]);
        Assert.Equal(opacity.Order(), opacity);
        // As many as the limit allows, whatever the monitor does.
        Assert.InRange(opacity.Count, 2, 20);
    });

    [Theory]
    [InlineData(ReducedMotion.System, true, true)]
    [InlineData(ReducedMotion.System, false, false)]
    [InlineData(ReducedMotion.On, true, false)]
    [InlineData(ReducedMotion.Off, false, true)]
    public void Things_move_only_if_the_user_likes_it(ReducedMotion choice, bool areAnimationsEnabled, bool moves) => host.Run((Application _) =>
    {
        var (settings, preferences, position) = (new FakeSettings(), new FakePreferences(), 0.0);
        using var animations = CreateAnimations(settings, preferences);
        settings.Update(s => s with { Appearance = s.Appearance with { ReducedMotion = choice } });
        preferences.Set(preferences.Current with { AreAnimationsEnabled = areAnimationsEnabled });
        animations.Animate("test", 0, 50, MotionTokens.Morph, value => position = value);
        Assert.Equal(moves ? 0 : 50, position);
    });

    [Fact]
    public void A_cover_that_is_not_an_image_is_not_shown()
    {
        var converter = new ArtworkConverter();
        ImageSource? Show(byte[] cover) => (ImageSource?)converter.Convert(new ReadOnlyMemory<byte>(cover), typeof(ImageSource), null, null!);
        var cover = PetPackBuilder.Png(8, 8);
        Assert.Equal(1, Show(cover)!.Width / Show(cover)!.Height);
        Assert.Same(Show(cover), Show(cover));
        Assert.Null(Show([1, 2, 3]));
        Assert.Null(Show(PetPackBuilder.Png(8, 8, hasPixels: false)));
        Assert.Null(converter.Convert(null, typeof(ImageSource), null, null!));
    }

    private static FrameAnimationService CreateAnimations(FakeSettings settings, FakePreferences preferences) =>
        new(settings, preferences, new(new ImmediateDispatcher(), settings, new FakePower(PowerState.Desktop)));

    [Fact]
    public void The_portraits_of_the_pets_are_enlarged_by_whole_pixels_and_fit_in_one_row() => host.Run(scene =>
    {
        scene.OpenSettings("Pets");
        var portraits = scene.SettingsWindow!.Find<PixelArt>().ToList();
        var monitor = VisualTreeHelper.GetDpi(scene.SettingsWindow!).DpiScaleX;
        Assert.Equal(5, portraits.Count);
        Assert.All(portraits, portrait =>
        {
            var pixel = portrait.RenderSize.Height * monitor / ((BitmapSource)portrait.Source).PixelHeight;
            Assert.Equal(Math.Round(pixel), pixel, precision: 6);
            Assert.True(pixel >= 2, $"{pixel}");
        });
        Assert.Single(portraits.Select(portrait => portrait.BoundsIn(scene.SettingsWindow!).Bottom).Distinct());
    });

    [Theory]
    [InlineData(64, 16)]
    [InlineData(16, 64)]
    [InlineData(64, 64)]
    [InlineData(8, 8)]
    public void A_portrait_is_whole_whatever_its_shape(int width, int height) => host.Run((Application _) =>
    {
        var portrait = new PixelArt { Source = BitmapFrame.Create(new MemoryStream(PetPackBuilder.Png(width, height))) };
        var room = new Size(92, 48);
        portrait.Measure(room);
        portrait.Arrange(new(room));
        Assert.True(new Rect(room).Contains(new Rect(portrait.RenderSize)), $"{portrait.RenderSize}");
        Assert.Equal((double)width / height, portrait.RenderSize.Width / portrait.RenderSize.Height, precision: 6);
    });
}
