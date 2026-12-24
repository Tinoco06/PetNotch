using PetNotch.Core.Platform;

namespace PetNotch.Tests;

internal static class Samples
{
    public static MediaSession Song(string title, string artist, string id = "player") => new(
        id, id, title, artist, "Album", PetPackBuilder.Png(8, 8), IsPlaying: true,
        MediaControls.Play | MediaControls.Pause | MediaControls.Previous | MediaControls.Next | MediaControls.Seek,
        new(TimeSpan.FromSeconds(72), TimeSpan.FromSeconds(214), new(2026, 12, 23, 10, 42, 0, TimeSpan.Zero), 1));

    public static PerformanceSample Load { get; } = new(0.42, 0.78, 25_000_000_000, 32_000_000_000, 0.12, 0.03, 1_250_000, 84_000);

    /// <summary>Gives every module something to show.</summary>
    public static void Fill(this Scene scene)
    {
        scene.Media.Set(new([Song("Clair de lune", "Claude Debussy"), Song("Something else", "Someone", "browser")]));
        scene.Network.Set(new(NetworkKind.WiFi, "Home", true));
        scene.Bluetooth.Set([new("headphones", "Headphones", 80)]);
        scene.Power.Set(new(true, 64, false, false, false, TimeSpan.FromMinutes(200)));
        foreach (var cpu in new[] { 0.1, 0.9, Load.Cpu }) scene.Performance.Set(Load with { Cpu = cpu });
        scene.Settings.Update(settings => settings with
        {
            Clock = settings.Clock with { WorldClocks = ["Europe/Madrid", "Asia/Tokyo"] },
            QuickActions = [new("Notepad", @"C:\Windows\notepad.exe")],
        });
        scene.Get<Modules.Reminders.ReminderList>().Add("Water the plants", new(2026, 12, 24, 9, 0, 0), Modules.Reminders.Repetition.Daily);
        scene.Wait(6);
    }
}
