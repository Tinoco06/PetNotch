using PetNotch.Core.Localization;
using PetNotch.Core.Settings;

namespace PetNotch.Modules.Clock;

/// <param name="Offset">Difference with the local time, such as <c>+6 h</c>.</param>
public sealed record WorldClock(string City, string Time, string Offset)
{
    /// <summary>Time zones offered in settings, from west to east. Any other IANA id works too.</summary>
    public static readonly IReadOnlyList<string> SuggestedZones =
    [
        "Pacific/Honolulu", "America/Anchorage", "America/Los_Angeles", "America/Denver", "America/Mexico_City",
        "America/Chicago", "America/Bogota", "America/Lima", "America/New_York", "America/Toronto", "America/Caracas",
        "America/Santiago", "America/Argentina/Buenos_Aires", "America/Sao_Paulo", "Etc/UTC", "Europe/London",
        "Europe/Lisbon", "Africa/Lagos", "Europe/Madrid", "Europe/Paris", "Europe/Berlin", "Europe/Rome", "Africa/Cairo",
        "Africa/Johannesburg", "Europe/Athens", "Europe/Istanbul", "Europe/Moscow", "Africa/Nairobi", "Asia/Dubai",
        "Asia/Karachi", "Asia/Kolkata", "Asia/Dhaka", "Asia/Bangkok", "Asia/Jakarta", "Asia/Singapore", "Asia/Hong_Kong",
        "Asia/Shanghai", "Asia/Manila", "Asia/Taipei", "Australia/Perth", "Asia/Seoul", "Asia/Tokyo", "Australia/Sydney",
        "Pacific/Auckland",
    ];

    /// <summary>The identifiers contain the name in English, which is the right one for most cities.</summary>
    public static string CityOf(string zoneId, ILocalizationService text) =>
        text.Find($"City.{zoneId}") ?? zoneId[(zoneId.LastIndexOf('/') + 1)..].Replace('_', ' ');

    /// <returns>Null for a time zone this computer does not know.</returns>
    public static WorldClock? For(string zoneId, DateTimeOffset now, HourFormat format, ILocalizationService text)
    {
        if (!TimeZoneInfo.TryFindSystemTimeZoneById(zoneId, out var zone)) return null;
        var there = TimeZoneInfo.ConvertTime(now, zone);
        var difference = (there.Offset - now.Offset).TotalHours;
        return new(
            CityOf(zoneId, text), ClockFormats.Time(there.DateTime, format, text.Culture),
            difference.ToString("+0.##;−0.##;±0", text.Culture) + " h");
    }
}
