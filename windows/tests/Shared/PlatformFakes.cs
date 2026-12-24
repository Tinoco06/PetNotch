using PetNotch.Core.Island;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;

namespace PetNotch.Tests;

internal sealed class FakePower(PowerState state) : FakeSource<PowerState>(state), IPowerService;

internal sealed class FakeNetwork() : FakeSource<NetworkState?>(null), INetworkService;

internal sealed class FakeBluetooth() : FakeSource<EquatableList<BluetoothDeviceInfo>?>(null), IBluetoothService
{
    public int Refreshes { get; private set; }
    public void Refresh() => Refreshes++;
}

internal sealed class FakePerformance() : FakeSource<PerformanceSample?>(null), IPerformanceService;

internal sealed class FakeAudio(AudioState? state) : FakeSource<AudioState?>(state), IAudioService
{
    public void SetLevel(double level) => Set(Current! with { Level = level });
    public void SetMuted(bool muted) => Set(Current! with { IsMuted = muted });
}

internal sealed class FakeMedia() : FakeSource<MediaState>(MediaState.Empty), IMediaService
{
    public List<string> Calls { get; } = [];

    public Task TogglePlaybackAsync(string sessionId) => Record($"toggle {sessionId}");
    public Task SkipPreviousAsync(string sessionId) => Record($"previous {sessionId}");
    public Task SkipNextAsync(string sessionId) => Record($"next {sessionId}");
    public Task SeekAsync(string sessionId, TimeSpan position) => Record($"seek {sessionId} {position.TotalSeconds}");

    private Task Record(string call)
    {
        Calls.Add(call);
        return Task.CompletedTask;
    }
}

internal sealed class FakeFullscreen() : FakeSource<bool>(false), IFullscreenDetector
{
    public int Observations { get; private set; }
    public void Observe(nint window) => Observations++;
}

internal sealed class FakeSession() : FakeSource<SessionState>(new(true, 0)), ISessionService
{
    public event Action? ClockChanged;
    public void ChangeClock() => ClockChanged?.Invoke();
}

internal sealed class MemoryStore : IStateStore
{
    private readonly Dictionary<string, object> _states = [];

    public T? Load<T>(string name) where T : class => (T?)_states.GetValueOrDefault(name);
    public void Save<T>(string name, T state) where T : class => _states[name] = state;
}

internal sealed class RecordingNotifier : IUserNotifier
{
    public List<string> Alerts { get; } = [];
    public void Alert(string title, string message) => Alerts.Add($"{title}|{message}");
}

/// <summary>Separates the wall clock from the monotonic one, as sleeping or changing the time does.</summary>
internal sealed class ShiftedClock(TimeProvider inner) : TimeProvider
{
    public TimeSpan Shift { get; set; }
    public override TimeZoneInfo LocalTimeZone => inner.LocalTimeZone;
    public override long TimestampFrequency => inner.TimestampFrequency;
    public override DateTimeOffset GetUtcNow() => inner.GetUtcNow() + Shift;
    public override long GetTimestamp() => inner.GetTimestamp();
    public override ITimer CreateTimer(TimerCallback callback, object? state, TimeSpan dueTime, TimeSpan period) =>
        inner.CreateTimer(callback, state, dueTime, period);
}

internal sealed class FakeApplication : IApplicationCommands
{
    public List<string> Calls { get; } = [];
    public void OpenSettings(string? page = null) => Calls.Add($"settings {page}");
    public void OpenLogs() => Calls.Add("logs");
    public void ToggleIsland() => Calls.Add("toggle");
    public void Restart() => Calls.Add("restart");
    public void Exit() => Calls.Add("exit");
}

internal sealed class FakeLauncher : ILauncher
{
    public List<string> Opened { get; } = [];
    public void OpenWindowsSettings() => Opened.Add("settings");
    public void OpenTaskManager() => Opened.Add("tasks");
    public void OpenFileExplorer() => Opened.Add("files");
    public void OpenFolder(string path) => Opened.Add(path);
    public void OpenLink(Uri link) => Opened.Add(link.ToString());

    public bool CanOpen(string path) => path != "missing.exe";

    public bool OpenApplication(string path)
    {
        if (!CanOpen(path)) return false;
        Opened.Add(path);
        return true;
    }
}

/// <summary>Remembers what it was asked. The test decides what it shows.</summary>
internal sealed class FakeIsland : IIslandCoordinator
{
    public List<IslandEvent> Posted { get; } = [];
    public List<string> Calls { get; } = [];

    public IslandSnapshot Snapshot { get; private set; } = new(IslandState.Compact, IslandState.Compact, IslandState.Hidden, 0, null);
    public event Action<IslandSnapshot>? Changed;

    public void Show(IslandState state, IslandEvent? activity = null)
    {
        Snapshot = new(state, state, Snapshot.State, Snapshot.TransitionId + 1, activity);
        Changed?.Invoke(Snapshot);
    }

    public void Post(IslandEvent item) => Posted.Add(item);
    public void Withdraw(string id) => Calls.Add($"withdraw {id}");
    public void WithdrawModule(string moduleId) => Calls.Add($"withdraw module {moduleId}");
    public void PointerMoved(bool inside) => Calls.Add($"pointer {inside}");
    public void Open() => Calls.Add("open");
    public void Close() => Calls.Add("close");
    public void SetMinimized(bool minimized) => Calls.Add($"minimized {minimized}");
    public void Dismiss() => Calls.Add("dismiss");
    public void CompleteTransition(int id) => Calls.Add($"complete {id}");
}

/// <summary>Windows with some combinations already in use by others.</summary>
internal sealed class FakeHotkeys(params string[] taken) : IHotkeyService
{
    public Dictionary<string, Action> Registered { get; } = [];

    public IDisposable? Register(Hotkey hotkey, Action pressed)
    {
        var keys = hotkey.ToString();
        return !taken.Contains(keys) && Registered.TryAdd(keys, pressed) ? new Disposable(() => Registered.Remove(keys)) : null;
    }
}
