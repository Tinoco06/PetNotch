using PetNotch.Core.Display;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using PetNotch.Platform.Windows.Interop;
using Windows.Win32;
using Windows.Win32.Foundation;
using Windows.Win32.Graphics.Gdi;
using Windows.Win32.UI.HiDpi;
using Windows.Win32.UI.WindowsAndMessaging;

namespace PetNotch.Platform.Windows.Display;

/// <summary>Monitors with their usable area and scale. Changes are announced by Windows.</summary>
public sealed class DisplayService(MessageWindow window, IUiDispatcher ui) : StateSource<EquatableList<DisplayInfo>>(ui, []), IDisplayService
{
    private const uint PrimaryMonitor = 1;
    private const double DefaultDpi = 96;

    public void Refresh()
    {
        if (IsActive) Publish(Read());
    }

    protected override EquatableList<DisplayInfo> Start()
    {
        window.Received += OnMessage;
        return Read();
    }

    protected override void Stop() => window.Received -= OnMessage;

    private void OnMessage(WindowMessage message)
    {
        if (message.Id is PInvoke.WM_DISPLAYCHANGE or PInvoke.WM_DPICHANGED
            || message is { Id: PInvoke.WM_SETTINGCHANGE, WParam: (nuint)SYSTEM_PARAMETERS_INFO_ACTION.SPI_SETWORKAREA }) Refresh();
    }

    private static unsafe EquatableList<DisplayInfo> Read()
    {
        var names = MonitorNames.Read();
        var displays = new List<DisplayInfo>();
        PInvoke.EnumDisplayMonitors(default, null, (monitor, _, _, _) =>
        {
            if (Describe(monitor, names, displays.Count + 1) is { } display) displays.Add(display);
            return true;
        }, 0);
        return displays.ToEquatableList();
    }

    private static unsafe DisplayInfo? Describe(HMONITOR monitor, IReadOnlyDictionary<string, MonitorName> names, int number)
    {
        var info = new MONITORINFOEXW { monitorInfo = { cbSize = (uint)sizeof(MONITORINFOEXW) } };
        if (!PInvoke.GetMonitorInfo(monitor, (MONITORINFO*)&info)) return null;

        var device = info.szDevice.ToString();
        var name = names.GetValueOrDefault(device) ?? new(device, "");
        var scale = PInvoke.GetDpiForMonitor(monitor, MONITOR_DPI_TYPE.MDT_EFFECTIVE_DPI, out var dpi, out _).Succeeded ? dpi / DefaultDpi : 1;
        return new(
            name.Path, name.Friendly.Length > 0 ? $"{number}: {name.Friendly}" : $"{number}",
            info.monitorInfo.rcMonitor.ToPixels(), info.monitorInfo.rcWork.ToPixels(), scale, (info.monitorInfo.dwFlags & PrimaryMonitor) != 0);
    }
}

internal static class RectExtensions
{
    public static PixelRect ToPixels(this RECT rect) => new(rect.left, rect.top, rect.right - rect.left, rect.bottom - rect.top);
}
