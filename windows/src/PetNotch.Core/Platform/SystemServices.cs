using PetNotch.Core.Display;
using PetNotch.Core.Threading;

namespace PetNotch.Core.Platform;

/// <param name="IsBatterySaverOn">The energy saver mode of Windows.</param>
/// <param name="Percent">Missing when there is no battery.</param>
/// <param name="TimeRemaining">Missing while Windows has no estimate.</param>
public sealed record PowerState(bool HasBattery, int? Percent, bool IsPluggedIn, bool IsCharging, bool IsBatterySaverOn, TimeSpan? TimeRemaining)
{
    public static readonly PowerState Desktop = new(false, null, true, false, false, null);
}

public interface IPowerService : IStateSource<PowerState>;

/// <param name="Level">From 0 to 1, in steps of 0.01.</param>
public sealed record AudioState(string DeviceId, string DeviceName, double Level, bool IsMuted);

/// <summary>The default output. The state is null when there is no output with volume control.</summary>
public interface IAudioService : IStateSource<AudioState?>
{
    void SetLevel(double level);
    void SetMuted(bool muted);
}

public enum NetworkKind { None, Ethernet, WiFi, Cellular, Other }

public sealed record NetworkState(NetworkKind Kind, string? Name, bool HasInternet)
{
    public static readonly NetworkState Offline = new(NetworkKind.None, null, false);
}

/// <summary>The state is null until Windows answers for the first time.</summary>
public interface INetworkService : IStateSource<NetworkState?>;

/// <param name="BatteryPercent">Only for devices that report it.</param>
public sealed record BluetoothDeviceInfo(string Id, string Name, int? BatteryPercent);

/// <summary>Devices connected right now. The state is null when the computer has no Bluetooth.</summary>
public interface IBluetoothService : IStateSource<EquatableList<BluetoothDeviceInfo>?>
{
    /// <summary>Asks the devices for their battery level again. They do not announce its changes.</summary>
    void Refresh();
}

/// <summary>Loads go from 0 to 1. Rates are bytes per second. Null means the system does not report it.</summary>
public sealed record PerformanceSample(
    double Cpu, double Memory, long MemoryUsed, long MemoryTotal, double? Gpu, double? Disk, double Download, double Upload);

/// <summary>Samples once per second, and only while someone is subscribed.</summary>
public interface IPerformanceService : IStateSource<PerformanceSample?>;

public interface IDisplayService : IStateSource<EquatableList<DisplayInfo>>
{
    /// <summary>Reads the monitors again, for changes that Windows only tells to the windows on them.</summary>
    void Refresh();
}

/// <summary>Whether a full-screen application covers the monitor of the island.</summary>
public interface IFullscreenDetector : IStateSource<bool>
{
    /// <summary>The island window, whose monitor is the one that matters.</summary>
    void Observe(nint window);
}

/// <param name="IsActive">Unlocked, awake, and with the display on.</param>
/// <param name="ResumeCount">Grows each time the computer wakes up.</param>
public sealed record SessionState(bool IsActive, int ResumeCount);

public interface ISessionService : IStateSource<SessionState>
{
    /// <summary>The clock or the time zone changed.</summary>
    event Action? ClockChanged;
}

/// <summary>Whether Windows starts the application when the user signs in.</summary>
public interface IStartupService
{
    bool IsEnabled { get; set; }
}

/// <param name="Memory">Bytes that would be free without it, counted like the Task Manager does.</param>
/// <param name="ProcessorTime">Adding all processors, since it started.</param>
public sealed record ProcessUsage(long Memory, TimeSpan ProcessorTime, TimeSpan Uptime);

/// <summary>What the application itself costs.</summary>
public interface IProcessMonitor
{
    ProcessUsage Read();
}

public interface ISystemSounds
{
    /// <summary>Plays the notification sound of the scheme chosen in Windows.</summary>
    void PlayAlert();
}

/// <summary>Opens applications and Windows pages on behalf of the user.</summary>
public interface ILauncher
{
    void OpenWindowsSettings();
    void OpenTaskManager();
    void OpenFileExplorer();
    void OpenFolder(string path);

    /// <summary>Opens a secure web page in the browser. Any other link is ignored.</summary>
    void OpenLink(Uri link);

    /// <summary>Whether the path is a program or a shortcut that exists on this computer.</summary>
    bool CanOpen(string path);

    /// <returns>Whether it can be opened, and it was.</returns>
    bool OpenApplication(string path);
}
