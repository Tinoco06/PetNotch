using Windows.Win32;
using Windows.Win32.Foundation;
using Windows.Win32.Graphics.Dwm;
using Windows.Win32.UI.WindowsAndMessaging;

namespace PetNotch.Platform.Windows.Interop;

/// <summary>What can be known from outside about the window of any program.</summary>
internal static class WindowExtensions
{
    /// <summary>Those of other virtual desktops, and of applications that sleep, say that they are visible, but Windows cloaks them.</summary>
    public static unsafe bool IsOnScreen(this HWND window)
    {
        var cloaked = 0;
        PInvoke.DwmGetWindowAttribute(window, DWMWINDOWATTRIBUTE.DWMWA_CLOAKED, &cloaked, sizeof(int));
        return cloaked == 0 && PInvoke.IsWindowVisible(window);
    }

    /// <summary>Whether what the user types there would arrive somewhere.</summary>
    public static bool CanBeUsed(this HWND window) =>
        window.IsOnScreen() && PInvoke.IsWindowEnabled(window) && !PInvoke.IsIconic(window) && !window.Has(WINDOW_EX_STYLE.WS_EX_NOACTIVATE);

    /// <summary>Whether it has any of these styles.</summary>
    public static bool Has(this HWND window, WINDOW_EX_STYLE styles) =>
        ((WINDOW_EX_STYLE)PInvoke.GetWindowLong(window, WINDOW_LONG_PTR_INDEX.GWL_EXSTYLE) & styles) != 0;
}
