using PetNotch.Core.Localization;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;

namespace PetNotch.UI.Settings.Rows;

/// <param name="Value">What is saved. Null for the color of Windows.</param>
public sealed record Swatch(string? Value, string Color, string Name);

/// <summary>A few colors that go well with the island, the one of Windows, or any other.</summary>
public sealed class AccentRow(ISettingsService settings, IVisualPreferences preferences, ILocalizationService text)
    : SettingsRow(text["Appearance.Accent"], text["Appearance.Accent.Description"])
{
    private static readonly (string Name, string Color)[] Suggestions =
    [
        ("Amber", "#F4B04F"), ("Coral", "#F2785C"), ("Rose", "#E86A92"), ("Violet", "#A98BF5"),
        ("Blue", "#5AA7F0"), ("Teal", "#3FC1B0"), ("Green", "#79C267"),
    ];

    private string? _hex;

    public IReadOnlyList<Swatch> Swatches { get; } =
    [
        .. Suggestions.Select(item => new Swatch(item.Color, item.Color, text[$"Accent.{item.Name}"])),
        new(null, preferences.Current.Accent.ToString(), text["Accent.Windows"]),
    ];

    public Swatch? Selected
    {
        get => Swatches.FirstOrDefault(swatch => swatch.Value == Saved);
        set
        {
            if (value is not null) Save(value.Value);
        }
    }

    /// <summary>What the user is typing, which is not a color until it is complete.</summary>
    public string Hex
    {
        get => _hex ?? Saved ?? preferences.Current.Accent.ToString();
        set
        {
            _hex = value;
            if (RgbColor.TryParse(value.Trim(), out var color)) Save(color.ToString());
        }
    }

    private string? Saved => settings.Current.Appearance.Accent;

    public override void Refresh()
    {
        _hex = null;
        base.Refresh();
    }

    private void Save(string? color) => settings.Update(current => current with { Appearance = current.Appearance with { Accent = color } });
}
