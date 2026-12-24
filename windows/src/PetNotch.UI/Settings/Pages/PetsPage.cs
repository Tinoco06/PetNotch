using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.Pets.Packs;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.UI.Settings.Pages;

public sealed class PetsPage : SettingsPage
{
    private readonly PetLibrary _library;
    private readonly PetPickerRow _picker;

    public PetsPage(PetLibrary library, ISettingsService settings, IFilePicker files, ILocalizationService text)
        : base("Pets", IconKind.Pet, settings, text)
    {
        (_library, _picker) = (library, new PetPickerRow(library, settings, files, text));
        var pet = Section(s => s.Pet, (s, value) => s with { Pet = value });
        Groups =
        [
            new(null, pet.Switch("Pets.Enabled", p => p.IsEnabled, (p, value) => p with { IsEnabled = value }), _picker),
            new(text["Pets.Character"],
                pet.Choice("Pets.Size", p => p.Size, (p, value) => p with { Size = value }),
                pet.Choice("Pets.Activity", p => p.ActivityLevel, (p, value) => p with { ActivityLevel = value }),
                pet.Slider("Pets.Speed", () => new(0.5, 2, 0.05), p => p.AnimationSpeed, (p, value) => p with { AnimationSpeed = value }, Speed),
                pet.Slider("Pets.Sleep", () => new(1, 30), p => p.SleepMinutes, (p, value) => p with { SleepMinutes = (int)value }, Minutes),
                pet.Switch("Pets.Reacts", p => p.ReactsToPointer, (p, value) => p with { ReactsToPointer = value })),
        ];
    }

    protected override void Follow(DisposableBag subscriptions)
    {
        _library.Changed += _picker.Reload;
        subscriptions.Add(new Disposable(() => _library.Changed -= _picker.Reload));
    }
}
