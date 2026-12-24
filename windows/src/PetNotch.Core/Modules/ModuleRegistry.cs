using Microsoft.Extensions.Logging;
using PetNotch.Core.Island;
using PetNotch.Core.Settings;

namespace PetNotch.Core.Modules;

public enum ModuleStatus { Stopped, Running, Failed }

/// <summary>Starts and stops modules as the user chooses. One that fails does not affect the others.</summary>
public sealed partial class ModuleRegistry : IDisposable
{
    private readonly Dictionary<string, Entry> _entries;
    private readonly IIslandCoordinator _island;
    private readonly ISettingsService _settings;
    private readonly ILogger<ModuleRegistry> _logger;
    private readonly IDisposable _subscription;
    private bool _isActive;

    public ModuleRegistry(
        IEnumerable<IIslandModule> modules, IIslandCoordinator island, ISettingsService settings, ILogger<ModuleRegistry> logger)
    {
        (_island, _settings, _logger) = (island, settings, logger);
        _entries = modules.OrderBy(module => (module.Descriptor.Page, module.Descriptor.Order))
            .ToDictionary(module => module.Descriptor.Id, module => new Entry(this, module));
        _subscription = settings.Subscribe(_ => Apply());
    }

    /// <summary>A module started, stopped, or failed.</summary>
    public event Action? Changed;

    /// <summary>All known modules, in panel order.</summary>
    public IEnumerable<IIslandModule> Modules => _entries.Values.Select(entry => entry.Module);
    public IEnumerable<IIslandModule> Running => _entries.Values.Where(entry => entry.Status == ModuleStatus.Running).Select(entry => entry.Module);
    public bool IsPaused { get; private set; }

    public ModuleStatus StatusOf(string id) => _entries[id].Status;

    public bool IsEnabled(ModuleDescriptor descriptor) => _settings.Current.Module(descriptor.Id).IsEnabled ?? descriptor.IsEnabledByDefault;

    public void StartEnabled()
    {
        _isActive = true;
        Apply();
    }

    public void SetPaused(bool isPaused)
    {
        IsPaused = isPaused;
        foreach (var entry in _entries.Values.Where(entry => entry.Status == ModuleStatus.Running))
        {
            Guard(entry, isPaused ? entry.Module.Suspend : entry.IsStarted ? entry.Module.Resume : entry.Start);
            if (isPaused) entry.RemoveAll();
        }
        Changed?.Invoke();
    }

    public void Dispose()
    {
        _subscription.Dispose();
        _isActive = false;
        foreach (var entry in _entries.Values) Guard(entry, entry.Module.Dispose);
    }

    private void Apply()
    {
        if (!_isActive) return;
        var changed = false;
        foreach (var entry in _entries.Values)
        {
            var shouldRun = IsEnabled(entry.Module.Descriptor);
            if (shouldRun == (entry.Status != ModuleStatus.Stopped)) continue;
            if (shouldRun) Start(entry);
            else Stop(entry);
            changed = true;
        }
        if (changed) Changed?.Invoke();
    }

    private void Start(Entry entry)
    {
        entry.Status = ModuleStatus.Running;
        Guard(entry, () =>
        {
            entry.Initialize();
            if (!IsPaused) entry.Start();
        });
    }

    private void Stop(Entry entry)
    {
        Guard(entry, entry.Stop);
        entry.Status = ModuleStatus.Stopped;
        entry.RemoveAll();
    }

    /// <summary>The boundary where the failure of one module is contained.</summary>
    private void Guard(Entry entry, Action action)
    {
        try
        {
            action();
        }
        catch (Exception error)
        {
            LogFailure(_logger, entry.Module.Descriptor.Id, entry.Module.Descriptor.Version, error);
            var isFirst = entry.Status != ModuleStatus.Failed;
            entry.Status = ModuleStatus.Failed;
            // Whatever it had already taken is released. If that fails too, nothing else can be done.
            if (isFirst) Guard(entry, entry.Stop);
            entry.RemoveAll();
        }
    }

    [LoggerMessage(LogLevel.Error, "Module {Id} {Version} failed and was turned off")]
    private static partial void LogFailure(ILogger logger, string id, Version version, Exception error);

    /// <summary>A module, how it is doing, and the only door it has to the rest.</summary>
    private sealed class Entry(ModuleRegistry registry, IIslandModule module) : IModuleContext
    {
        private readonly ModuleDescriptor _descriptor = module.Descriptor;
        private bool _isInitialized;

        public IIslandModule Module { get; } = module;
        public ModuleStatus Status { get; set; }

        /// <summary>False for a module turned on while everything was paused.</summary>
        public bool IsStarted { get; private set; }

        private ModuleSettings Chosen => registry._settings.Current.Module(_descriptor.Id);
        private IslandPriority Priority => Chosen.Priority ?? _descriptor.Priority;

        public void Initialize()
        {
            if (_isInitialized) return;
            Module.Initialize(this);
            _isInitialized = true;
        }

        public void Start()
        {
            IsStarted = true;
            Module.Start();
        }

        public void Stop()
        {
            IsStarted = false;
            Module.Stop();
        }

        public void Run(Action action)
        {
            if (Status != ModuleStatus.Running) return;
            registry.Guard(this, action);
            if (Status == ModuleStatus.Failed) registry.Changed?.Invoke();
        }

        public void Show(string key, object content, IslandPriority? priority = null)
        {
            var duration = Chosen.DisplaySeconds is { } seconds ? TimeSpan.FromSeconds(seconds) : _descriptor.DisplayTime;
            Post(key, content, (IslandPriority)Math.Max((int)Priority, (int)(priority ?? 0)), duration);
        }

        public void Pin(string key, object content) => Post(key, content, Priority, null);
        public void Remove(string key) => registry._island.Withdraw(Qualify(key));
        public void RemoveAll() => registry._island.WithdrawModule(_descriptor.Id);

        private void Post(string key, object content, IslandPriority priority, TimeSpan? duration)
        {
            if (Status == ModuleStatus.Running) registry._island.Post(new(Qualify(key), _descriptor.Id, priority, content, duration));
        }

        private string Qualify(string key) => $"{_descriptor.Id}.{key}";
    }
}
