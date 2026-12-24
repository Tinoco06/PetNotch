using CommunityToolkit.Mvvm.ComponentModel;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Settings;

namespace PetNotch.UI.Settings.Rows;

/// <summary>Turns a module on and off, and holds the options that only concern it.</summary>
public sealed partial class ModuleRow(
    ModuleDescriptor module, ModuleRegistry registry, ISettingsService settings, ILocalizationService text, IReadOnlyList<SettingsRow> options)
    : SettingsRow(text[module.NameKey], text[module.DescriptionKey])
{
    public IconKind Icon { get; } = module.Icon;
    public IReadOnlyList<SettingsRow> Options { get; } = options;
    public bool HasOptions => Options.Count > 0;

    [ObservableProperty]
    public partial bool IsExpanded { get; set; }

    public bool IsOn
    {
        get => registry.IsEnabled(module);
        set => settings.Update(current => current.WithModule(current.Module(module.Id) with { IsEnabled = value }));
    }

    public override void Refresh()
    {
        Problem = registry.StatusOf(module.Id) == ModuleStatus.Failed ? text["Modules.Failed"] : null;
        foreach (var option in Options) option.Refresh();
        base.Refresh();
    }
}
