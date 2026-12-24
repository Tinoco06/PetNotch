using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using PetNotch.Platform.Windows.Interop;
using Windows.Win32;
using Windows.Win32.UI.Input.KeyboardAndMouse;

namespace PetNotch.Platform.Windows.Input;

/// <summary>Reserves combinations through Windows, which only reports those: no other key is ever seen.</summary>
public sealed class HotkeyService : IHotkeyService, IDisposable
{
    private readonly MessageWindow _window;
    private readonly Dictionary<int, Action> _actions = [];
    private int _lastId;

    public HotkeyService(MessageWindow window)
    {
        _window = window;
        window.Received += OnMessage;
    }

    public IDisposable? Register(Hotkey hotkey, Action pressed)
    {
        var id = ++_lastId;
        // The modifiers of Core have the same values as those of Windows.
        var modifiers = (HOT_KEY_MODIFIERS)hotkey.Modifiers | HOT_KEY_MODIFIERS.MOD_NOREPEAT;
        if (!PInvoke.RegisterHotKey(_window.Window, id, modifiers, (uint)hotkey.VirtualKey)) return null;
        _actions[id] = pressed;
        return new Disposable(() => Release(id));
    }

    public void Dispose()
    {
        _window.Received -= OnMessage;
        foreach (var id in _actions.Keys.ToArray()) Release(id);
    }

    private void Release(int id)
    {
        if (_actions.Remove(id)) PInvoke.UnregisterHotKey(_window.Window, id);
    }

    private void OnMessage(WindowMessage message)
    {
        if (message.Id == PInvoke.WM_HOTKEY && _actions.TryGetValue((int)message.WParam, out var pressed)) pressed();
    }
}
