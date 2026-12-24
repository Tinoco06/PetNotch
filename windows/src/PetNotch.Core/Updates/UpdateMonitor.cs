using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;

namespace PetNotch.Core.Updates;

/// <summary>Looks for new versions, by itself only if the user asked for it, and mentions each one once.</summary>
public sealed class UpdateMonitor : IDisposable
{
    private static readonly TimeSpan FirstCheck = TimeSpan.FromMinutes(1), Interval = TimeSpan.FromHours(24), DisplayTime = TimeSpan.FromSeconds(8);

    private readonly IUpdateService _updates;
    private readonly ISettingsService _settings;
    private readonly IIslandCoordinator _island;
    private readonly ILocalizationService _text;
    private readonly DisposableBag _subscriptions = new();
    private readonly Alarm _alarm;
    private bool? _isAutomatic;
    private SemanticVersion? _announced;

    public UpdateMonitor(
        IUpdateService updates, ISettingsService settings, IIslandCoordinator island, ILocalizationService text, TimeProvider time, IUiDispatcher ui)
    {
        (_updates, _settings, _island, _text) = (updates, settings, island, text);
        _alarm = new Alarm(time, ui, () => _ = CheckAndAnnounceAsync());
        _subscriptions.Add(_alarm);
        _subscriptions.Add(settings.Watch(value => Schedule(value.Updates.ChecksAutomatically)));
    }

    /// <summary>The last answer, or null before the first one.</summary>
    public UpdateResult? Result { get; private set; }
    public bool IsChecking { get; private set; }
    public event Action? Changed;

    public async Task CheckAsync()
    {
        if (IsChecking) return;
        IsChecking = true;
        Changed?.Invoke();
        try
        {
            Result = await _updates.CheckAsync(_settings.Current.Updates.IncludesPrereleases);
        }
        finally
        {
            IsChecking = false;
            Changed?.Invoke();
        }
    }

    public void Dispose() => _subscriptions.Dispose();

    private void Schedule(bool isAutomatic)
    {
        if (isAutomatic == _isAutomatic) return;
        _isAutomatic = isAutomatic;
        _alarm.Set(isAutomatic ? FirstCheck : null);
    }

    private async Task CheckAndAnnounceAsync()
    {
        await CheckAsync();
        if (_isAutomatic == true) _alarm.Set(Interval);
        if (Result is not UpdateResult.Available { Version: var version } || version == _announced) return;
        _announced = version;
        _island.Post(new("updates.available", "Updates", IslandPriority.Medium,
            new CompactPresentation(IconKind.Download, _text["Updates.Available"], version.ToString(), Tone: Tone.Accent), DisplayTime)
        {
            ExpiresAfter = Interval,
        });
    }
}
