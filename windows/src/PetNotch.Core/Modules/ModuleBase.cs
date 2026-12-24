using PetNotch.Core.Threading;

namespace PetNotch.Core.Modules;

/// <summary>Takes care of the life cycle. A module only declares what it watches.</summary>
public abstract class ModuleBase(ModuleDescriptor descriptor) : IIslandModule
{
    private readonly DisposableBag _subscriptions = new();
    private readonly List<Alarm> _alarms = [];
    private bool _isRunning;

    public ModuleDescriptor Descriptor { get; } = descriptor;
    public event Action? Changed;
    public virtual Glance? Glance => null;
    public virtual object? Ambient => null;
    public virtual object? Panel => null;

    protected IModuleContext Context { get; private set; } = null!;

    public void Initialize(IModuleContext context) => Context = context;
    public void Start() => Resume();
    public void Suspend() => Stop();

    public void Resume()
    {
        if (_isRunning) return;
        _isRunning = true;
        OnStart();
    }

    public void Stop()
    {
        if (!_isRunning) return;
        _isRunning = false;
        _subscriptions.Dispose();
        foreach (var alarm in _alarms) alarm.Set(null);
        OnStop();
    }

    public virtual void SetPanelVisible(bool isVisible) { }

    public void Dispose()
    {
        Stop();
        foreach (var alarm in _alarms) alarm.Dispose();
        GC.SuppressFinalize(this);
    }

    protected abstract void OnStart();
    protected virtual void OnStop() { }

    /// <summary>Handles the current value and its changes until the module stops.</summary>
    protected void Watch<T>(IStateSource<T> source, Action<T> handler)
    {
        void Handle(T value)
        {
            handler(value);
            NotifyChanged();
        }

        Own(source.Subscribe(value => Context.Run(() => Handle(value))));
        Handle(source.Current);
    }

    /// <summary>Handles only the changes, with the value before each one.</summary>
    protected void WatchChanges<T>(IStateSource<T> source, Action<T, T> handler)
    {
        var previous = default(T)!;
        Own(source.Subscribe(value => Context.Run(() =>
        {
            var last = previous;
            previous = value;
            handler(last, value);
            NotifyChanged();
        })));
        previous = source.Current;
    }

    /// <summary>Handles an event until the module stops.</summary>
    protected void Listen(Action<Action> add, Action<Action> remove, Action handler)
    {
        void Handle() => Context.Run(handler);
        add(Handle);
        Own(new Disposable(() => remove(Handle)));
    }

    /// <summary>Only for changes that come from somewhere the module does not watch.</summary>
    protected void NotifyChanged() => Changed?.Invoke();

    /// <summary>Disposes something when the module stops.</summary>
    protected void Own(IDisposable resource) => _subscriptions.Add(resource);

    /// <summary>An alarm that is off while the module is stopped.</summary>
    protected Alarm NewAlarm(TimeProvider time, IUiDispatcher ui, Action ring)
    {
        var alarm = new Alarm(time, ui, () => Context.Run(ring));
        _alarms.Add(alarm);
        return alarm;
    }
}
