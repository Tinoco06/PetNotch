using PetNotch.Core.Display;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using PetNotch.Platform.Windows.Interop;
using Windows.Win32;
using Windows.Win32.Foundation;
using Windows.Win32.Graphics.Gdi;
using Windows.Win32.UI.Accessibility;
using Windows.Win32.UI.Shell;
using Windows.Win32.UI.WindowsAndMessaging;

namespace PetNotch.Platform.Windows.Display;

/// <summary>
/// Looks at the active window from outside, when Windows says that it changed or moved. Nothing is
/// loaded into other processes, which games and their protections would rightly reject.
/// </summary>
public sealed class FullscreenDetector : StateSource<bool>, IFullscreenDetector
{
    private const uint Caption = (uint)WINDOW_STYLE.WS_CAPTION, Maximized = (uint)WINDOW_STYLE.WS_MAXIMIZE;

    /// <summary>The desktop, the task view, and the Start menu cover the monitor but are not applications.</summary>
    private static readonly HashSet<string> ShellClasses =
    [
        "Progman", "WorkerW", "Shell_TrayWnd", "XamlExplorerHostIslandWindow", "XamlExplorerHostIslandWindow_WASDK",
        "MultitaskingViewFrame", "ForegroundStaging", "Windows.UI.Core.CoreWindow",
    ];

    private readonly WINEVENTPROC _onEvent;
    private HWINEVENTHOOK _foregroundHook, _locationHook;
    private uint _followedThread;
    private HWND _observer;

    public FullscreenDetector(IUiDispatcher ui) : base(ui, false) => _onEvent = OnEvent;

    public void Observe(nint window)
    {
        _observer = (HWND)window;
        if (IsActive) Publish(Evaluate());
    }

    protected override bool Start()
    {
        _foregroundHook = Hook(PInvoke.EVENT_SYSTEM_FOREGROUND, 0);
        FollowForeground();
        return Evaluate();
    }

    protected override void Stop()
    {
        PInvoke.UnhookWinEvent(_foregroundHook);
        PInvoke.UnhookWinEvent(_locationHook);
        (_foregroundHook, _locationHook, _followedThread) = (default, default, 0);
    }

    /// <param name="isMaximizedWindow">Maximized with its title bar, which covers the monitor when the taskbar hides itself.</param>
    internal static bool Covers(PixelRect window, PixelRect monitor, bool isMaximizedWindow) => !isMaximizedWindow && window.Contains(monitor);

    private void OnEvent(HWINEVENTHOOK hook, uint id, HWND window, int objectId, int childId, uint thread, uint time)
    {
        if (id == PInvoke.EVENT_SYSTEM_FOREGROUND) FollowForeground();
        else if (objectId != (int)OBJECT_IDENTIFIER.OBJID_WINDOW || window != PInvoke.GetForegroundWindow()) return;
        Publish(Evaluate());
    }

    /// <summary>A browser goes full screen without changing window, so the active one is followed as it moves.</summary>
    private void FollowForeground()
    {
        var thread = PInvoke.GetWindowThreadProcessId(PInvoke.GetForegroundWindow());
        if (thread == _followedThread) return;
        if (!_locationHook.IsNull) PInvoke.UnhookWinEvent(_locationHook);
        _followedThread = thread;
        _locationHook = thread == 0 ? default : Hook(PInvoke.EVENT_OBJECT_LOCATIONCHANGE, thread);
    }

    private HWINEVENTHOOK Hook(uint id, uint thread) =>
        PInvoke.SetWinEventHook(id, id, default(HMODULE), _onEvent, 0, thread, PInvoke.WINEVENT_OUTOFCONTEXT);

    private bool Evaluate() => IsFullscreen(PInvoke.GetForegroundWindow(), _observer);

    /// <param name="observer">The island. With very large text it can cover its own monitor, and it must not hide from itself.</param>
    internal static bool IsFullscreen(HWND window, HWND observer)
    {
        if (window.IsNull || observer.IsNull || window == observer) return false;
        var monitor = PInvoke.MonitorFromWindow(observer, MONITOR_FROM_FLAGS.MONITOR_DEFAULTTOPRIMARY);
        if (PInvoke.MonitorFromWindow(window, MONITOR_FROM_FLAGS.MONITOR_DEFAULTTONULL) != monitor || !IsApplication(window)) return false;
        return IsPresenting() || CoversMonitor(window, monitor);
    }

    private static bool IsApplication(HWND window)
    {
        Span<char> name = stackalloc char[64];
        var length = PInvoke.GetClassName(window, name);
        return !ShellClasses.Contains(name[..length].ToString()) && window.IsOnScreen();
    }

    private static bool IsPresenting() => PInvoke.SHQueryUserNotificationState(out var state).Succeeded
        && state is QUERY_USER_NOTIFICATION_STATE.QUNS_RUNNING_D3D_FULL_SCREEN or QUERY_USER_NOTIFICATION_STATE.QUNS_PRESENTATION_MODE;

    private static unsafe bool CoversMonitor(HWND window, HMONITOR monitor)
    {
        var info = new MONITORINFO { cbSize = (uint)sizeof(MONITORINFO) };
        if (!PInvoke.GetMonitorInfo(monitor, ref info) || !PInvoke.GetWindowRect(window, out var bounds)) return false;
        var style = (uint)PInvoke.GetWindowLong(window, WINDOW_LONG_PTR_INDEX.GWL_STYLE);
        return Covers(bounds.ToPixels(), info.rcMonitor.ToPixels(), (style & Maximized) != 0 && (style & Caption) == Caption);
    }
}
