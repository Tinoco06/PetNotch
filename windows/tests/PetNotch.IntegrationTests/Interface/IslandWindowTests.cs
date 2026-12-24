using System.Windows;
using System.Windows.Automation;
using System.Windows.Automation.Peers;
using System.Windows.Automation.Provider;
using System.Windows.Input;
using System.Windows.Interop;
using PetNotch.Core.Island;
using PetNotch.Core.Platform;
using PetNotch.UI.Island;

namespace PetNotch.Tests;

[Collection(nameof(WpfHost))]
public sealed class IslandWindowTests(WpfHost host)
{
    [Fact]
    public void Opening_it_with_the_mouse_leaves_the_keyboard_where_it_was() => host.Run(scene =>
    {
        scene.Get<IslandStage>().RaiseEvent(new MouseButtonEventArgs(Mouse.PrimaryDevice, 0, MouseButton.Left) { RoutedEvent = UIElement.MouseLeftButtonUpEvent });
        scene.Settle();
        Assert.Equal(IslandState.Expanded, scene.Island.Snapshot.State);
        Assert.False(scene.Windows.HasKeyboard);
    });

    [Fact]
    public void It_has_the_keyboard_only_while_it_is_used_with_it() => host.Run(scene =>
    {
        scene.Window.ToggleWithKeyboard();
        scene.Settle();
        Assert.True(scene.Windows.HasKeyboard);
        Assert.True(scene.Window.IsKeyboardFocusWithin || FocusManager.GetFocusedElement(scene.Window) is not null);

        scene.Window.Press(Key.Escape, UIElement.PreviewKeyDownEvent);
        scene.Settle();
        Assert.Equal(IslandState.Compact, scene.Island.Snapshot.State);
        Assert.False(scene.Windows.HasKeyboard);

        scene.Window.ToggleWithKeyboard();
        scene.Window.ToggleWithKeyboard();
        Assert.False(scene.Windows.HasKeyboard);
    });

    [Fact]
    public void It_closes_when_the_user_goes_to_another_window() => host.Run(scene =>
    {
        scene.Window.OpenWithKeyboard();
        scene.Settle();
        Focus(scene, true);
        Assert.Equal(IslandState.Expanded, scene.Island.Snapshot.State);
        Focus(scene, false);
        scene.Settle();
        Assert.Equal((IslandState.Compact, false), (scene.Island.Snapshot.State, scene.Windows.HasKeyboard));
    });

    [Fact]
    public void The_icon_of_the_taskbar_closes_what_it_opened() => host.Run(scene =>
    {
        scene.Tray.Click();
        scene.Settle();
        Assert.Equal(IslandState.Expanded, scene.Island.Snapshot.State);

        // Pressing the icon already takes the focus from the panel.
        Focus(scene, true);
        Focus(scene, false);
        scene.Tray.Click();
        scene.Settle();
        Assert.Equal(IslandState.Compact, scene.Island.Snapshot.State);

        scene.Wait(1);
        scene.Tray.Click();
        scene.Settle();
        Assert.Equal(IslandState.Expanded, scene.Island.Snapshot.State);
    });

    [Fact]
    public void It_is_gone_when_nobody_should_see_it() => host.Run(scene =>
    {
        void AssertHides(Action hide, Action show)
        {
            hide();
            scene.Settle();
            Assert.False(scene.Window.IsVisible);
            show();
            scene.Settle();
            Assert.True(scene.Window.IsVisible);
        }

        AssertHides(() => scene.Fullscreen.Set(true), () => scene.Fullscreen.Set(false));
        AssertHides(() => scene.UserSession.Set(new(false, 0)), () => scene.UserSession.Set(new(true, 0)));
        AssertHides(scene.Get<IApplicationCommands>().ToggleIsland, scene.Tray.Click);
    });

    [Fact]
    public void It_goes_to_the_monitor_that_was_chosen_while_it_is_connected() => host.Run(scene =>
    {
        var other = FakeDisplays.Main with { Id = "other", Bounds = new(-30000, -20000, 1280, 720), WorkArea = new(-30000, -20000, 1280, 680), IsPrimary = false };
        scene.Settings.Update(s => s with { Appearance = s.Appearance with { MonitorId = "other" } });
        Assert.InRange(scene.Windows.LastPlace!.Value.X, FakeDisplays.Main.Bounds.X, FakeDisplays.Main.Bounds.Right);

        var observations = scene.Fullscreen.Observations;
        scene.Displays.Set([FakeDisplays.Main, other]);
        Assert.InRange(scene.Windows.LastPlace!.Value.X, other.Bounds.X, other.Bounds.Right);
        // Something may be in full screen there.
        Assert.True(scene.Fullscreen.Observations > observations);

        scene.Displays.Set([FakeDisplays.Main]);
        Assert.InRange(scene.Windows.LastPlace!.Value.X, FakeDisplays.Main.Bounds.X, FakeDisplays.Main.Bounds.Right);
    });

    /// <summary>With very large text on a small screen, its transparent margin does not fit in the monitor.</summary>
    [Fact]
    public void It_can_be_larger_than_the_desktop() => host.Run(scene =>
    {
        scene.Displays.Set([FakeDisplays.Main with { Bounds = new(-20000, -20000, 5120, 2880), WorkArea = new(-20000, -20000, 5120, 2880) }]);
        // It asks for 2400 x 2720 pixels, more than most desktops have.
        scene.Preferences.Set(scene.Preferences.Current with { TextScale = 5 });
        scene.Island.Open();
        scene.Settle();
        scene.AssertFits();
        var shadow = Application.Current.Windows.OfType<ShadowWindow>().Single();
        Assert.True(shadow.ActualWidth > scene.Window.ActualWidth && shadow.ActualHeight > scene.Window.ActualHeight);
    });

    [Fact]
    public void Screen_readers_open_and_close_it() => host.Run(scene =>
    {
        var peer = UIElementAutomationPeer.CreatePeerForElement(scene.Window);
        var island = Assert.IsAssignableFrom<IExpandCollapseProvider>(peer.GetPattern(PatternInterface.ExpandCollapse));
        Assert.Equal(ExpandCollapseState.Collapsed, island.ExpandCollapseState);
        island.Expand();
        scene.Settle();
        Assert.Equal(ExpandCollapseState.Expanded, island.ExpandCollapseState);
        Assert.True(scene.Windows.HasKeyboard);
        island.Collapse();
        scene.Settle();
        Assert.Equal(ExpandCollapseState.Collapsed, island.ExpandCollapseState);
    });

    /// <summary>What Windows says when a window gets the focus or loses it.</summary>
    private static void Focus(Scene scene, bool hasIt)
    {
        const uint ActivationChanged = 0x0006;
        Native.SendMessage(new WindowInteropHelper(scene.Window).Handle, ActivationChanged, hasIt ? 1u : 0u, 0);
    }
}
