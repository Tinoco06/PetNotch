using Microsoft.Win32;
using PetNotch.Core.Platform;

namespace PetNotch.Platform.Windows.Shell;

/// <summary>Uses the list of the current user, which Task Manager also shows and which needs no privileges.</summary>
/// <param name="command">What Windows runs when the user signs in.</param>
/// <param name="root">Another place, for tests that must not change the list of the user.</param>
public sealed class StartupService(string command, string root = @"Software\Microsoft\Windows\CurrentVersion") : IStartupService
{
    /// <summary>The uninstaller removes the same value.</summary>
    private const string Name = "PetNotch";

    private readonly string _list = $@"{root}\Run";

    /// <summary>Where Task Manager and Windows Settings remember what the user turned off there.</summary>
    private readonly string _decisions = $@"{root}\Explorer\StartupApproved\Run";

    public bool IsEnabled
    {
        get
        {
            using var list = Registry.CurrentUser.OpenSubKey(_list);
            using var decisions = Registry.CurrentUser.OpenSubKey(_decisions);
            var isTurnedOff = decisions?.GetValue(Name) is byte[] { Length: > 0 } decision && decision[0] % 2 == 1;
            return list?.GetValue(Name) is string && !isTurnedOff;
        }
        set
        {
            using var list = Registry.CurrentUser.CreateSubKey(_list);
            if (value) list.SetValue(Name, command);
            else list.DeleteValue(Name, throwOnMissingValue: false);
            using var decisions = Registry.CurrentUser.OpenSubKey(_decisions, writable: true);
            decisions?.DeleteValue(Name, throwOnMissingValue: false);
        }
    }
}
