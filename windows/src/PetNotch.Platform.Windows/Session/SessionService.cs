using Microsoft.Extensions.Logging;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using PetNotch.Platform.Windows.Interop;
using Windows.Win32;

namespace PetNotch.Platform.Windows.Session;

/// <summary>Follows locking, user switching, sleep, the display turning off, and changes of the clock.</summary>
public sealed partial class SessionService(MessageWindow window, IUiDispatcher ui, ILogger<SessionService> logger)
    : StateSource<SessionState>(ui, new(true, 0)), ISessionService
{
    private const int DisplayOff = 0;

    private IDisposable? _displayRegistration;
    private bool _isAway, _isAsleep, _isDisplayOff;
    private int _resumeCount;

    public event Action? ClockChanged;

    protected override SessionState Start()
    {
        window.Received += OnMessage;
        _displayRegistration = window.WatchPowerSetting(PInvoke.GUID_CONSOLE_DISPLAY_STATE);
        if (!PInvoke.WTSRegisterSessionNotification(window.Window, PInvoke.NOTIFY_FOR_THIS_SESSION)) LogNoLockEvents(logger);
        return Capture();
    }

    protected override void Stop()
    {
        window.Received -= OnMessage;
        _displayRegistration?.Dispose();
        PInvoke.WTSUnRegisterSessionNotification(window.Window);
    }

    private SessionState Capture() => new(!_isAway && !_isAsleep && !_isDisplayOff, _resumeCount);

    private void OnMessage(WindowMessage message)
    {
        switch (message.Id)
        {
            case PInvoke.WM_WTSSESSION_CHANGE:
                _isAway = message.WParam switch
                {
                    PInvoke.WTS_SESSION_LOCK or PInvoke.WTS_CONSOLE_DISCONNECT or PInvoke.WTS_REMOTE_DISCONNECT => true,
                    PInvoke.WTS_SESSION_UNLOCK or PInvoke.WTS_CONSOLE_CONNECT or PInvoke.WTS_REMOTE_CONNECT => false,
                    _ => _isAway,
                };
                break;
            case PInvoke.WM_POWERBROADCAST:
                if (message.WParam == PInvoke.PBT_APMSUSPEND) _isAsleep = true;
                else if (message.WParam == PInvoke.PBT_APMRESUMEAUTOMATIC) (_isAsleep, _resumeCount) = (false, _resumeCount + 1);
                else if (MessageWindow.ReadPowerSetting(message, PInvoke.GUID_CONSOLE_DISPLAY_STATE) is { } display) _isDisplayOff = display == DisplayOff;
                break;
            case PInvoke.WM_TIMECHANGE:
                TimeZoneInfo.ClearCachedData();
                // While asleep the clock is behind until the resume event, which already makes everyone look again.
                if (!_isAsleep) ClockChanged?.Invoke();
                return;
            default:
                return;
        }
        Publish(Capture());
    }

    [LoggerMessage(LogLevel.Warning, "Windows will not tell when the session is locked")]
    private static partial void LogNoLockEvents(ILogger logger);
}
