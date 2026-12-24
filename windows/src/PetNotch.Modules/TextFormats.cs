using System.Globalization;

namespace PetNotch.Modules;

/// <summary>Numbers as people read them.</summary>
internal static class TextFormats
{
    private const string Unknown = "—";
    private static readonly string[] Units = ["B", "KB", "MB", "GB", "TB"];

    /// <param name="value">From 0 to 1, or nothing if it is not known.</param>
    public static string Percent(double? value, CultureInfo culture) => value?.ToString("P0", culture) ?? Unknown;

    public static string Rate(double? bytesPerSecond, CultureInfo culture) => bytesPerSecond is { } bytes ? Size(bytes, culture) + "/s" : Unknown;

    /// <summary>As <c>7.5 GB / 15.9 GB</c>.</summary>
    public static string Share(double? part, double? whole, CultureInfo culture) =>
        (part, whole) is ({ } some, { } all) ? $"{Size(some, culture)} / {Size(all, culture)}" : Unknown;

    /// <summary>As <c>4:05</c> or <c>1:02:03</c>.</summary>
    public static string Clock(TimeSpan time) =>
        time.ToString(time.TotalHours >= 1 ? @"%h\:mm\:ss" : @"%m\:ss", CultureInfo.InvariantCulture);

    public static string Size(double bytes, CultureInfo culture)
    {
        var unit = 0;
        for (; bytes >= 1000 && unit < Units.Length - 1; unit++) bytes /= 1024;
        return $"{bytes.ToString(unit < 2 || bytes >= 100 ? "N0" : "N1", culture)} {Units[unit]}";
    }
}
