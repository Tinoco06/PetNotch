using PetNotch.Core.Platform;
using PetNotch.Core.Settings;

namespace PetNotch.Tests;

public sealed class ShortcutManagerTests : IDisposable
{
    private readonly FakeHotkeys _windows = new("Ctrl+Alt+T", "Alt+Shift+T");
    private readonly FakeSettings _settings = new();
    private readonly List<ShortcutAction> _pressed = [];
    private readonly ShortcutManager _shortcuts;

    public ShortcutManagerTests()
    {
        _shortcuts = new(_windows, _settings);
        _shortcuts.Pressed += _pressed.Add;
    }

    public void Dispose() => _shortcuts.Dispose();

    [Fact]
    public void No_combination_is_taken_from_anyone_by_default() => Assert.Empty(_windows.Registered);

    [Fact]
    public void Chosen_combination_reaches_its_action_until_it_changes()
    {
        Choose(ShortcutAction.ToggleIsland, "Ctrl+Alt+N");
        _windows.Registered["Ctrl+Alt+N"]();
        Assert.Equal([ShortcutAction.ToggleIsland], _pressed);

        Choose(ShortcutAction.ToggleIsland, "Ctrl+Alt+M");
        Assert.Equal(["Ctrl+Alt+M"], _windows.Registered.Keys);

        Choose(ShortcutAction.ToggleIsland, null);
        Assert.Empty(_windows.Registered);
    }

    [Fact]
    public void Two_actions_can_exchange_their_combinations()
    {
        _settings.Update(s => s with { Shortcuts = new() { ToggleIsland = "Ctrl+Alt+A", Dismiss = "Ctrl+Alt+B" } });
        _settings.Update(s => s with { Shortcuts = new() { ToggleIsland = "Ctrl+Alt+B", Dismiss = "Ctrl+Alt+A" } });

        _windows.Registered["Ctrl+Alt+A"]();

        Assert.Equal([ShortcutAction.Dismiss], _pressed);
        Assert.False(_shortcuts.IsTaken(ShortcutAction.ToggleIsland));
    }

    [Fact]
    public void Conflict_is_noticed_and_another_combination_is_offered()
    {
        Choose(ShortcutAction.OpenSettings, "Ctrl+Alt+T");
        Assert.True(Hotkey.TryParse("Ctrl+Alt+T", out var hotkey));

        Assert.True(_shortcuts.IsTaken(ShortcutAction.OpenSettings));
        Assert.False(_shortcuts.IsFree(hotkey));
        Assert.Equal("Ctrl+Shift+T", _shortcuts.FindAlternative(hotkey).ToString());
    }

    [Fact]
    public void Everything_is_released_while_the_user_chooses_and_at_the_end()
    {
        Choose(ShortcutAction.ToggleIsland, "Ctrl+Alt+N");

        using (_shortcuts.Pause()) Assert.Empty(_windows.Registered);
        Assert.Single(_windows.Registered);

        _shortcuts.Dispose();
        Assert.Empty(_windows.Registered);
    }

    private void Choose(ShortcutAction action, string? keys) =>
        _settings.Update(settings => settings with { Shortcuts = settings.Shortcuts.With(action, keys) });
}
