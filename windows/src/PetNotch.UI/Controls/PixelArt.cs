using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace PetNotch.UI.Controls;

/// <summary>A small drawing, as large as it can be while each of its pixels covers whole ones of the monitor.</summary>
public sealed class PixelArt : Image
{
    public PixelArt() => RenderOptions.SetBitmapScalingMode(this, BitmapScalingMode.NearestNeighbor);

    protected override Size MeasureOverride(Size constraint) => Fit(constraint);
    protected override Size ArrangeOverride(Size arrangeSize) => Fit(arrangeSize);

    private Size Fit(Size room)
    {
        if (Source is not BitmapSource drawing) return default;
        var monitor = VisualTreeHelper.GetDpi(this).DpiScaleY;
        var largest = Math.Min(room.Width / drawing.PixelWidth, room.Height / drawing.PixelHeight) * monitor;
        // One that does not fit even so is better reduced than cut.
        var pixel = (largest < 1 ? largest : Math.Floor(largest)) / monitor;
        return new(drawing.PixelWidth * pixel, drawing.PixelHeight * pixel);
    }
}
