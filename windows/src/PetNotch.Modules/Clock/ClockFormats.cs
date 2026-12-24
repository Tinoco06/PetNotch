using System.Globalization;
using PetNotch.Core.Settings;

namespace PetNotch.Modules.Clock;

/// <summary>Times and dates in the way the user prefers.</summary>
public static class ClockFormats
{
    public static string Time(DateTime time, HourFormat format, CultureInfo culture) => time.ToString(format switch
    {
        HourFormat.Hour12 => "h:mm tt",
        HourFormat.Hour24 => "HH:mm",
        _ => culture.DateTimeFormat.ShortTimePattern,
    }, culture);

    /// <summary>Such as <c>Wed, Dec 23</c> or <c>mié 23 dic</c>, in the order of the culture.</summary>
    public static string ShortDate(DateTime date, CultureInfo culture) =>
        date.ToString(culture.DateTimeFormat.MonthDayPattern.StartsWith('d') ? "ddd d MMM" : "ddd, MMM d", culture);
}
