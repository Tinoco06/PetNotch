using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.UI.Settings.Pages;

public sealed class ModulesPage : SettingsPage
{
    private readonly ModuleRegistry _registry;
    private readonly ISettingsService _settings;
    private readonly ILauncher _launcher;
    private readonly IFilePicker _files;
    private readonly ILocalizationService _text;

    public ModulesPage(ModuleRegistry registry, ISettingsService settings, ILauncher launcher, IFilePicker files, ILocalizationService text)
        : base("Modules", IconKind.Modules, settings, text)
    {
        (_registry, _settings, _launcher, _files, _text) = (registry, settings, launcher, files, text);
        Groups = [new(null, [.. registry.Modules.Select(module => CreateRow(module.Descriptor))])];
    }

    protected override void Follow(DisposableBag subscriptions)
    {
        _registry.Changed += Refresh;
        subscriptions.Add(new Disposable(() => _registry.Changed -= Refresh));
    }

    private ModuleRow CreateRow(ModuleDescriptor module) => new(module, _registry, _settings, _text, [.. OwnOptions(module.Id), .. EventOptions(module)]);

    private IEnumerable<SettingsRow> OwnOptions(string module) => module switch
    {
        ModuleIds.Clock => ClockOptions(),
        ModuleIds.Battery => BatteryOptions(),
        ModuleIds.QuickActions => [new QuickActionsRow(_settings, _launcher, _files, _text)],
        _ => [],
    };

    private IEnumerable<SettingsRow> ClockOptions()
    {
        var clock = Section(s => s.Clock, (s, value) => s with { Clock = value });
        yield return clock.Choice("Clock.HourFormat", c => c.HourFormat, (c, value) => c with { HourFormat = value });
        yield return clock.Switch("Clock.ShowsDate", c => c.ShowsDate, (c, value) => c with { ShowsDate = value });
        yield return new WorldClocksRow(_settings, _text);
    }

    private IEnumerable<SettingsRow> BatteryOptions()
    {
        var battery = Section(s => s.Battery, (s, value) => s with { Battery = value });
        string Level(double percent) => Percent(percent / 100);
        yield return battery.Slider("Battery.LowPercent", () => new(5, 50), b => b.LowPercent, (b, value) => b with { LowPercent = (int)value }, Level);
        yield return battery.Slider("Battery.CriticalPercent",
            () => new(2, _settings.Current.Battery.LowPercent - 1), b => b.CriticalPercent, (b, value) => b with { CriticalPercent = (int)value }, Level);
    }

    private IEnumerable<SettingsRow> EventOptions(ModuleDescriptor module)
    {
        if (!module.ShowsEvents) yield break;
        var section = Section(s => s.Module(module.Id), (s, value) => s.WithModule(value));
        yield return section.Choice("Modules.Priority", m => m.Priority ?? module.Priority, (m, value) => m with { Priority = value });
        yield return section.Slider("Modules.Duration", () => new(1, 15, 0.5),
            m => m.DisplaySeconds ?? module.DisplayTime.TotalSeconds, (m, value) => m with { DisplaySeconds = value }, Seconds);
    }
}
