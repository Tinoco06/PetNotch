using PetNotch.Core.Island;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.Core.Updates;

namespace PetNotch.Tests;

public class ValueTests
{
    [Theory]
    [InlineData("1.0.0", "1.0.1")]
    [InlineData("1.9.0", "1.10.0")]
    [InlineData("1.0.0-alpha", "1.0.0")]
    [InlineData("1.0.0-alpha", "1.0.0-alpha.1")]
    [InlineData("1.0.0-alpha.2", "1.0.0-alpha.10")]
    [InlineData("1.0.0-alpha.1", "1.0.0-alpha.beta")]
    [InlineData("1.0.0-beta.11", "1.0.0-rc.1")]
    [InlineData("v0.9.9+build", "1.0.0")]
    public void Versions_follow_semantic_order(string lower, string higher)
    {
        Assert.True(SemanticVersion.TryParse(lower, out var a));
        Assert.True(SemanticVersion.TryParse(higher, out var b));
        Assert.True(a < b && b > a && a != b);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("1.0")]
    [InlineData("1.0.0.0")]
    [InlineData("99999999999.0.0")]
    [InlineData("latest")]
    public void Malformed_versions_are_rejected(string? text) => Assert.False(SemanticVersion.TryParse(text, out _));

    [Theory]
    [InlineData("ctrl + alt + n", "Ctrl+Alt+N")]
    [InlineData("Win+Shift+F12", "Shift+Win+F12")]
    [InlineData("Alt+F", "Alt+F")]
    public void Hotkeys_are_read_and_written_in_a_canonical_form(string text, string expected)
    {
        Assert.True(Hotkey.TryParse(text, out var hotkey));
        Assert.Equal(expected, hotkey.ToString());
    }

    [Theory]
    [InlineData(null)]
    [InlineData("N")]
    [InlineData("Shift+N")]
    [InlineData("Ctrl+")]
    [InlineData("Ctrl+N+M")]
    [InlineData("Ctrl+F99")]
    [InlineData("Ctrl+ñ")]
    public void Hotkeys_that_would_interfere_with_typing_are_rejected(string? text) => Assert.False(Hotkey.TryParse(text, out _));

    [Theory]
    [InlineData("#F4B04F", "#FFFFFF")]
    [InlineData("#0000FF", "#12161C")]
    [InlineData("#808080", "#808080")]
    public void Accent_is_adjusted_until_it_can_be_read(string accent, string background)
    {
        Assert.True(RgbColor.TryParse(accent, out var color));
        Assert.True(RgbColor.TryParse(background, out var surface));

        Assert.True(color.EnsureContrast(surface, 4.5).ContrastWith(surface) >= 4.5);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("red")]
    [InlineData("#12345")]
    [InlineData("#GGGGGG")]
    public void Malformed_colors_are_rejected(string? text) => Assert.False(RgbColor.TryParse(text, out _));

    [Fact]
    public void Settings_out_of_range_are_brought_back()
    {
        var broken = new PetNotchSettings
        {
            Appearance = new() { Opacity = double.NaN, Width = -5, Height = 9000, Accent = "nope", Theme = (AppTheme)77 },
            Battery = new() { LowPercent = 10, CriticalPercent = 60 },
            Shortcuts = new() { ToggleIsland = "Shift+A", Dismiss = "ctrl+alt+d" },
            Performance = new() { FrameRateLimit = 0 },
            Modules = [new("media") { DisplaySeconds = 900, Priority = (IslandPriority)9 }, new("media")],
        };

        var settings = SettingsNormalizer.Normalize(broken);

        Assert.Equal((0.94, 96, 64), (settings.Appearance.Opacity, settings.Appearance.Width, settings.Appearance.Height));
        Assert.Null(settings.Appearance.Accent);
        Assert.Equal(AppTheme.System, settings.Appearance.Theme);
        Assert.True(settings.Battery.CriticalPercent < settings.Battery.LowPercent);
        Assert.Equal((null, "Ctrl+Alt+D"), (settings.Shortcuts.ToggleIsland, settings.Shortcuts.Dismiss));
        Assert.Equal(24, settings.Performance.FrameRateLimit);
        Assert.Equal(new ModuleSettings("media") { DisplaySeconds = 15, Priority = IslandPriority.Low }, Assert.Single(settings.Modules));
    }

    [Fact]
    public void Default_settings_are_already_normal() =>
        Assert.Equal(new PetNotchSettings(), SettingsNormalizer.Normalize(new()));

    [Fact]
    public void System_state_is_only_followed_while_someone_listens()
    {
        var source = new FakeSource<int>(1);
        List<int> seen = [];

        var first = source.Watch(seen.Add);
        var second = source.Subscribe(seen.Add);
        source.Set(2);
        source.Set(2);
        first.Dispose();
        first.Dispose();
        Assert.Equal(0, source.Stops);
        second.Dispose();

        Assert.Equal([1, 2, 2], seen);
        Assert.Equal((1, 1), (source.Starts, source.Stops));
    }
}
