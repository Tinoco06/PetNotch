using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.Core.Updates;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.UI.Settings.Pages;

public sealed class AboutPage : SettingsPage
{
    private readonly UpdateMonitor _updates;
    private readonly ILauncher _launcher;
    private readonly ILocalizationService _text;

    public AboutPage(AppInfo app, UpdateMonitor updates, ISettingsService settings, ILauncher launcher, ILocalizationService text)
        : base("About", IconKind.Info, settings, text)
    {
        (_updates, _launcher, _text) = (updates, launcher, text);
        var section = Section(s => s.Updates, (s, value) => s with { Updates = value });
        Groups =
        [
            new(null, new AboutRow(app, text)),
            new(text["Updates"],
                new UpdateRow(updates, launcher, text),
                section.Switch("Updates.Automatic", u => u.ChecksAutomatically, (u, value) => u with { ChecksAutomatically = value }),
                section.Switch("Updates.Prereleases", u => u.IncludesPrereleases, (u, value) => u with { IncludesPrereleases = value })),
            new(text["About.Project"],
                Link("About.Source", app.Repository),
                Link("About.Contributors", new($"{app.Repository}/graphs/contributors")),
                new NoticesRow(text)),
        ];
    }

    protected override void Follow(DisposableBag subscriptions)
    {
        _updates.Changed += Refresh;
        subscriptions.Add(new Disposable(() => _updates.Changed -= Refresh));
    }

    private ActionRow Link(string key, Uri target) =>
        new(_text[key], _text[$"{key}.Description"], _text["About.Open"], () => _launcher.OpenLink(target));
}
