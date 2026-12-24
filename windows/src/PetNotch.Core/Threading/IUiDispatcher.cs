namespace PetNotch.Core.Threading;

/// <summary>The thread that owns the interface and all island logic.</summary>
public interface IUiDispatcher
{
    bool CheckAccess();
    void Post(Action action);
}

public static class UiDispatcherExtensions
{
    /// <summary>Runs now when already on the UI thread, otherwise queues.</summary>
    public static void Run(this IUiDispatcher dispatcher, Action action)
    {
        if (dispatcher.CheckAccess()) action();
        else dispatcher.Post(action);
    }
}
