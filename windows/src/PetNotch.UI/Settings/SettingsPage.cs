using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.UI.Settings;

public sealed record SettingsGroup(string? Title, params IReadOnlyList<SettingsRow> Rows);

/// <summary>One page of the settings window. It only declares its rows; their look is decided by the templates.</summary>
public abstract class SettingsPage(string id, IconKind icon, ISettingsService settings, ILocalizationService text)
{
    public string Id { get; } = id;
    public IconKind Icon { get; } = icon;
    public string Title { get; } = text[$"Settings.{id}"];
    public IReadOnlyList<SettingsGroup> Groups { get; protected init; } = [];

    /// <summary>Begins to follow what its rows show. Only the page on screen does it.</summary>
    /// <returns>Dispose it when the page leaves the screen.</returns>
    public IDisposable Show()
    {
        var subscriptions = new DisposableBag();
        subscriptions.Add(settings.Subscribe(_ => Refresh()));
        Follow(subscriptions);
        Refresh();
        return subscriptions;
    }

    /// <summary>Listens to what can change its rows besides the settings.</summary>
    protected virtual void Follow(DisposableBag subscriptions) { }

    protected void Refresh()
    {
        foreach (var row in Groups.SelectMany(group => group.Rows)) row.Refresh();
    }

    protected SettingsSection<T> Section<T>(Func<PetNotchSettings, T> get, Func<PetNotchSettings, T, PetNotchSettings> set) => new(settings, text, get, set);
    protected string Percent(double value) => value.ToString("P0", text.Culture);
    protected string Pixels(double value) => value.ToString("0 px", text.Culture);
    protected string Speed(double value) => value.ToString("0.0#×", text.Culture);
    protected string Minutes(double value) => text.Format("Timer.Minutes", value);
    protected string Seconds(double value) => value.ToString("0.# s", text.Culture);
    protected string Number(double value) => value.ToString("0", text.Culture);
}
