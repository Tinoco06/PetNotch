using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;

namespace PetNotch.Core.Island;

/// <summary>What the interface must show.</summary>
public sealed record IslandSnapshot(
    IslandState State, IslandState Target, IslandState Previous, int TransitionId, IslandEvent? Activity);

/// <summary>The single controller of the island. Modules and windows only talk to it.</summary>
public interface IIslandCoordinator
{
    IslandSnapshot Snapshot { get; }
    event Action<IslandSnapshot>? Changed;

    /// <summary>Safe from any thread, like the two withdrawals.</summary>
    void Post(IslandEvent item);
    void Withdraw(string id);
    void WithdrawModule(string moduleId);

    void PointerMoved(bool inside);
    void Open();
    void Close();
    void SetMinimized(bool minimized);

    /// <summary>Closes the panel, or removes the event on screen, or minimizes the island.</summary>
    void Dismiss();
    void CompleteTransition(int id);
}

public sealed class IslandCoordinator : IIslandCoordinator, IDisposable
{
    private readonly TimeProvider _time;
    private readonly IUiDispatcher _ui;
    private readonly IEventScheduler _scheduler;
    private readonly IslandStateMachine _machine = new();
    private readonly DisposableBag _subscriptions = new();
    private readonly Queue<Action> _changes = [];
    private readonly Alarm _alarm;
    private bool _isApplying;
    private IslandConditions _conditions = new() { IsEnabled = false };

    public IslandCoordinator(
        TimeProvider time, IUiDispatcher ui, IEventScheduler scheduler, ISettingsService settings,
        ISessionService session, IFullscreenDetector fullscreen, FocusMode focus)
    {
        (_time, _ui, _scheduler) = (time, ui, scheduler);
        Snapshot = Capture();
        _alarm = new Alarm(time, ui, () => Apply(() => { }));
        _subscriptions.Add(_alarm);
        _subscriptions.Add(settings.Watch(value => Apply(() => _conditions = _conditions with
        {
            IsEnabled = value.General.IsIslandEnabled,
            FullscreenBehavior = value.General.FullscreenBehavior,
            RestMode = value.Appearance.RestMode,
        })));
        _subscriptions.Add(session.Watch(value => Apply(() => _conditions = _conditions with { IsSessionActive = value.IsActive })));
        _subscriptions.Add(fullscreen.Watch(value => Apply(() => _conditions = _conditions with { IsFullscreen = value })));
        _subscriptions.Add(focus.Watch(value => Apply(() => _scheduler.MinimumPriority = value ? IslandPriority.High : IslandPriority.Low)));
    }

    public IslandSnapshot Snapshot { get; private set; }

    public event Action<IslandSnapshot>? Changed;

    public void Post(IslandEvent item) => _ui.Run(() => Apply(() => _scheduler.Post(item, Now)));
    public void Withdraw(string id) => _ui.Run(() => Apply(() => _scheduler.Withdraw(id, Now)));
    public void WithdrawModule(string moduleId) => _ui.Run(() => Apply(() => _scheduler.WithdrawModule(moduleId, Now)));

    public void PointerMoved(bool inside) => Apply(() => _machine.PointerMoved(inside, Now));

    public void Open() => Apply(() =>
    {
        _conditions = _conditions with { IsMinimized = false };
        _machine.Open();
    });

    public void Close() => Apply(_machine.Close);

    public void SetMinimized(bool minimized) => Apply(() =>
    {
        _conditions = _conditions with { IsMinimized = minimized };
        _machine.Close();
    });

    public void Dismiss()
    {
        if (_machine.Target.IsOpen()) Close();
        else if (_machine.Target is IslandState.TemporaryEvent or IslandState.PersistentActivity) Apply(() => _scheduler.Dismiss(Now));
        else if (_machine.Target.IsVisible()) SetMinimized(true);
    }

    public void CompleteTransition(int id) => Apply(() => _machine.CompleteTransition(id));

    public void Dispose() => _subscriptions.Dispose();

    private TimeSpan Now => _time.GetMonotonicNow();

    /// <summary>
    /// Every change goes through here. One made by a listener waits its turn, so all listeners see the
    /// same snapshots in the same order.
    /// </summary>
    private void Apply(Action change)
    {
        _changes.Enqueue(change);
        if (_isApplying) return;
        _isApplying = true;
        try
        {
            while (_changes.TryDequeue(out var next))
            {
                next();
                Settle();
            }
        }
        finally
        {
            _isApplying = false;
        }
    }

    private void Settle()
    {
        _scheduler.IsSeen = _conditions.CanBeSeen;
        _scheduler.Advance(Now);
        _machine.Advance(Now);
        _machine.Update(_conditions, _scheduler.Current);

        var due = new[] { _scheduler.NextDeadline, _machine.Deadline }.Min();
        _alarm.Set(due - Now);

        var snapshot = Capture();
        if (snapshot == Snapshot) return;
        Snapshot = snapshot;
        Changed?.Invoke(snapshot);
    }

    private IslandSnapshot Capture() =>
        new(_machine.State, _machine.Target, _machine.Previous, _machine.TransitionId, _scheduler.Current);
}
