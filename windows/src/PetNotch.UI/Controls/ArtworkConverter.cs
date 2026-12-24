using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows.Data;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace PetNotch.UI.Controls;

/// <summary>Turns the encoded cover of a track into an image. The last one is kept, because it is shown in several places.</summary>
public sealed class ArtworkConverter : IValueConverter
{
    private const int PixelWidth = 160;

    private static (byte[]? Source, ImageSource? Image) _last;

    public object? Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        if (value is not ReadOnlyMemory<byte> data || !MemoryMarshal.TryGetArray(data, out var bytes) || bytes.Array is null) return null;
        if (_last.Source != bytes.Array) _last = (bytes.Array, Decode(bytes));
        return _last.Image;
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) => throw new NotSupportedException();

    /// <returns>Null when the player sent something that is not an image.</returns>
    private static BitmapImage? Decode(ArraySegment<byte> bytes)
    {
        try
        {
            var image = new BitmapImage();
            image.BeginInit();
            image.CacheOption = BitmapCacheOption.OnLoad;
            image.DecodePixelWidth = PixelWidth;
            image.StreamSource = new MemoryStream(bytes.Array!, bytes.Offset, bytes.Count, writable: false);
            image.EndInit();
            image.Freeze();
            return image;
        }
        catch (Exception error) when (ExternalImage.IsDamage(error))
        {
            return null;
        }
    }
}
