using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using PetNotch.Core.Settings;

namespace PetNotch.Modules.Clock;

/// <summary>What the island shows at rest and in the header of the panel.</summary>
public sealed partial class ClockFace : ObservableObject
{
    [ObservableProperty]
    public partial string Time { get; private set; } = "";

    [ObservableProperty]
    public partial string Date { get; private set; } = "";

    /// <summary>Whether the date is wanted at rest too.</summary>
    [ObservableProperty]
    public partial bool ShowsDate { get; private set; }

    internal void Update(DateTime now, ClockSettings settings, CultureInfo culture)
    {
        Time = ClockFormats.Time(now, settings.HourFormat, culture);
        Date = ClockFormats.ShortDate(now, culture);
        ShowsDate = settings.ShowsDate;
    }
}
