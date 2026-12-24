using PetNotch.Core.Display;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.UI.Settings.Pages;

public sealed class AppearancePage : SettingsPage
{
    private readonly ISettingsService _settings;
    private readonly IDisplayService _displays;

    public AppearancePage(ISettingsService settings, IDisplayService displays, IVisualPreferences preferences, ILocalizationService text)
        : base("Appearance", IconKind.Palette, settings, text)
    {
        (_settings, _displays) = (settings, displays);
        var appearance = Section(s => s.Appearance, (s, value) => s with { Appearance = value });
        Groups =
        [
            new(null,
                appearance.Choice("Appearance.Theme", a => a.Theme, (a, value) => a with { Theme = value }),
                new AccentRow(settings, preferences, text),
                appearance.Slider("Appearance.Opacity", () => new(0.6, 1, 0.01), a => a.Opacity, (a, value) => a with { Opacity = value }, Percent)),
            new(text["Appearance.Place"],
                appearance.Choice("Appearance.Monitor", () => MonitorOptions.Read(displays, settings.Current.Appearance.MonitorId, text),
                    a => a.MonitorId, (a, value) => a with { MonitorId = value }),
                appearance.Slider("Appearance.OffsetX", LimitX, a => a.OffsetX, (a, value) => a with { OffsetX = value }, Pixels),
                appearance.Slider("Appearance.OffsetY", LimitY, a => a.OffsetY, (a, value) => a with { OffsetY = value }, Pixels),
                appearance.Slider("Appearance.Width", () => new(96, 320, 4), a => a.Width, (a, value) => a with { Width = value }, Pixels),
                appearance.Slider("Appearance.Height", () => new(32, 64), a => a.Height, (a, value) => a with { Height = value }, Pixels),
                appearance.Choice("Appearance.RestMode", a => a.RestMode, (a, value) => a with { RestMode = value })),
            new(text["Appearance.Movement"],
                appearance.Slider("Appearance.AnimationSpeed", () => new(0.5, 2, 0.05), a => a.AnimationSpeed, (a, value) => a with { AnimationSpeed = value }, Speed),
                appearance.Choice("Appearance.ReducedMotion", a => a.ReducedMotion, (a, value) => a with { ReducedMotion = value })),
        ];
    }

    protected override void Follow(DisposableBag subscriptions) => subscriptions.Add(_displays.Subscribe(_ => Refresh()));

    /// <summary>As far as the island can go in each direction on its monitor.</summary>
    private Limits LimitX()
    {
        var reach = Math.Floor(Room(area => area.Width) - _settings.Current.Appearance.Width) / 2;
        return new(-reach, reach);
    }

    private Limits LimitY() => new(0, Math.Floor(Room(area => area.Height) - _settings.Current.Appearance.Height));

    private double Room(Func<PixelRect, int> side) =>
        IslandPlacement.Select(_displays.Current, _settings.Current.Appearance.MonitorId) is { } display ? side(display.WorkArea) / display.Scale : 1000;
}
