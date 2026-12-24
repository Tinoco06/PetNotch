namespace PetNotch.Core.Platform;

/// <summary>Icon in the notification area. It comes back by itself if Explorer restarts.</summary>
public interface ITrayIcon : IDisposable
{
    event Action? Activated;
    event Action? MenuRequested;

    void Show(string tooltip);
    void Hide();

    /// <summary>Shows a Windows notification, for when the island cannot be seen.</summary>
    void Notify(string title, string message);
}
