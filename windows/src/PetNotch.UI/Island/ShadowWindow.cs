using System.Windows;
using System.Windows.Automation.Peers;
using System.Windows.Interop;
using System.Windows.Media;
using PetNotch.Core.Display;
using PetNotch.Core.Platform;
using PetNotch.UI.Controls;

namespace PetNotch.UI.Island;

/// <summary>
/// The shadow of the island. It has its own window because Windows sends the mouse to every pixel that
/// is not completely transparent, and what is next to the island belongs to the window under it.
/// </summary>
public sealed class ShadowWindow : Window
{
    /// <summary>How far it goes beyond the island window, in units.</summary>
    private const double Reach = 24;

    /// <summary>Light comes from above.</summary>
    private const double Fall = 5;

    /// <summary>From the inside out, each one fainter, so that nobody sees where the shadow ends.</summary>
    private static readonly SolidColorBrush[] Layers =
        [.. Enumerable.Range(1, 12).Reverse().Select(opacity => new SolidColorBrush(Color.FromArgb((byte)opacity, 0, 0, 0)))];

    private readonly IWindowManager _windows;
    private readonly Sketch _shadow = new();

    static ShadowWindow() => Array.ForEach(Layers, layer => layer.Freeze());

    public ShadowWindow(IWindowManager windows)
    {
        _windows = windows;
        (WindowStyle, AllowsTransparency, Background, ResizeMode) = (WindowStyle.None, true, null, ResizeMode.NoResize);
        (ShowInTaskbar, ShowActivated, Topmost, IsHitTestVisible) = (false, false, true, false);
        Content = _shadow;
        Handle = new WindowInteropHelper(this).EnsureHandle();
        windows.AttachOverlay(Handle, isClickThrough: true);
        HwndSource.FromHwnd(Handle)!.AddHook(windows.OnOverlayMessage);
    }

    public nint Handle { get; }

    public void Place(IslandPosition island)
    {
        var reach = (int)Math.Round(Reach * island.Scale);
        var area = island.Window;
        _shadow.LayoutTransform = new ScaleTransform(island.Zoom, island.Zoom);
        _windows.Place(Handle, new(area.X - reach, area.Y - reach, area.Width + 2 * reach, area.Height + 2 * reach));
    }

    /// <summary>Draws it for an island with this outline. Thin layers on top of each other look like a blur, and cost much less.</summary>
    public void Draw(IslandOutline outline)
    {
        using var context = _shadow.Redraw();
        context.PushOpacity(outline.Opacity);
        foreach (var (index, layer) in Layers.Index())
        {
            var spread = Reach * (index + 1) / Layers.Length - Fall;
            var shape = outline.Bounds;
            shape.Offset(Reach, Reach + Fall);
            shape.Inflate(Math.Max(spread, -shape.Width / 2), Math.Max(spread, -shape.Height / 2));
            context.DrawRoundedRectangle(layer, null, shape, outline.RadiusX + spread, outline.Radius + spread);
        }
    }

    protected override AutomationPeer OnCreateAutomationPeer() => new LayoutPeer(this);
}
