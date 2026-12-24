using PetNotch.Core.Island;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;

namespace PetNotch.App;

public sealed class UserNotifier(ISettingsService settings, IIslandCoordinator island, ISystemSounds sounds, ITrayIcon tray) : IUserNotifier
{
    public void Alert(string title, string message)
    {
        var preferences = settings.Current.Productivity;
        if (preferences.PlaysSound) sounds.PlayAlert();
        if (preferences.NotifiesWhenHidden && !island.Snapshot.Target.IsVisible()) tray.Notify(title, message);
    }
}
