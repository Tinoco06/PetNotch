using PetNotch.Core.Localization;
using PetNotch.Core.Platform;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.UI.Settings;

/// <summary>The monitors where the island can be, wherever they have to be listed.</summary>
public static class MonitorOptions
{
    /// <summary>Those connected, and the chosen one even when it is not.</summary>
    public static IReadOnlyList<Option> Read(IDisplayService displays, string? chosen, ILocalizationService text)
    {
        var connected = displays.Current.Select(display => new Option(display.Id, $"{display.Name} ({display.Bounds.Width} × {display.Bounds.Height})"));
        var isMissing = chosen is not null && displays.Current.All(display => display.Id != chosen);
        Option[] missing = isMissing ? [new(chosen, text["Appearance.Monitor.Missing"])] : [];
        return [new(null, text["Appearance.Monitor.Primary"]), .. connected, .. missing];
    }
}
