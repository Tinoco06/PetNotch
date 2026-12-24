using System.IO;
using System.Runtime.InteropServices;

namespace PetNotch.UI.Controls;

/// <summary>Images that others made: the packs of pets and the covers of players.</summary>
internal static class ExternalImage
{
    /// <summary>What decoding throws when the data is not an image, or is a broken one.</summary>
    public static bool IsDamage(Exception error) => error is
        NotSupportedException or FormatException or IOException or ArgumentException or ExternalException or OverflowException or InvalidOperationException;
}
