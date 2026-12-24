using System.Windows.Controls;
using PetNotch.Core.Island;
using PetNotch.Core.Modules;
using PetNotch.UI.Tray;

namespace PetNotch.Tests;

[Collection(nameof(WpfHost))]
public sealed class TrayMenuTests(WpfHost host)
{
    [Fact]
    public void It_says_how_things_are_and_changes_them() => host.Run(scene =>
    {
        Assert.Equal(
            [
                ("Show the island", true), ("Show the pet", true), ("Focus mode", false), ("Pause all modules", false),
                ("PetNotch settings", false), ("Restart PetNotch", false), ("Exit", false),
            ],
            Items(scene).Select(item => ((string)item.Header, item.IsChecked)));

        foreach (var name in new[] { "Show the pet", "Focus mode", "Pause all modules", "Show the island" }) Click(scene, name);
        Assert.False(scene.Settings.Current.Pet.IsEnabled);
        Assert.True(scene.Get<FocusMode>().Value);
        Assert.True(scene.Get<ModuleRegistry>().IsPaused);
        Assert.False(scene.Settings.Current.General.IsIslandEnabled);
        Assert.Equal([false, false, true, true], Items(scene).Take(4).Select(item => item.IsChecked));

        Click(scene, "PetNotch settings");
        Assert.True(scene.SettingsWindow!.IsVisible);
    });

    [Fact]
    public void It_only_offers_monitors_when_there_are_several() => host.Run(scene =>
    {
        var other = FakeDisplays.Main with { Id = "other", Name = "2: Another", IsPrimary = false };
        scene.Displays.Set([FakeDisplays.Main, other]);
        var monitors = Items(scene).Single(item => item.HasItems).Items.Cast<MenuItem>().ToArray();
        Assert.Equal(["Main monitor", "1: Test (1920 × 1080)", "2: Another (1920 × 1080)"], monitors.Select(item => (string)item.Header));
        Assert.Equal([true, false, false], monitors.Select(item => item.IsChecked));

        Click(monitors[2]);
        Assert.Equal("other", scene.Settings.Current.Appearance.MonitorId);
    });

    private static MenuItem[] Items(Scene scene) => [.. scene.Get<TrayMenu>().Build().Items.OfType<MenuItem>()];
    private static void Click(Scene scene, string name) => Click(Items(scene).Single(item => (string)item.Header == name));
    private static void Click(MenuItem item) => item.RaiseEvent(new(MenuItem.ClickEvent));
}
