using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;

namespace PetNotch.Modules.Clock;

/// <summary>Wakes up once per minute, and not at all while the computer is locked or asleep.</summary>
public sealed class ClockModule : ModuleBase
{
    private readonly TimeProvider _time;
    private readonly ISettingsService _settings;
    private readonly ISessionService _session;
    private readonly ILocalizationService _text;
    private readonly ClockFace _face = new();
    private readonly CalendarPanel _panel = new();
    private readonly Alarm _alarm;

    public ClockModule(TimeProvider time, IUiDispatcher ui, ISettingsService settings, ISessionService session, ILocalizationService text)
        : base(new(ModuleIds.Clock, IconKind.Clock, new(1, 0), IslandPriority.Low, TimeSpan.FromSeconds(3), PanelPage.Calendar, 0, ShowsEvents: false))
    {
        (_time, _settings, _session, _text) = (time, settings, session, text);
        _alarm = NewAlarm(time, ui, Update);
    }

    public override object? Ambient => _face;
    public override object? Panel => _panel;

    protected override void OnStart()
    {
        Watch(_settings, _ => Update());
        Watch(_session, _ => Update());
        Listen(handler => _session.ClockChanged += handler, handler => _session.ClockChanged -= handler, Update);
        Listen(handler => _text.Changed += handler, handler => _text.Changed -= handler, Update);
    }

    private void Update()
    {
        var now = _time.GetLocalNow();
        _face.Update(now.DateTime, _settings.Current.Clock, _text.Culture);
        _panel.Update(now, _settings.Current.Clock, _text);
        _alarm.Set(_session.Current.IsActive ? TimeSpan.FromTicks(TimeSpan.TicksPerMinute - now.Ticks % TimeSpan.TicksPerMinute) : null);
    }
}
