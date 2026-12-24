using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Modules.Reminders;
using PetNotch.Modules.Timers;
using PetNotch.Pets;
using PetNotch.Pets.Behavior;
using PetNotch.Pets.Packs;
using PetNotch.UI.Island;

namespace PetNotch.Tests;

/// <summary>
/// Not tests, but the pictures of the documentation: the real interface with invented data. They are
/// only drawn when they are asked for by their name, as scripts\build-pictures.ps1 does.
/// </summary>
[Collection(nameof(WpfHost))]
public sealed class Pictures(WpfHost host)
{
    private const string FolderVariable = "PETNOTCH_PICTURES";
    private const double Sharpness = 2, Width = 1040, Space = 36;
    private static readonly Color Sky = Color.FromRgb(0xC4, 0xD3, 0xDE), Sea = Color.FromRgb(0x7C, 0x99, 0xB2);

    [Fact(Explicit = true)]
    public void The_island() => host.Run(scene =>
    {
        var shots = new List<Shot>();
        void Show(Action change, double seconds = 1)
        {
            change();
            scene.Wait(seconds);
            shots.Add(Take(scene));
        }

        Fill(scene);
        scene.Media.Set(MediaState.Empty);
        Show(() => { }, 9);
        Show(() => scene.Audio.SetLevel(0.62));
        Show(() => scene.Media.Set(new([Song()])), 5);
        Show(() => scene.Bluetooth.Set([.. scene.Bluetooth.Current!, new("mouse", "Travel mouse", 90)]));
        scene.Wait(5);
        Show(() => scene.Island.PointerMoved(true));
        scene.Island.PointerMoved(false);
        scene.Media.Set(MediaState.Empty);
        scene.Wait(2);
        Show(() => scene.Island.PointerMoved(true));
        scene.Island.PointerMoved(false);
        Show(() => scene.Get<ReminderList>().Add("Call the dentist", scene.Time.GetLocalNow().DateTime.AddSeconds(1), Repetition.Once), 3);
        scene.Wait(9);
        Show(() => ((TimersPanel)scene.Module<TimersModule>().Panel!).Timers.OfType<CountdownTimer>().Single().StartPresetCommand.Execute(10), 200);
        Save("island.png", shots);
    });

    [Fact(Explicit = true)]
    public void The_panel() => host.Run(scene =>
    {
        Fill(scene);
        scene.Island.Open();
        Shot Page(PanelPage page)
        {
            scene.Panel.SelectedTab = scene.Panel.Tabs.Single(tab => tab.Page == page);
            scene.Wait(3);
            return Take(scene);
        }

        var (now, calendar) = (Page(PanelPage.Now), Page(PanelPage.Calendar));
        Page(PanelPage.System);
        for (var second = 0; second < 60; second++) scene.Performance.Set(Samples.Load with { Cpu = 0.3 + 0.2 * Math.Sin(second / 5.0) });
        var system = Page(PanelPage.System);
        var timers = (TimersPanel)scene.Module<TimersModule>().Panel!;
        timers.Selected = timers.Timers.OfType<PomodoroTimer>().Single();
        timers.Selected.ToggleCommand.Execute(null);
        scene.Wait(400);
        Save("panel.png", [now, calendar, Page(PanelPage.Focus), system]);
    });

    [Fact(Explicit = true)]
    public void The_pets() => host.Run(scene =>
    {
        Fill(scene);
        scene.Media.Set(MediaState.Empty);
        scene.Wait(9);
        var pet = scene.Get<IPetEngine>();
        Save("pets.png", [.. scene.Get<PetLibrary>().Packs.Select(pack =>
        {
            scene.Settings.Update(settings => settings with { Pet = settings.Pet with { PetId = pack.Manifest.Id } });
            while (pet.Frame.Behavior != PetBehavior.Playing) scene.Wait(0.5);
            return Take(scene);
        })], columns: 5);
    });

    [Fact(Explicit = true)]
    public void The_settings() => host.Run(scene =>
    {
        scene.Settings.Update(settings => settings with { Appearance = settings.Appearance with { Theme = AppTheme.Light } });
        scene.OpenSettings("Modules");
        var window = scene.SettingsWindow!;
        window.Height = 780;
        scene.Settle();
        var content = new Rect(((FrameworkElement)window.Content).RenderSize);
        var place = Rect.Offset(content, Space, Space);
        Save("settings.png", new Size(place.Right + Space, place.Bottom + Space), context =>
        {
            context.PushClip(new RectangleGeometry(place, 8, 8));
            context.DrawImage(Rasterize(window, content.Size), place);
        });
    });

    private static void Fill(Scene scene)
    {
        scene.Settings.Update(settings => settings with { Pet = settings.Pet with { ActivityLevel = PetActivityLevel.Playful } });
        scene.Fill();
        scene.Media.Set(new([Song()]));
    }

    private static MediaSession Song() => Samples.Song("Clair de lune", "Claude Debussy") with { Album = "Suite bergamasque", ApplicationName = "Music", Artwork = Cover() };

    /// <summary>The island as it is now, with its shadow.</summary>
    private static Shot Take(Scene scene)
    {
        var stage = scene.Get<IslandStage>();
        var shadow = (FrameworkElement)Application.Current.Windows.OfType<ShadowWindow>().Single().Content;
        return new(Rasterize(shadow, shadow.RenderSize), Rasterize(stage, stage.RenderSize), scene.Outline.Bounds);
    }

    /// <summary>In columns, with the islands of each row hanging at the same height.</summary>
    private static void Save(string name, IReadOnlyList<Shot> shots, int columns = 2)
    {
        var rows = shots.Chunk(columns).ToArray();
        Save(name, new Size(Width, rows.Sum(row => row.Max(shot => shot.Island.Height) + Space) + Space), context =>
        {
            var y = Space;
            foreach (var row in rows)
            {
                foreach (var (index, shot) in row.Index()) shot.Draw(context, new((index + 0.5) * Width / columns, y));
                y += row.Max(shot => shot.Island.Height) + Space;
            }
        });
    }

    private static void Save(string name, Size size, Action<DrawingContext> draw)
    {
        var folder = Environment.GetEnvironmentVariable(FolderVariable) is { Length: > 0 } chosen ? chosen : AppContext.BaseDirectory;
        File.WriteAllBytes(Path.Combine(folder, name), Encode(Rasterize(Draw(context =>
        {
            context.DrawRectangle(new LinearGradientBrush(Sky, Sea, 90), null, new(size));
            draw(context);
        }), size)));
    }

    /// <summary>Something to put on the cover of a record that does not exist.</summary>
    private static byte[] Cover() => Encode(Rasterize(Draw(context =>
    {
        context.DrawRectangle(new LinearGradientBrush(Color.FromRgb(0x23, 0x3A, 0x6B), Color.FromRgb(0xE8, 0x9A, 0x6B), 60), null, new(0, 0, 100, 100));
        context.DrawEllipse(Brushes.Moccasin, null, new(65, 35), 17, 17);
    }), new(100, 100)));

    private static DrawingVisual Draw(Action<DrawingContext> draw)
    {
        var visual = new DrawingVisual();
        using var context = visual.RenderOpen();
        draw(context);
        return visual;
    }

    private static RenderTargetBitmap Rasterize(Visual visual, Size size)
    {
        var bitmap = new RenderTargetBitmap((int)(size.Width * Sharpness), (int)(size.Height * Sharpness), 96 * Sharpness, 96 * Sharpness, PixelFormats.Pbgra32);
        bitmap.Render(visual);
        bitmap.Freeze();
        return bitmap;
    }

    private static byte[] Encode(BitmapSource picture)
    {
        var encoder = new PngBitmapEncoder { Frames = [BitmapFrame.Create(picture)] };
        using var stream = new MemoryStream();
        encoder.Save(stream);
        return stream.ToArray();
    }

    /// <param name="Island">Where it is inside the picture.</param>
    private sealed record Shot(BitmapSource Shadow, BitmapSource Picture, Rect Island)
    {
        /// <summary>Hangs the island from the middle of its top edge.</summary>
        public void Draw(DrawingContext context, Point place)
        {
            var corner = new Point(place.X - Island.X - Island.Width / 2, place.Y - Island.Y);
            var reach = (Shadow.Width - Picture.Width) / 2;
            context.DrawImage(Shadow, new(corner.X - reach, corner.Y - reach, Shadow.Width, Shadow.Height));
            context.DrawImage(Picture, new(corner.X, corner.Y, Picture.Width, Picture.Height));
        }
    }
}
