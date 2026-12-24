namespace PetNotch.Core.Threading;

/// <summary>
/// A value that changes over time. Handlers run on the UI thread, only when the value differs, and
/// the source listens to the system only while someone is subscribed.
/// </summary>
public interface IStateSource<out T>
{
    T Current { get; }

    /// <summary>Dispose the result to stop receiving changes.</summary>
    IDisposable Subscribe(Action<T> handler);
}

public static class StateSourceExtensions
{
    /// <summary>Subscribes and handles the current value right away.</summary>
    public static IDisposable Watch<T>(this IStateSource<T> source, Action<T> handler)
    {
        var subscription = source.Subscribe(handler);
        try
        {
            handler(source.Current);
            return subscription;
        }
        catch
        {
            subscription.Dispose();
            throw;
        }
    }
}

/// <summary>Base for state read from the system.</summary>
public abstract class StateSource<T>(IUiDispatcher ui, T initial) : IStateSource<T>, IDisposable
{
    private readonly List<Action<T>> _handlers = [];

    public T Current { get; private set; } = initial;

    protected IUiDispatcher Ui { get; } = ui;
    protected bool IsActive => _handlers.Count > 0;

    public IDisposable Subscribe(Action<T> handler)
    {
        if (!IsActive) Current = Start();
        _handlers.Add(handler);
        return new Disposable(() =>
        {
            if (_handlers.Remove(handler) && _handlers.Count == 0) Stop();
        });
    }

    public void Dispose()
    {
        Dispose(true);
        GC.SuppressFinalize(this);
    }

    /// <summary>Begins listening and returns the value at that moment.</summary>
    protected abstract T Start();

    /// <summary>Releases everything <see cref="Start"/> acquired.</summary>
    protected abstract void Stop();

    /// <summary>Reports a new value. Safe from any thread.</summary>
    protected void Publish(T value) => Ui.Run(() =>
    {
        if (EqualityComparer<T>.Default.Equals(Current, value)) return;
        Current = value;
        foreach (var handler in _handlers.ToArray()) handler(value);
    });

    protected virtual void Dispose(bool disposing)
    {
        if (!disposing || !IsActive) return;
        _handlers.Clear();
        Stop();
    }
}

/// <summary>State owned by the application itself.</summary>
public class StateValue<T>(IUiDispatcher ui, T initial) : StateSource<T>(ui, initial)
{
    public T Value
    {
        get => Current;
        set => Publish(value);
    }

    protected override T Start() => Current;
    protected override void Stop() { }
}
