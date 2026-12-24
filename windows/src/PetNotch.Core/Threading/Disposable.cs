namespace PetNotch.Core.Threading;

/// <summary>Runs an action once, on the first disposal.</summary>
public sealed class Disposable(Action dispose) : IDisposable
{
    private Action? _dispose = dispose;

    public void Dispose() => Interlocked.Exchange(ref _dispose, null)?.Invoke();
}

/// <summary>Disposes everything it holds, last added first, and can be reused afterwards.</summary>
public sealed class DisposableBag : IDisposable
{
    private readonly Stack<IDisposable> _items = [];

    public void Add(IDisposable item) => _items.Push(item);

    public void Dispose()
    {
        while (_items.TryPop(out var item)) item.Dispose();
    }
}
