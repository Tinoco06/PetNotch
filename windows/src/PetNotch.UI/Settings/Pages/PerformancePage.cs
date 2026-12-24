using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.UI.Settings.Pages;

public sealed class PerformancePage : SettingsPage
{
    private static readonly int[] FrameRates = [30, 60, 90, 120, 240];

    private readonly ISettingsService _settings;
    private readonly DiagnosticsRow _diagnostics;

    public PerformancePage(
        ISettingsService settings, IProcessMonitor process, IApplicationCommands application, TimeProvider time, IUiDispatcher ui, ILocalizationService text)
        : base("Performance", IconKind.Performance, settings, text)
    {
        (_settings, _diagnostics) = (settings, new DiagnosticsRow(process, time, ui, text));
        var performance = Section(s => s.Performance, (s, value) => s with { Performance = value });
        Groups =
        [
            new(null,
                performance.Choice("Performance.BatterySaver", p => p.BatterySaver, (p, value) => p with { BatterySaver = value }),
                performance.Choice("Performance.FrameRate", ReadFrameRates, p => p.FrameRateLimit, (p, value) => p with { FrameRateLimit = value })),
            new(null,
                _diagnostics,
                new ActionRow(text["Diagnostics.Logs"], text["Diagnostics.Logs.Description"], text["Diagnostics.Logs.Open"], application.OpenLogs)),
        ];
    }

    protected override void Follow(DisposableBag subscriptions) => subscriptions.Add(_diagnostics.Measure());

    /// <summary>The usual ones, and any other that someone wrote in the file.</summary>
    private IReadOnlyList<Option> ReadFrameRates() =>
        [.. FrameRates.Append(_settings.Current.Performance.FrameRateLimit).Distinct().Order().Select(rate => new Option(rate, $"{rate} FPS"))];
}
