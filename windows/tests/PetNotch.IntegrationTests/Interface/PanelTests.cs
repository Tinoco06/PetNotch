using System.Windows;
using System.Windows.Automation.Peers;
using System.Windows.Automation.Provider;
using System.Windows.Input;
using PetNotch.Core.Island;
using PetNotch.Core.Modules;
using PetNotch.Modules.Timers;
using PetNotch.UI.Controls;

namespace PetNotch.Tests;

[Collection(nameof(WpfHost))]
public sealed class PanelTests(WpfHost host)
{
    [Theory]
    [InlineData("Now", "Clair de lune")]
    [InlineData("Focus", "Water the plants")]
    [InlineData("Calendar", "Tokyo")]
    [InlineData("Computer", "Notepad")]
    public void Every_page_is_readable_and_fits(string tab, string expected) => host.Run(scene =>
    {
        scene.Island.Open();
        scene.Settle();
        scene.Window.Use(tab);
        scene.Settle();
        scene.AssertFits();

        scene.Fill();
        Assert.Contains(expected, scene.Window.Texts());
        scene.AssertFits();

        scene.Preferences.Set(scene.Preferences.Current with { TextScale = 2.25 });
        scene.Settle();
        Assert.Contains(expected, scene.Window.Texts());
        scene.AssertFits();
    });

    [Theory]
    [InlineData("Countdown")]
    [InlineData("Stopwatch")]
    [InlineData("Pomodoro")]
    public void Every_timer_is_used_from_the_panel(string name) => host.Run(scene =>
    {
        scene.Island.Open();
        scene.Panel.SelectedTab = scene.Panel.Tabs.Single(tab => tab.Page == PanelPage.Focus);
        scene.Settle();
        scene.Window.Use(name);
        scene.Settle();
        scene.Window.Use(name == "Countdown" ? "5 min" : "Start");
        scene.Wait(2);
        scene.AssertFits();
        Assert.True(((TimersPanel)scene.Module<TimersModule>().Panel!).Selected.IsRunning);

        scene.Window.Use("Pause");
        scene.Settle();
        Assert.False(((TimersPanel)scene.Module<TimersModule>().Panel!).Selected.IsRunning);
    });

    [Fact]
    public void Focus_mode_is_turned_on_and_off_from_the_panel() => host.Run(scene =>
    {
        scene.Island.Open();
        scene.Panel.SelectedTab = scene.Panel.Tabs.Single(tab => tab.Page == PanelPage.Focus);
        scene.Settle();
        foreach (var expected in new[] { true, false })
        {
            scene.Window.Use("Focus mode");
            scene.Settle();
            Assert.Equal(expected, scene.Get<FocusMode>().Value);
        }
    });

    [Fact]
    public void The_music_and_the_volume_are_controlled_from_the_panel() => host.Run(scene =>
    {
        scene.Fill();
        scene.Island.Open();
        scene.Settle();
        foreach (var name in new[] { "Play or pause", "Next", "Previous" }) scene.Window.Use(name);
        scene.Settle();
        Assert.Equal(["toggle player", "next player", "previous player"], scene.Media.Calls);

        var position = scene.Window.Find<SeekSlider>().Single();
        position.Value = 100;
        Assert.Equal(3, scene.Media.Calls.Count);
        position.Press(Key.Right, UIElement.KeyUpEvent);
        Assert.Equal("seek player 100", scene.Media.Calls[^1]);
        ((IRangeValueProvider)UIElementAutomationPeer.CreatePeerForElement(position)).SetValue(30);
        Assert.Equal("seek player 30", scene.Media.Calls[^1]);

        scene.Window.Use("Mute");
        scene.Settle();
        Assert.True(scene.Audio.Current!.IsMuted);
    });

    [Fact]
    public void The_computer_is_measured_only_while_it_can_be_seen() => host.Run(scene =>
    {
        scene.Island.Open();
        scene.Settle();
        Assert.Equal(0, scene.Performance.Starts);
        scene.Window.Use("Computer");
        scene.Settle();
        Assert.Equal((1, 0), (scene.Performance.Starts, scene.Performance.Stops));
        scene.Island.Close();
        scene.Settle();
        Assert.Equal((1, 1), (scene.Performance.Starts, scene.Performance.Stops));
    });

    [Fact]
    public void A_tool_of_Windows_has_its_whole_name_where_only_a_part_fits() => host.Run(scene =>
    {
        scene.Settings.Update(s => s with { General = s.General with { Language = "es" } });
        scene.Island.Open();
        scene.Settle();
        scene.Window.Use("Equipo");
        scene.Settle();
        Assert.Contains("Administrador", scene.Window.Texts());
        scene.Window.Use("Administrador de tareas");
        scene.Settle();
        Assert.Equal(["tasks"], scene.Launcher.Opened);
    });

    [Fact]
    public void Its_buttons_open_the_settings_and_minimize_the_island() => host.Run(scene =>
    {
        scene.Island.Open();
        scene.Settle();
        scene.Window.Use("PetNotch settings");
        scene.Settle();
        Assert.True(scene.SettingsWindow!.IsVisible);
        Assert.Equal(IslandState.Compact, scene.Island.Snapshot.State);

        scene.Island.Open();
        scene.Settle();
        scene.Window.Use("Minimize");
        scene.Settle();
        Assert.Equal(IslandState.Minimized, scene.Island.Snapshot.State);
    });

    [Fact]
    public void A_module_that_is_turned_off_leaves_the_panel() => host.Run(scene =>
    {
        scene.Fill();
        scene.Island.Open();
        scene.Settle();
        Assert.Contains("Clair de lune", scene.Window.Texts());
        scene.Settings.Update(s => s.WithModule(s.Module("Media") with { IsEnabled = false }));
        scene.Settle();
        Assert.DoesNotContain("Clair de lune", scene.Window.Texts());
        scene.AssertFits();
    });
}
