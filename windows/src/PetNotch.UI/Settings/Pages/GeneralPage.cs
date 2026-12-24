using System.Globalization;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.UI.Settings.Pages;

public sealed class GeneralPage : SettingsPage
{
    public GeneralPage(ISettingsService settings, ShortcutManager shortcuts, IStartupService startup, ILocalizationService text)
        : base("General", IconKind.Settings, settings, text)
    {
        var general = Section(s => s.General, (s, value) => s with { General = value });
        Option[] languages = [new(null, text["General.Language.System"]), .. LocalizationService.Languages.Select(code => new Option(code, NameOf(code)))];
        Groups =
        [
            new(null,
                general.Switch("General.Island", g => g.IsIslandEnabled, (g, value) => g with { IsIslandEnabled = value }),
                general.Choice("General.Fullscreen", g => g.FullscreenBehavior, (g, value) => g with { FullscreenBehavior = value }),
                new SwitchRow(text["General.Startup"], null, () => startup.IsEnabled, value => startup.IsEnabled = value),
                general.Switch("General.TrayIcon", g => g.IsTrayIconVisible, (g, value) => g with { IsTrayIconVisible = value }),
                general.Choice("General.Language", () => languages, g => g.Language, (g, value) => g with { Language = value })),
            new(text["General.Shortcuts"], [.. Enum.GetValues<ShortcutAction>().Select(action => new ShortcutRow(action, settings, shortcuts, text))]),
            new(null, new ActionRow(
                text["General.Reset"], text["General.Reset.Description"], text["General.Reset.Do"], settings.Reset, text["General.Reset.Confirm"])),
        ];
    }

    /// <summary>Each language is written in itself, so that it can be found by those who need it.</summary>
    private static string NameOf(string code)
    {
        var culture = CultureInfo.GetCultureInfo(code);
        return culture.TextInfo.ToTitleCase(culture.NativeName);
    }
}
