using PetNotch.App;
using PetNotch.Core.Island;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Infrastructure.Instances;

namespace PetNotch.Tests;

[Collection(nameof(WpfHost))]
public sealed class SessionTests(WpfHost host)
{
    [Fact]
    public void Every_shortcut_does_what_it_says() => host.Run(scene =>
    {
        scene.Settings.Update(settings => settings with
        {
            Shortcuts = new()
            {
                ToggleIsland = "Ctrl+Alt+I", ExpandIsland = "Ctrl+Alt+E", OpenSettings = "Ctrl+Alt+S", ToggleFocusMode = "Ctrl+Alt+F", Dismiss = "Ctrl+Alt+D",
            },
        });
        void Press(string keys)
        {
            scene.Hotkeys.Registered[keys]();
            scene.Settle();
        }

        Press("Ctrl+Alt+E");
        Assert.Equal((IslandState.Expanded, true), (scene.Island.Snapshot.State, scene.Windows.HasKeyboard));
        Press("Ctrl+Alt+D");
        Assert.Equal(IslandState.Compact, scene.Island.Snapshot.State);

        Press("Ctrl+Alt+F");
        Assert.True(scene.Get<FocusMode>().Value);
        Assert.Equal(["Focus mode", "On"], scene.Window.Texts());

        Press("Ctrl+Alt+S");
        Assert.True(scene.SettingsWindow!.IsVisible);
        Press("Ctrl+Alt+I");
        Assert.False(scene.Window.IsVisible);
        Press("Ctrl+Alt+I");
        Assert.True(scene.Window.IsVisible);
    });

    [Fact]
    public void The_icon_of_the_taskbar_is_shown_only_to_those_who_want_it() => host.Run(scene =>
    {
        Assert.Equal("PetNotch", scene.Tray.Tooltip);
        scene.Settings.Update(settings => settings with { General = settings.General with { IsTrayIconVisible = false } });
        Assert.Null(scene.Tray.Tooltip);
        scene.Settings.Update(settings => settings with { General = settings.General with { IsTrayIconVisible = true } });
        Assert.Equal("PetNotch", scene.Tray.Tooltip);
    });

    [Fact]
    public void The_folder_of_the_log_can_be_opened_before_anything_goes_wrong() => host.Run(scene =>
    {
        scene.Get<IApplicationCommands>().OpenLogs();
        Assert.True(Directory.Exists(Assert.Single(scene.Launcher.Opened)));
    });

    [Fact]
    public void It_introduces_itself_and_obeys_other_copies() => host.Run(scene =>
    {
        scene.Get<Session>().Tell(IconKind.Pet, "App.Welcome", IslandPriority.Medium);
        scene.Settle();
        Assert.Equal(["Hello!", "Click me to begin"], scene.Window.Texts());
        scene.AssertFits();

        scene.Get<Session>().Obey(InstanceCommand.OpenSettings);
        scene.Settle();
        Assert.True(scene.SettingsWindow!.IsVisible);
    });
}
