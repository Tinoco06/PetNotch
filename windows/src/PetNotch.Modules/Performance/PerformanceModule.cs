using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;

namespace PetNotch.Modules.Performance;

/// <summary>Measures only while its card is on screen. The battery is not measured: Windows says when it changes.</summary>
public sealed class PerformanceModule(IPerformanceService performance, IPowerService power, ILocalizationService text) : ModuleBase(new(
    ModuleIds.Performance, IconKind.Performance, new(1, 0), IslandPriority.Low, TimeSpan.FromSeconds(3), PanelPage.System, 0, ShowsEvents: false))
{
    private readonly PerformancePanel _panel = new(text);
    private IDisposable? _measurement;
    private bool _isRunning;

    public override object? Panel => _panel;

    public override void SetPanelVisible(bool isVisible)
    {
        if (isVisible && _isRunning) _measurement ??= performance.Watch(_panel.Update);
        else StopMeasuring();
    }

    protected override void OnStart()
    {
        _isRunning = true;
        Watch(power, _panel.Update);
    }

    protected override void OnStop()
    {
        _isRunning = false;
        StopMeasuring();
    }

    private void StopMeasuring()
    {
        _measurement?.Dispose();
        _measurement = null;
    }
}
