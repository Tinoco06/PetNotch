using System.Diagnostics;
using System.IO;
using System.Windows;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Infrastructure.Storage;
using PetNotch.UI.Settings;

namespace PetNotch.App;

public sealed class ApplicationCommands(
    ISettingsService settings, ILauncher launcher, AppPaths paths, StartupOptions options, Func<SettingsWindow> createSettings) : IApplicationCommands
{
    private SettingsWindow? _window;

    public void OpenSettings(string? page = null)
    {
        if (_window is null)
        {
            _window = createSettings();
            _window.Closed += (_, _) => _window = null;
        }
        _window.Open(page);
    }

    public void OpenLogs()
    {
        // The log creates it with its first error, and there may have been none.
        Directory.CreateDirectory(paths.Logs);
        launcher.OpenFolder(paths.Logs);
    }

    public void ToggleIsland() => settings.Update(current => current with
    {
        General = current.General with { IsIslandEnabled = !current.General.IsIslandEnabled },
    });

    public void Restart()
    {
        using var next = Process.Start(Environment.ProcessPath!, options.ForNextCopy());
        Exit();
    }

    public void Exit() => Application.Current.Shutdown();
}
