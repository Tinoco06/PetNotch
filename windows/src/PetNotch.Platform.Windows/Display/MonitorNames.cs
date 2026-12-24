using Windows.Win32;
using Windows.Win32.Devices.Display;
using Windows.Win32.Foundation;
using static Windows.Win32.Devices.Display.DISPLAYCONFIG_DEVICE_INFO_TYPE;

namespace PetNotch.Platform.Windows.Display;

/// <param name="Path">Identifies the monitor and where it is plugged. It does not depend on the order in which they connect.</param>
internal sealed record MonitorName(string Path, string Friendly);

internal static unsafe class MonitorNames
{
    /// <returns>Names by GDI device, such as <c>\\.\DISPLAY1</c>. Empty when Windows does not tell, as in some remote sessions.</returns>
    public static IReadOnlyDictionary<string, MonitorName> Read()
    {
        const QUERY_DISPLAY_CONFIG_FLAGS Active = QUERY_DISPLAY_CONFIG_FLAGS.QDC_ONLY_ACTIVE_PATHS;
        var names = new Dictionary<string, MonitorName>();
        if (PInvoke.GetDisplayConfigBufferSizes(Active, out var pathCount, out var modeCount) != WIN32_ERROR.ERROR_SUCCESS) return names;

        var paths = new DISPLAYCONFIG_PATH_INFO[pathCount];
        var modes = new DISPLAYCONFIG_MODE_INFO[modeCount];
        if (PInvoke.QueryDisplayConfig(Active, ref pathCount, paths, ref modeCount, modes) != WIN32_ERROR.ERROR_SUCCESS) return names;

        foreach (var path in paths.AsSpan(0, (int)pathCount))
        {
            var source = new DISPLAYCONFIG_SOURCE_DEVICE_NAME
            {
                header = Request(DISPLAYCONFIG_DEVICE_INFO_GET_SOURCE_NAME, sizeof(DISPLAYCONFIG_SOURCE_DEVICE_NAME), path.sourceInfo.adapterId, path.sourceInfo.id),
            };
            var target = new DISPLAYCONFIG_TARGET_DEVICE_NAME
            {
                header = Request(DISPLAYCONFIG_DEVICE_INFO_GET_TARGET_NAME, sizeof(DISPLAYCONFIG_TARGET_DEVICE_NAME), path.targetInfo.adapterId, path.targetInfo.id),
            };
            if (PInvoke.DisplayConfigGetDeviceInfo(&source.header) == 0 && PInvoke.DisplayConfigGetDeviceInfo(&target.header) == 0)
                names.TryAdd(source.viewGdiDeviceName.ToString(), new(target.monitorDevicePath.ToString(), target.monitorFriendlyDeviceName.ToString()));
        }
        return names;
    }

    private static DISPLAYCONFIG_DEVICE_INFO_HEADER Request(DISPLAYCONFIG_DEVICE_INFO_TYPE type, int size, LUID adapter, uint id) =>
        new() { type = type, size = (uint)size, adapterId = adapter, id = id };
}
