using PetNotch.Core.Localization;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;

namespace PetNotch.UI.Settings.Rows;

/// <summary>What the application costs right now. It measures only while it can be seen.</summary>
public sealed class DiagnosticsRow(IProcessMonitor process, TimeProvider time, IUiDispatcher ui, ILocalizationService text)
    : SettingsRow(text["Diagnostics"], text["Diagnostics.Description"])
{
    private static readonly TimeSpan Interval = TimeSpan.FromSeconds(2);
    private const double Megabyte = 1024 * 1024;

    private ProcessUsage? _before, _now;

    public string Memory => _now is null ? "" : $"{(_now.Memory / Megabyte).ToString("N0", text.Culture)} MB";
    public string Uptime => _now?.Uptime.ToString(@"%h\:mm\:ss", text.Culture) ?? "";

    /// <summary>Share of the whole computer since the last reading, like in the Task Manager.</summary>
    public string Processor => _before is null || _now is null || _now.Uptime <= _before.Uptime ? "…"
        : ((_now.ProcessorTime - _before.ProcessorTime) / (_now.Uptime - _before.Uptime) / Environment.ProcessorCount).ToString("P1", text.Culture);

    public IDisposable Measure()
    {
        _now = process.Read();
        Alarm? alarm = null;
        alarm = new Alarm(time, ui, () =>
        {
            (_before, _now) = (_now, process.Read());
            Refresh();
            alarm!.Set(Interval);
        });
        alarm.Set(Interval);
        return alarm;
    }
}
