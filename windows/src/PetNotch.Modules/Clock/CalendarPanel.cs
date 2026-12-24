using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using PetNotch.Core.Localization;
using PetNotch.Core.Settings;

namespace PetNotch.Modules.Clock;

public sealed record CalendarDay(DateOnly Date, bool IsInMonth, bool IsToday)
{
    public int Number => Date.Day;
}

/// <summary>A month to look at, and the clocks of other cities.</summary>
public sealed partial class CalendarPanel : ObservableObject
{
    private const int DaysPerWeek = 7, Weeks = 6;

    private DateOnly _today, _month;
    private CultureInfo _culture = CultureInfo.InvariantCulture;

    [ObservableProperty]
    public partial string MonthName { get; private set; } = "";

    [ObservableProperty]
    public partial IReadOnlyList<string> WeekDays { get; private set; } = [];

    [ObservableProperty]
    public partial IReadOnlyList<CalendarDay> Days { get; private set; } = [];

    [ObservableProperty]
    public partial IReadOnlyList<WorldClock> WorldClocks { get; private set; } = [];

    [ObservableProperty]
    public partial string LongDate { get; private set; } = "";

    internal void Update(DateTimeOffset now, ClockSettings settings, ILocalizationService text)
    {
        WorldClocks = [.. settings.WorldClocks.Select(zone => WorldClock.For(zone, now, settings.HourFormat, text)).OfType<WorldClock>()];

        var today = DateOnly.FromDateTime(now.DateTime);
        if (today == _today && text.Culture.Equals(_culture)) return;
        (_today, _culture) = (today, text.Culture);
        LongDate = now.DateTime.ToString("D", _culture);
        ShowToday();
    }

    [RelayCommand]
    private void ShowPrevious() => Show(_month.AddMonths(-1));

    [RelayCommand]
    private void ShowNext() => Show(_month.AddMonths(1));

    [RelayCommand]
    private void ShowToday() => Show(_today.AddDays(1 - _today.Day));

    private void Show(DateOnly month)
    {
        _month = month;
        MonthName = month.ToString("Y", _culture);

        var firstDay = (int)_culture.DateTimeFormat.FirstDayOfWeek;
        WeekDays = [.. Enumerable.Range(firstDay, DaysPerWeek).Select(day => _culture.DateTimeFormat.ShortestDayNames[day % DaysPerWeek])];

        var start = month.AddDays(-(((int)month.DayOfWeek - firstDay + DaysPerWeek) % DaysPerWeek));
        Days = [.. Enumerable.Range(0, Weeks * DaysPerWeek).Select(start.AddDays).Select(day => new CalendarDay(day, day.Month == month.Month, day == _today))];
    }
}
