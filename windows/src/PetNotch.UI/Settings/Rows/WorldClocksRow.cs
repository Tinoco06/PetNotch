using PetNotch.Core.Localization;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.Modules.Clock;

namespace PetNotch.UI.Settings.Rows;

/// <summary>The cities whose time goes under the calendar.</summary>
public sealed class WorldClocksRow(ISettingsService settings, ILocalizationService text)
    : ListRow(text["Clock.WorldClocks"], text["Clock.WorldClocks.Description"])
{
    public string Hint { get; } = text["Clock.AddCity"];
    public bool CanAdd => Entries.Count < SettingsNormalizer.MaximumWorldClocks;

    public IReadOnlyList<Option> Cities { get; } =
    [
        .. WorldClock.SuggestedZones.Select(zone => new Option(zone, WorldClock.CityOf(zone, text)))
            .OrderBy(option => option.Name, StringComparer.Create(text.Culture, ignoreCase: true)),
    ];

    /// <summary>Never keeps a city: choosing one adds it to the list.</summary>
    public Option? Added
    {
        get => null;
        set
        {
            if (value?.Value is string zone) Change(zones => zones.Append(zone));
        }
    }

    protected override EquatableList<ListEntry> Read() =>
        [.. settings.Current.Clock.WorldClocks.Select(zone => new ListEntry(zone, WorldClock.CityOf(zone, text)))];

    protected override void Remove(ListEntry entry) => Change(zones => zones.Where(zone => !zone.Equals(entry.Id)));

    private void Change(Func<IEnumerable<string>, IEnumerable<string>> change) => settings.Update(current => current with
    {
        Clock = current.Clock with { WorldClocks = change(current.Clock.WorldClocks).ToEquatableList() },
    });
}
