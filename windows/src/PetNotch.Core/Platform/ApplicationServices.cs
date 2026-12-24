namespace PetNotch.Core.Platform;

/// <summary>Actions on the application itself, for whoever has a button for them.</summary>
public interface IApplicationCommands
{
    /// <param name="page">Where to open it, or null for the last page.</param>
    void OpenSettings(string? page = null);
    void OpenLogs();
    void ToggleIsland();
    void Restart();
    void Exit();
}

/// <summary>Calls the attention of the user with a sound, and outside the island when it cannot be seen.</summary>
public interface IUserNotifier
{
    void Alert(string title, string message);
}

/// <summary>Small pieces of state that survive a restart, one file each.</summary>
public interface IStateStore
{
    /// <returns>Null when nothing was saved, or it cannot be read.</returns>
    T? Load<T>(string name) where T : class;
    void Save<T>(string name, T state) where T : class;
}
