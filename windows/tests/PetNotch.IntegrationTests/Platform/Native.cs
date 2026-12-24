using System.Runtime.InteropServices;

namespace PetNotch.Tests;

/// <summary>What the tests ask Windows and the application does not.</summary>
internal static class Native
{
    [DllImport("user32.dll", EntryPoint = "SendMessageW")]
    public static extern nint SendMessage(nint window, uint message, nuint wParam, nint lParam);

    [DllImport("user32.dll", EntryPoint = "CreateWindowExW", CharSet = CharSet.Unicode)]
    public static extern nint CreateWindowEx(
        uint extendedStyle, string kind, string? name, uint style, int x, int y, int width, int height, nint owner, nint menu, nint module, nint data);

    [DllImport("user32.dll")]
    public static extern bool ShowWindow(nint window, int command);

    [DllImport("user32.dll", EntryPoint = "GetPropW", CharSet = CharSet.Unicode)]
    public static extern nint GetProp(nint window, string name);

    /// <summary>Hides a window as Windows hides those of other virtual desktops, which still say that they are visible.</summary>
    public static void Cloak(nint window) => Marshal.ThrowExceptionForHR(DwmSetWindowAttribute(window, attribute: 13, value: 1, sizeof(int)));

    /// <summary>Whether the taskbar knows the first icon of a window.</summary>
    public static bool HasTrayIcon(nint window)
    {
        var icon = new IconIdentifier { Size = (uint)Marshal.SizeOf<IconIdentifier>(), Window = window, Id = 1 };
        return Shell_NotifyIconGetRect(in icon, new int[4]) == 0;
    }

    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(nint window, uint attribute, in int value, int size);

    [DllImport("shell32.dll")]
    private static extern int Shell_NotifyIconGetRect(in IconIdentifier icon, [Out] int[] bounds);

    [StructLayout(LayoutKind.Sequential)]
    private struct IconIdentifier
    {
        public uint Size;
        public nint Window;
        public uint Id;
        public Guid Guid;
    }
}
