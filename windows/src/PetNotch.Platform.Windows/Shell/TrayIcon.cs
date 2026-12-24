using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using PetNotch.Platform.Windows.Interop;
using Windows.Win32;
using Windows.Win32.Foundation;
using Windows.Win32.UI.Shell;
using Windows.Win32.UI.WindowsAndMessaging;

namespace PetNotch.Platform.Windows.Shell;

public sealed unsafe class TrayIcon : ITrayIcon
{
    /// <summary>Until trying again when Explorer does not answer, and until an icon that only brought a message goes away.</summary>
    private static readonly TimeSpan Patience = TimeSpan.FromSeconds(5), MessageTime = TimeSpan.FromSeconds(10);

    private const uint CallbackMessage = PInvoke.WM_APP + 1, SelectedWithKeyboard = PInvoke.NIN_SELECT + 1;
    private const uint DefaultDpi = 96;

    /// <summary>Where the compiler puts the icon of the program.</summary>
    private const int ApplicationIcon = 32512;

    private readonly MessageWindow _window;
    private readonly uint _explorerStarted = PInvoke.RegisterWindowMessage("TaskbarCreated");
    private readonly HICON _icon;
    private readonly Alarm _alarm;

    /// <summary>Null while nobody wants the icon.</summary>
    private string? _tooltip;

    public TrayIcon(MessageWindow window, TimeProvider time, IUiDispatcher ui)
    {
        (_window, _alarm) = (window, new Alarm(time, ui, OnAlarm));
        window.Received += OnMessage;
        var size = PInvoke.GetSystemMetricsForDpi(SYSTEM_METRICS_INDEX.SM_CXSMICON, DefaultDpi) * 2;
        using var program = PInvoke.GetModuleHandle((string?)null);
        _icon = (HICON)PInvoke.LoadImage(
            (HINSTANCE)program.DangerousGetHandle(), (PCWSTR)(char*)ApplicationIcon, GDI_IMAGE_TYPE.IMAGE_ICON, size, size, IMAGE_FLAGS.LR_DEFAULTCOLOR).Value;
    }

    public event Action? Activated;
    public event Action? MenuRequested;

    public void Show(string tooltip)
    {
        _tooltip = tooltip;
        Place();
    }

    public void Hide()
    {
        _tooltip = null;
        _alarm.Set(null);
        PInvoke.Shell_NotifyIcon(NOTIFY_ICON_MESSAGE.NIM_DELETE, Describe(0));
    }

    public void Notify(string title, string message)
    {
        if (!Place()) return;
        // Messages belong to an icon, so a hidden one comes back just for this.
        if (_tooltip is null) _alarm.Set(MessageTime);
        var data = Describe(NOTIFY_ICON_DATA_FLAGS.NIF_INFO);
        data.szInfoTitle = Fit(title, 63);
        data.szInfo = Fit(message.Length > 0 ? message : " ", 255);
        data.dwInfoFlags = NOTIFY_ICON_INFOTIP_FLAGS.NIIF_USER | NOTIFY_ICON_INFOTIP_FLAGS.NIIF_LARGE_ICON | NOTIFY_ICON_INFOTIP_FLAGS.NIIF_RESPECT_QUIET_TIME;
        data.hBalloonIcon = _icon;
        PInvoke.Shell_NotifyIcon(NOTIFY_ICON_MESSAGE.NIM_MODIFY, in data);
    }

    public void Dispose()
    {
        Hide();
        _alarm.Dispose();
        _window.Received -= OnMessage;
        PInvoke.DestroyIcon(_icon);
    }

    /// <summary>Adds the icon, or changes it if it is there already.</summary>
    private bool Place()
    {
        var data = Describe(NOTIFY_ICON_DATA_FLAGS.NIF_MESSAGE | NOTIFY_ICON_DATA_FLAGS.NIF_ICON | NOTIFY_ICON_DATA_FLAGS.NIF_TIP | NOTIFY_ICON_DATA_FLAGS.NIF_SHOWTIP);
        var isPlaced = PInvoke.Shell_NotifyIcon(NOTIFY_ICON_MESSAGE.NIM_MODIFY, in data);
        if (!isPlaced && PInvoke.Shell_NotifyIcon(NOTIFY_ICON_MESSAGE.NIM_ADD, in data))
        {
            isPlaced = true;
            data.Anonymous.uVersion = PInvoke.NOTIFYICON_VERSION_4;
            PInvoke.Shell_NotifyIcon(NOTIFY_ICON_MESSAGE.NIM_SETVERSION, in data);
        }
        // Explorer is slow to answer while the user signs in.
        _alarm.Set(isPlaced || _tooltip is null ? null : Patience);
        return isPlaced;
    }

    private void OnAlarm()
    {
        if (_tooltip is null) Hide();
        else Place();
    }

    private NOTIFYICONDATAW Describe(NOTIFY_ICON_DATA_FLAGS flags) => new()
    {
        cbSize = (uint)sizeof(NOTIFYICONDATAW),
        hWnd = _window.Window,
        uID = 1,
        uFlags = flags,
        uCallbackMessage = CallbackMessage,
        hIcon = _icon,
        szTip = Fit(_tooltip ?? nameof(PetNotch), 127),
    };

    private static string Fit(string text, int length) => text.Length <= length ? text : text[..(length - 1)] + "…";

    private void OnMessage(WindowMessage message)
    {
        // Explorer starts without any icon.
        if (message.Id == _explorerStarted && _tooltip is not null) Place();
        if (message.Id != CallbackMessage) return;
        switch ((uint)message.LParam & 0xFFFF)
        {
            case PInvoke.NIN_SELECT or SelectedWithKeyboard:
                Activated?.Invoke();
                break;
            case PInvoke.WM_CONTEXTMENU:
                MenuRequested?.Invoke();
                break;
        }
    }
}
