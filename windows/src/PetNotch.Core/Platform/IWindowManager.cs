using PetNotch.Core.Display;

namespace PetNotch.Core.Platform;

/// <summary>What Windows has to be told about our windows, beyond what WPF does.</summary>
public interface IWindowManager
{
    /// <summary>
    /// Keeps the window on top, out of the taskbar and Alt+Tab, and unable to take the focus.
    /// </summary>
    /// <param name="isClickThrough">Whether the mouse ignores the window completely.</param>
    void AttachOverlay(nint window, bool isClickThrough);

    /// <summary>
    /// Lets an overlay be larger than the desktop, which very large text on a small screen needs. It is a hook
    /// for the messages of the window, because WPF has to hear the answer too.
    /// </summary>
    nint OnOverlayMessage(nint window, int message, nint wParam, nint lParam, ref bool isHandled);

    /// <summary>Moves the window without activating it, and puts it back above other topmost windows.</summary>
    void Place(nint window, PixelRect bounds);

    /// <summary>
    /// Lets the window take the keyboard, or returns it to the one that had it. If that one can no longer
    /// be used, because it closed for example, it goes to the application in front.
    /// </summary>
    void SetKeyboardAccess(nint window, bool allowed);

    /// <summary>Brings a normal window, or a menu, in front of other applications.</summary>
    void Activate(nint window);

    /// <summary>Paints the title bar like the window.</summary>
    /// <param name="background">Null leaves the color of Windows.</param>
    void SetTitleBar(nint window, bool isDark, RgbColor? background);
}
