using System.IO;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using PetNotch.Pets.Packs;

namespace PetNotch.UI.Controls;

/// <summary>Cuts single frames out of the strips of a pet.</summary>
public static class SpriteSheet
{
    public static ImageSource Cut(PetPack pack, string file, int index)
    {
        var (width, height) = (pack.Manifest.Width, pack.Manifest.Height);
        var frame = new CroppedBitmap(Decode(pack.Images[file]), new(index * width, 0, width, height));
        frame.Freeze();
        return frame;
    }

    /// <summary>The header of an image may be right when the rest of it is not.</summary>
    public static bool CanDecode(byte[] image)
    {
        try
        {
            Decode(image);
            return true;
        }
        catch (Exception error) when (ExternalImage.IsDamage(error))
        {
            return false;
        }
    }

    private static BitmapFrame Decode(byte[] image)
    {
        using var stream = new MemoryStream(image);
        return BitmapDecoder.Create(stream, BitmapCreateOptions.PreservePixelFormat, BitmapCacheOption.OnLoad).Frames[0];
    }
}
