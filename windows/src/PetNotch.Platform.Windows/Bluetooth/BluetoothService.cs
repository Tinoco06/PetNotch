using System.Collections.Concurrent;
using Microsoft.Extensions.Logging;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using PetNotch.Platform.Windows.Interop;
using Windows.Devices.Bluetooth;
using Windows.Devices.Bluetooth.GenericAttributeProfile;
using Windows.Devices.Enumeration;
using Windows.Storage.Streams;

namespace PetNotch.Platform.Windows.Bluetooth;

/// <summary>
/// Listens to connected devices without searching for new ones, so the radio is not kept busy. Only
/// low energy devices tell their battery level through a documented interface.
/// </summary>
public sealed partial class BluetoothService(IUiDispatcher ui, ILogger<BluetoothService> logger)
    : StateSource<EquatableList<BluetoothDeviceInfo>?>(ui, null), IBluetoothService
{
    private const string ContainerKey = "System.Devices.Aep.ContainerId";
    private static readonly TimeSpan Settle = TimeSpan.FromMilliseconds(600);

    private readonly ConcurrentDictionary<string, BluetoothDeviceInfo> _connected = new();
    private DeviceWatcher[] _watchers = [];
    private RefreshLoop? _refresh;

    public void Refresh()
    {
        if (IsActive) _refresh?.Request();
    }

    protected override EquatableList<BluetoothDeviceInfo>? Start()
    {
        _refresh = new RefreshLoop(RefreshAsync, Settle, error => LogFailure(logger, error));
        _watchers =
        [
            Listen(BluetoothDevice.GetDeviceSelectorFromConnectionStatus(BluetoothConnectionStatus.Connected)),
            Listen(BluetoothLEDevice.GetDeviceSelectorFromConnectionStatus(BluetoothConnectionStatus.Connected)),
        ];
        return null;
    }

    protected override void Stop()
    {
        foreach (var watcher in _watchers)
        {
            watcher.Added -= OnAdded;
            watcher.Removed -= OnRemoved;
            watcher.EnumerationCompleted -= OnEnumerated;
            if (watcher.Status is DeviceWatcherStatus.Started or DeviceWatcherStatus.EnumerationCompleted) watcher.Stop();
        }
        _refresh?.Dispose();
        _connected.Clear();
    }

    private DeviceWatcher Listen(string selector)
    {
        var watcher = DeviceInformation.CreateWatcher(selector, [ContainerKey], DeviceInformationKind.AssociationEndpoint);
        watcher.Added += OnAdded;
        watcher.Removed += OnRemoved;
        watcher.EnumerationCompleted += OnEnumerated;
        // Watchers only report updates to those who listen for them, and this one needs none.
        watcher.Updated += (_, _) => { };
        watcher.Start();
        return watcher;
    }

    private void OnAdded(DeviceWatcher watcher, DeviceInformation device)
    {
        // A device that speaks both protocols appears twice, with the same container.
        var container = device.Properties.TryGetValue(ContainerKey, out var value) && value is Guid id ? id.ToString() : device.Id;
        _connected[device.Id] = new(container, device.Name, null);
        _refresh?.Request();
    }

    private void OnRemoved(DeviceWatcher watcher, DeviceInformationUpdate device)
    {
        _connected.TryRemove(device.Id, out _);
        _refresh?.Request();
    }

    private void OnEnumerated(DeviceWatcher watcher, object _) => _refresh?.Request();

    private async Task RefreshAsync(CancellationToken stop)
    {
        // The first list must be complete, or devices already connected would look like new ones.
        if (_watchers.Length == 0 || _watchers.Any(watcher => watcher.Status == DeviceWatcherStatus.Started)) return;
        if (await BluetoothAdapter.GetDefaultAsync().AsTask(stop) is null)
        {
            Publish(null);
            return;
        }

        foreach (var (id, device) in _connected.ToArray())
        {
            if (await ReadBatteryAsync(id, stop) is { } percent) _connected.TryUpdate(id, device with { BatteryPercent = percent }, device);
        }
        Publish(_connected.Values.Where(device => device.Name.Length > 0)
            .GroupBy(device => device.Id).Select(same => same.MaxBy(device => device.BatteryPercent ?? -1)!)
            .OrderBy(device => device.Name, StringComparer.CurrentCulture).ToEquatableList());
    }

    /// <returns>Null for devices without the standard battery service.</returns>
    private async Task<int?> ReadBatteryAsync(string id, CancellationToken stop)
    {
        if (!id.StartsWith("BluetoothLE#", StringComparison.Ordinal)) return null;
        try
        {
            using var device = await BluetoothLEDevice.FromIdAsync(id).AsTask(stop);
            if (device is null) return null;
            var services = await device.GetGattServicesForUuidAsync(GattServiceUuids.Battery).AsTask(stop);
            if (services.Services is not [var service, ..]) return null;
            using (service)
            {
                var levels = await service.GetCharacteristicsForUuidAsync(GattCharacteristicUuids.BatteryLevel).AsTask(stop);
                if (levels.Characteristics is not [var level, ..]) return null;
                var reading = await level.ReadValueAsync(BluetoothCacheMode.Uncached).AsTask(stop);
                if (reading.Status != GattCommunicationStatus.Success || reading.Value.Length == 0) return null;
                return Math.Min((int)DataReader.FromBuffer(reading.Value).ReadByte(), 100);
            }
        }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            // It went away while being asked, or it does not allow it.
            LogFailure(logger, error);
            return null;
        }
    }

    [LoggerMessage(LogLevel.Information, "A Bluetooth device could not be read")]
    private static partial void LogFailure(ILogger logger, Exception error);
}
