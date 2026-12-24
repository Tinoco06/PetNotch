using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;

namespace PetNotch.Modules.Bluetooth;

public sealed class BluetoothModule(IBluetoothService bluetooth, ILocalizationService text) : ModuleBase(new(
    ModuleIds.Bluetooth, IconKind.Bluetooth, new(1, 0), IslandPriority.Medium, TimeSpan.FromSeconds(3), PanelPage.Now, 40))
{
    public override object? Panel => bluetooth.Current switch
    {
        null or { Count: 0 } => null,
        [var only] => new StatusPanel(IconKind.Bluetooth, only.Name, Describe(only), ToneFor(only)),
        var devices => new StatusPanel(IconKind.Bluetooth, text.Format("Bluetooth.Devices", devices.Count), string.Join(", ", devices.Select(device => device.Name))),
    };

    public override void SetPanelVisible(bool isVisible)
    {
        if (isVisible) bluetooth.Refresh();
    }

    protected override void OnStart() => WatchChanges(bluetooth, OnChanged);

    private void OnChanged(EquatableList<BluetoothDeviceInfo>? previous, EquatableList<BluetoothDeviceInfo>? current)
    {
        // The first list only tells what was already connected.
        if (previous is null || current is null) return;

        foreach (var device in current.ExceptBy(previous.Select(device => device.Id), device => device.Id))
            Context.Show(device.Id, new CompactPresentation(IconKind.Bluetooth, device.Name, Describe(device), Tone: Tone.Positive));
        foreach (var device in previous.ExceptBy(current.Select(device => device.Id), device => device.Id))
            Context.Show(device.Id, new CompactPresentation(IconKind.Bluetooth, device.Name, text["Bluetooth.Disconnected"]));
    }

    private static Tone ToneFor(BluetoothDeviceInfo device) => device.BatteryPercent <= 15 ? Tone.Warning : Tone.Neutral;

    private string Describe(BluetoothDeviceInfo device) => device.BatteryPercent is { } percent
        ? text.Format("Bluetooth.Battery", TextFormats.Percent(percent / 100.0, text.Culture))
        : text["Bluetooth.Connected"];
}
