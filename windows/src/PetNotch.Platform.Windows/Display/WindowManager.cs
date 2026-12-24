using System.Runtime.InteropServices;
using Microsoft.Extensions.Logging;
using PetNotch.Core.Display;
using PetNotch.Core.Platform;
using PetNotch.Platform.Windows.Interop;
using Windows.Win32;
using Windows.Win32.Foundation;
using Windows.Win32.Graphics.Dwm;
using Windows.Win32.UI.WindowsAndMessaging;

namespace PetNotch.Platform.Windows.Display;

public sealed partial class WindowManager(ILogger<WindowManager> logger) : IWindowManager
{
    private const uint AnyProcess = uint.MaxValue, DefaultColor = uint.MaxValue;
    private static readonly HWND AboveAll = (HWND)(-1);

    private HWND _previousWindow;

    public unsafe void AttachOverlay(nint window, bool isClickThrough)
    {
        var overlay = (HWND)window;
        ChangeStyle(
            overlay,
            add: WINDOW_EX_STYLE.WS_EX_TOOLWINDOW | WINDOW_EX_STYLE.WS_EX_NOACTIVATE | (isClickThrough ? WINDOW_EX_STYLE.WS_EX_TRANSPARENT : 0),
            remove: WINDOW_EX_STYLE.WS_EX_APPWINDOW);

        // It can cover the whole monitor, but it is never an application in full screen.
        fixed (char* name = "NonRudeHWND") PInvoke.SetProp(overlay, name, (HANDLE)(nint)1);
    }

    public unsafe nint OnOverlayMessage(nint window, int message, nint wParam, nint lParam, ref bool isHandled)
    {
        if (message == PInvoke.WM_GETMINMAXINFO) ((MINMAXINFO*)lParam)->ptMaxTrackSize = new(short.MaxValue, short.MaxValue);
        return 0;
    }

    public void Place(nint window, PixelRect bounds)
    {
        var isPlaced = PInvoke.SetWindowPos(
            (HWND)window, AboveAll, bounds.X, bounds.Y, bounds.Width, bounds.Height, SET_WINDOW_POS_FLAGS.SWP_NOACTIVATE | SET_WINDOW_POS_FLAGS.SWP_NOOWNERZORDER);
        if (!isPlaced) LogNotPlaced(logger, Marshal.GetLastPInvokeError());
    }

    public void SetKeyboardAccess(nint window, bool allowed)
    {
        var overlay = (HWND)window;
        if (allowed)
        {
            _previousWindow = PInvoke.GetForegroundWindow();
            ChangeStyle(overlay, add: 0, remove: WINDOW_EX_STYLE.WS_EX_NOACTIVATE);
            PInvoke.SetForegroundWindow(overlay);
            return;
        }
        var hadKeyboard = PInvoke.GetForegroundWindow() == overlay;
        ChangeStyle(overlay, add: WINDOW_EX_STYLE.WS_EX_NOACTIVATE, remove: 0);
        // If the user has moved to another window meanwhile, that is where they want to be.
        if (hadKeyboard) PInvoke.SetForegroundWindow(_previousWindow.CanBeUsed() ? _previousWindow : FindFrontApplication());
    }

    public void Activate(nint window) => PInvoke.SetForegroundWindow((HWND)window);

    /// <remarks>Windows 10 ignores the color, and only paints the title bar dark or light.</remarks>
    public unsafe void SetTitleBar(nint window, bool isDark, RgbColor? background)
    {
        BOOL dark = isDark;
        var color = background is { } value ? (uint)(value.R | value.G << 8 | value.B << 16) : DefaultColor;
        PInvoke.DwmSetWindowAttribute((HWND)window, DWMWINDOWATTRIBUTE.DWMWA_USE_IMMERSIVE_DARK_MODE, &dark, (uint)sizeof(BOOL));
        PInvoke.DwmSetWindowAttribute((HWND)window, DWMWINDOWATTRIBUTE.DWMWA_CAPTION_COLOR, &color, sizeof(uint));
    }

    /// <summary>Lets the copy that is already running come to the front, which only the program just started by the user can do.</summary>
    public static void ShareForeground() => PInvoke.AllowSetForegroundWindow(AnyProcess);

    /// <summary>The first one that is not a palette or a drawing over the others, or the desktop if there is none.</summary>
    internal static HWND FindFrontApplication()
    {
        var application = PInvoke.GetShellWindow();
        // From front to back.
        PInvoke.EnumWindows((window, _) =>
        {
            if (!window.CanBeUsed() || window.Has(WINDOW_EX_STYLE.WS_EX_TOOLWINDOW | WINDOW_EX_STYLE.WS_EX_TRANSPARENT)) return true;
            application = window;
            return false;
        }, 0);
        return application;
    }

    private static void ChangeStyle(HWND window, WINDOW_EX_STYLE add, WINDOW_EX_STYLE remove)
    {
        var style = (WINDOW_EX_STYLE)PInvoke.GetWindowLong(window, WINDOW_LONG_PTR_INDEX.GWL_EXSTYLE);
        _ = PInvoke.SetWindowLong(window, WINDOW_LONG_PTR_INDEX.GWL_EXSTYLE, (int)((style | add) & ~remove));
    }

    [LoggerMessage(LogLevel.Warning, "Windows did not place a window (error {Code})")]
    private static partial void LogNotPlaced(ILogger logger, int code);
}
