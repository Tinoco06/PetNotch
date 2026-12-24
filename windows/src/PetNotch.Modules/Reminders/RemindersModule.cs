using CommunityToolkit.Mvvm.Input;
using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.Modules.Clock;

namespace PetNotch.Modules.Reminders;

public sealed record ReminderItem(string Text, string When);

public sealed record RemindersPanel(EquatableList<ReminderItem> Items, IRelayCommand ManageCommand);

public sealed class RemindersModule : ModuleBase
{
    private const int ItemsInPanel = 3;

    /// <summary>Far reminders are reached in several steps, because timers cannot wait for months.</summary>
    private static readonly TimeSpan LongestWait = TimeSpan.FromHours(12);

    private readonly TimeProvider _time;
    private readonly ReminderList _reminders;
    private readonly ISettingsService _settings;
    private readonly ISessionService _session;
    private readonly IUserNotifier _notifier;
    private readonly ILocalizationService _text;
    private readonly RelayCommand _manage;
    private readonly Alarm _alarm;

    public RemindersModule(
        TimeProvider time, IUiDispatcher ui, ReminderList reminders, ISettingsService settings, ISessionService session,
        IUserNotifier notifier, IApplicationCommands application, ILocalizationService text)
        : base(new(ModuleIds.Reminders, IconKind.Bell, new(1, 0), IslandPriority.High, TimeSpan.FromSeconds(8), PanelPage.Focus, 10))
    {
        (_time, _reminders, _settings, _session, _notifier, _text) = (time, reminders, settings, session, notifier, text);
        _manage = new RelayCommand(() => application.OpenSettings("Productivity"));
        _alarm = NewAlarm(time, ui, Update);
    }

    public override object? Panel => new RemindersPanel(
        [.. _reminders.Current.Take(ItemsInPanel).Select(reminder => new ReminderItem(reminder.Text, Describe(reminder.Next)))], _manage);

    protected override void OnStart()
    {
        Watch(_reminders, _ => Update());
        WatchChanges(_session, (_, _) => Update());
        Listen(handler => _session.ClockChanged += handler, handler => _session.ClockChanged -= handler, Update);
    }

    private void Update()
    {
        foreach (var reminder in _reminders.TakeDue(Now))
        {
            Context.Show(reminder.Id.ToString(), new CompactPresentation(IconKind.Bell, reminder.Text, Describe(reminder.Next), Tone: Tone.Accent));
            _notifier.Alert(_text["Module.Reminders"], reminder.Text);
        }
        TimeSpan? wait = _reminders.Current is [var next, ..] ? _time.GetTimeUntil(next.Next) : null;
        _alarm.Set(wait > LongestWait ? LongestWait : wait);
    }

    private DateTime Now => _time.GetLocalNow().DateTime;

    private string Describe(DateTime moment)
    {
        var time = ClockFormats.Time(moment, _settings.Current.Clock.HourFormat, _text.Culture);
        return (moment.Date - Now.Date).Days switch
        {
            0 => time,
            1 => _text.Format("Reminders.Tomorrow", time),
            _ => $"{ClockFormats.ShortDate(moment, _text.Culture)}, {time}",
        };
    }
}
