using PetNotch.Core.Island;

namespace PetNotch.Core.Display;

/// <summary>A rectangle in physical pixels.</summary>
public readonly record struct PixelRect(int X, int Y, int Width, int Height)
{
    public int Right => X + Width;
    public int Bottom => Y + Height;

    public bool Contains(PixelRect other) =>
        X <= other.X && Y <= other.Y && Right >= other.Right && Bottom >= other.Bottom;
}

/// <param name="Id">Stable across restarts and reconnections.</param>
/// <param name="Scale">Physical pixels per device-independent unit.</param>
public sealed record DisplayInfo(string Id, string Name, PixelRect Bounds, PixelRect WorkArea, double Scale, bool IsPrimary);

/// <summary>Where the window goes, and where the island is inside it. The window never changes size while the island does.</summary>
/// <param name="Window">In physical pixels. Only its transparent margin may leave the work area.</param>
/// <param name="Scale">Physical pixels per unit of the island.</param>
/// <param name="Zoom">How much of that scale is not of the monitor, but for someone who needs larger text.</param>
/// <param name="AnchorX">Center of the island at rest, in units from the left of the window.</param>
/// <param name="GrowsUp">The island keeps its bottom edge still, because there is more room above it.</param>
public readonly record struct IslandPosition(PixelRect Window, double Scale, double Zoom, double AnchorX, bool GrowsUp)
{
    /// <summary>Transparent space around the island, for the overshoot of its movements.</summary>
    public const double Margin = 12;

    public double Width => Window.Width / Scale;
    public double Height => Window.Height / Scale;
    public double MaximumIslandHeight => Height - 2 * Margin;

    /// <summary>Left edge of an island of some width: centered on the anchor, as long as it fits.</summary>
    public double LeftOf(double width) => Math.Max(Margin, Math.Min(AnchorX - width / 2, Width - Margin - width));
    public double TopOf(double height) => GrowsUp ? Height - Margin - height : Margin;
}

/// <summary>Finds the monitor and the exact pixels for the island window.</summary>
public static class IslandPlacement
{
    /// <summary>The chosen monitor, or the primary one while the chosen one is disconnected.</summary>
    public static DisplayInfo? Select(IReadOnlyList<DisplayInfo> displays, string? preferredId) =>
        displays.FirstOrDefault(display => display.Id == preferredId)
        ?? displays.FirstOrDefault(display => display.IsPrimary)
        ?? (displays.Count > 0 ? displays[0] : null);

    /// <summary>
    /// The island grows together with its text, because it has no room to spare for larger letters. It stops
    /// where the panel would not fit in the monitor.
    /// </summary>
    public static double ZoomFor(DisplayInfo display, double textScale) =>
        Math.Clamp(display.WorkArea.Width / (IslandLayout.ExpandedWidth * display.Scale), 1, textScale);

    /// <param name="offsetX">Distance from the center of the monitor to the center of the island.</param>
    /// <param name="offsetY">Distance from the top of the work area, so a top taskbar is respected.</param>
    public static IslandPosition Compute(DisplayInfo display, IslandMetrics metrics, double offsetX, double offsetY, double zoom = 1)
    {
        var (area, scale) = (display.WorkArea, display.Scale * zoom);
        int Pixels(double units) => (int)Math.Round(units * scale);
        int Distance(double units) => (int)Math.Round(units * display.Scale);

        var restWidth = Math.Min(Pixels(metrics.RestWidth), area.Width);
        var restHeight = Math.Min(Pixels(IslandLayout.RestingHeight(metrics)), area.Height);
        var center = Math.Clamp(area.X + area.Width / 2 + Distance(offsetX), area.X + restWidth / 2, area.Right - restWidth / 2);
        var top = Math.Clamp(area.Y + Distance(offsetY), area.Y, area.Bottom - restHeight);

        var (above, below) = (top + restHeight - area.Y, area.Bottom - top);
        var height = Pixels(IslandLayout.MaximumExpandedHeight);
        var growsUp = below < height && above > below;
        height = Math.Min(height, growsUp ? above : below);
        var width = Math.Min(Pixels(IslandLayout.ExpandedWidth), area.Width);

        var margin = Pixels(IslandPosition.Margin);
        var x = Math.Clamp(center - width / 2, area.X, area.Right - width);
        var window = new PixelRect(x - margin, (growsUp ? top + restHeight - height : top) - margin, width + 2 * margin, height + 2 * margin);
        return new(window, scale, zoom, (center - window.X) / scale, growsUp);
    }
}
