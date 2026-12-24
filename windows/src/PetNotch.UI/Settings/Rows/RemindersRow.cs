using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using PetNotch.Core.Localization;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.Modules.Clock;
using PetNotch.Modules.Reminders;

namespace PetNotch.UI.Settings.Rows;

/// <summary>The reminders that are pending, and a form to write another.</summary>
public sealed partial class RemindersRow : ListRow
{
    private const int DaysAhead = 31;

    private readonly ReminderList _reminders;
    private readonly ISettingsService _settings;
    private readonly TimeProvider _time;
    private readonly ILocalizationService _text;

    public RemindersRow(ReminderList reminders, ISettingsService settings, TimeProvider time, ILocalizationService text)
        : base(text["Reminders.List"], text["Reminders.List.Description"])
    {
        (_reminders, _settings, _time, _text) = (reminders, settings, time, text);
        Repetitions = Option.For<Repetition>(text);
        Repetition = Repetitions[0];
        Days = ReadDays();
        Prepare();
    }

    public IReadOnlyList<Option> Days { get; private set; }
    public IReadOnlyList<Option> Repetitions { get; }
    public string TextHint => _text["Reminders.Text"];

    [ObservableProperty]
    [NotifyCanExecuteChangedFor(nameof(AddCommand))]
    public partial string Text { get; set; } = "";

    [ObservableProperty]
    public partial Option? Day { get; set; }

    [ObservableProperty]
    public partial string Time { get; set; } = "";

    [ObservableProperty]
    public partial Option Repetition { get; set; }

    private DateTime Now => _time.GetLocalNow().DateTime;
    private bool CanAdd => !string.IsNullOrWhiteSpace(Text);

    public override void Refresh()
    {
        if (ReadDays() is var latest && !latest.SequenceEqual(Days))
        {
            Days = latest;
            Prepare();
        }
        base.Refresh();
    }

    protected override EquatableList<ListEntry> Read() =>
        [.. _reminders.Current.Select(reminder => new ListEntry(reminder.Id, reminder.Text, Describe(reminder)))];

    protected override void Remove(ListEntry entry) => _reminders.Remove((Guid)entry.Id);

    [RelayCommand(CanExecute = nameof(CanAdd))]
    private void Add()
    {
        Problem = TryRead(out var moment) switch
        {
            false => _text.Format("Reminders.WrongTime", FormatTime(Now)),
            true when moment <= Now => _text["Reminders.Past"],
            true when !_reminders.CanAdd => _text.Format("Reminders.Full", ReminderList.Capacity),
            _ => null,
        };
        if (Problem is not null) return;
        _reminders.Add(Text, moment, (Repetition)Repetition.Value!);
        Text = "";
        Prepare();
    }

    /// <summary>Proposes the next hour that has not begun.</summary>
    private void Prepare()
    {
        var next = Now.Date.AddHours(Now.Hour + 1);
        Day = Days.FirstOrDefault(day => next.Date.Equals(day.Value));
        Time = FormatTime(next);
    }

    private bool TryRead(out DateTime moment)
    {
        moment = default;
        if (Day?.Value is not DateTime day || !TimeOnly.TryParse(Time, _text.Culture, out var time)) return false;
        moment = day + time.ToTimeSpan();
        return true;
    }

    private IReadOnlyList<Option> ReadDays() => [.. Enumerable.Range(0, DaysAhead).Select(day => Now.Date.AddDays(day)).Select(day => new Option(day, NameOf(day)))];

    private string NameOf(DateTime day) => (day - Now.Date).Days switch
    {
        0 => _text["Reminders.Today"],
        1 => _text["Reminders.NextDay"],
        _ => ClockFormats.ShortDate(day, _text.Culture),
    };

    private string Describe(Reminder reminder)
    {
        var moment = $"{NameOf(reminder.Next.Date)}, {FormatTime(reminder.Next)}";
        return reminder.Repetition == Modules.Reminders.Repetition.Once ? moment : $"{moment} · {_text[$"Repetition.{reminder.Repetition}"]}";
    }

    private string FormatTime(DateTime moment) => ClockFormats.Time(moment, _settings.Current.Clock.HourFormat, _text.Culture);
}
