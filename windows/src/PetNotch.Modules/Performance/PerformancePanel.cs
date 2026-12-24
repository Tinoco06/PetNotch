using CommunityToolkit.Mvvm.ComponentModel;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;

namespace PetNotch.Modules.Performance;

/// <param name="Load">From 0 to 1.</param>
public sealed record Meter(IconKind Icon, string Name, string Value, double Load)
{
    public Tone Tone => Load switch { >= 0.9 => Tone.Critical, >= 0.75 => Tone.Warning, _ => Tone.Accent };
}

public sealed partial class PerformancePanel(ILocalizationService text) : ObservableObject
{
    private const int HistoryLength = 40;

    /// <summary>What the system reports. A computer without a GPU counter shows no GPU meter.</summary>
    [ObservableProperty]
    public partial IReadOnlyList<Meter> Meters { get; private set; } = [];

    /// <summary>Recent processor load, oldest first.</summary>
    [ObservableProperty]
    public partial IReadOnlyList<double> History { get; private set; } = [];

    [ObservableProperty]
    public partial string Download { get; private set; } = "";

    [ObservableProperty]
    public partial string Upload { get; private set; } = "";

    /// <summary>Null on a computer without a battery.</summary>
    [ObservableProperty]
    public partial Glance? Battery { get; private set; }

    internal void Update(PowerState power) => Battery = power.HasBattery
        ? new(power.IsPluggedIn ? IconKind.Plug : IconKind.Battery, TextFormats.Percent(power.Percent / 100.0, text.Culture))
        : null;

    /// <param name="sample">Nothing until the first one arrives. By then everything is in its place, so that the card does not grow.</param>
    internal void Update(PerformanceSample? sample)
    {
        var culture = text.Culture;
        List<Meter> meters =
        [
            Percentage(IconKind.Processor, "Performance.Cpu", sample?.Cpu),
            new(IconKind.Memory, text["Performance.Memory"], TextFormats.Share(sample?.MemoryUsed, sample?.MemoryTotal, culture), sample?.Memory ?? 0),
        ];
        if (sample is not { Gpu: null }) meters.Add(Percentage(IconKind.Graphics, "Performance.Gpu", sample?.Gpu));
        if (sample is not { Disk: null }) meters.Add(Percentage(IconKind.Disk, "Performance.Disk", sample?.Disk));

        Meters = meters;
        History = sample is null ? [] : [.. History.TakeLast(HistoryLength - 1), sample.Cpu];
        (Download, Upload) = (TextFormats.Rate(sample?.Download, culture), TextFormats.Rate(sample?.Upload, culture));
    }

    private Meter Percentage(IconKind icon, string key, double? load) => new(icon, text[key], TextFormats.Percent(load, text.Culture), load ?? 0);
}
