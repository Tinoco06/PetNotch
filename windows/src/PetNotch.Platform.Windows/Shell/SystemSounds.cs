using PetNotch.Core.Platform;
using Windows.Win32;
using Windows.Win32.UI.WindowsAndMessaging;

namespace PetNotch.Platform.Windows.Shell;

public sealed class SystemSounds : ISystemSounds
{
    public void PlayAlert() => PInvoke.MessageBeep(MESSAGEBOX_STYLE.MB_ICONASTERISK);
}
