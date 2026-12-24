using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using PetNotch.Platform.Windows.Interop;
using Windows.Win32;
using Windows.Win32.System.Power;

namespace PetNotch.Platform.Windows.Power;

/// <summary>Reads the battery only when Windows says that something about it changed.</summary>
public sealed class PowerService(MessageWindow window, IUiDispatcher ui) : StateSource<PowerState>(ui, PowerState.Desktop), IPowerService
{
    private const byte Charging = 8, NoBattery = 128, Unknown = 255;

    private readonly DisposableBag _registrations = new();

    protected override PowerState Start()
    {
        window.Received += OnMessage;
        foreach (var setting in new[] { PInvoke.GUID_ACDC_POWER_SOURCE, PInvoke.GUID_BATTERY_PERCENTAGE_REMAINING, PInvoke.GUID_POWER_SAVING_STATUS })
            _registrations.Add(window.WatchPowerSetting(setting));
        return Read();
    }

    protected override void Stop()
    {
        window.Received -= OnMessage;
        _registrations.Dispose();
    }

    internal static PowerState Interpret(SYSTEM_POWER_STATUS status)
    {
        var hasBattery = status.BatteryFlag != Unknown && (status.BatteryFlag & NoBattery) == 0;
        var isPluggedIn = status.ACLineStatus != 0;
        return new(
            hasBattery,
            hasBattery && status.BatteryLifePercent <= 100 ? status.BatteryLifePercent : null,
            isPluggedIn,
            hasBattery && (status.BatteryFlag & Charging) != 0,
            status.SystemStatusFlag == 1,
            hasBattery && !isPluggedIn && status.BatteryLifeTime != uint.MaxValue ? TimeSpan.FromSeconds(status.BatteryLifeTime) : null);
    }

    private static PowerState Read() => PInvoke.GetSystemPowerStatus(out var status) ? Interpret(status) : PowerState.Desktop;

    private void OnMessage(WindowMessage message)
    {
        if (message is { Id: PInvoke.WM_POWERBROADCAST, WParam: PInvoke.PBT_APMPOWERSTATUSCHANGE or PInvoke.PBT_POWERSETTINGCHANGE }) Publish(Read());
    }
}
