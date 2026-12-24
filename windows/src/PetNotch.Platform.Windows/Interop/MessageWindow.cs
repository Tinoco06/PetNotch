using System.ComponentModel;
using System.Runtime.ExceptionServices;
using System.Runtime.InteropServices;
using PetNotch.Core.Threading;
using Windows.Win32;
using Windows.Win32.Foundation;
using Windows.Win32.System.Power;
using Windows.Win32.UI.WindowsAndMessaging;

namespace PetNotch.Platform.Windows.Interop;

public readonly record struct WindowMessage(uint Id, nuint WParam, nint LParam);

/// <summary>
/// A window nobody sees, for everything Windows only tells to windows. It is not a message-only
/// window because those miss the broadcasts about monitors, power, and Explorer.
/// </summary>
public sealed unsafe class MessageWindow : IDisposable
{
    private static int _instances;

    /// <summary>Each window has its own class, because a class keeps the procedure it was registered with.</summary>
    private readonly string _className = $"PetNotch.Messages.{Interlocked.Increment(ref _instances)}";

    /// <summary>Kept in a field so it lives as long as the window that calls it.</summary>
    private readonly WNDPROC _procedure;
    private readonly IUiDispatcher _ui;

    public MessageWindow(IUiDispatcher ui)
    {
        (_ui, _procedure) = (ui, Process);
        fixed (char* name = _className)
        {
            var definition = new WNDCLASSEXW { cbSize = (uint)Marshal.SizeOf<WNDCLASSEXW>(), lpfnWndProc = _procedure, lpszClassName = name };
            _ = PInvoke.RegisterClassEx(definition);
        }
        Window = PInvoke.CreateWindowEx(
            WINDOW_EX_STYLE.WS_EX_TOOLWINDOW | WINDOW_EX_STYLE.WS_EX_NOACTIVATE, _className, "PetNotch", WINDOW_STYLE.WS_POPUP, 0, 0, 0, 0, default, null, null);
        if (Window.IsNull) throw new Win32Exception();
    }

    public event Action<WindowMessage>? Received;

    internal HWND Window { get; }

    /// <summary>Asks for <c>WM_POWERBROADCAST</c> when a power setting changes, and once right away.</summary>
    internal IDisposable WatchPowerSetting(Guid setting)
    {
        var registration = PInvoke.RegisterPowerSettingNotification((HANDLE)Window.Value, &setting, REGISTER_NOTIFICATION_FLAGS.DEVICE_NOTIFY_WINDOW_HANDLE);
        return new Disposable(() => PInvoke.UnregisterPowerSettingNotification(registration));
    }

    /// <summary>The number that arrives with a power setting change, if that is what the message is about.</summary>
    internal static int? ReadPowerSetting(WindowMessage message, Guid setting)
    {
        if (message is not { Id: PInvoke.WM_POWERBROADCAST, WParam: PInvoke.PBT_POWERSETTINGCHANGE }) return null;
        var change = (POWERBROADCAST_SETTING*)message.LParam;
        return change->PowerSetting == setting && change->DataLength >= sizeof(int) ? *(int*)&change->Data : null;
    }

    public void Dispose()
    {
        PInvoke.DestroyWindow(Window);
        PInvoke.UnregisterClass(_className, null);
    }

    private LRESULT Process(HWND window, uint id, WPARAM wParam, LPARAM lParam)
    {
        try
        {
            Received?.Invoke(new(id, wParam, lParam));
        }
        catch (Exception error)
        {
            // An exception cannot cross native code, so it continues from the dispatcher.
            _ui.Post(() => ExceptionDispatchInfo.Throw(error));
        }
        return PInvoke.DefWindowProc(window, id, wParam, lParam);
    }
}
