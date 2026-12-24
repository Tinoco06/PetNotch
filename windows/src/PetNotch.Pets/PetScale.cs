using PetNotch.Core.Settings;

namespace PetNotch.Pets;

/// <summary>
/// Size of the pet on a monitor. Every pixel of the sprite covers a whole number of physical ones, so
/// the drawing is sharp at any scale.
/// </summary>
/// <param name="PixelSize">Physical pixels per sprite pixel.</param>
/// <param name="DisplayScale">Physical pixels per device-independent unit.</param>
public readonly record struct PetScale(int PixelSize, double DisplayScale)
{
    /// <summary>How far from the height that was asked for the pet may be, because of its whole pixels.</summary>
    private const double Smallest = 0.75, Largest = 1.5;

    /// <summary>Of each <see cref="PetSize"/>, in units.</summary>
    private static readonly int[] Heights = [16, 32, 48];

    public static PetScale For(PetSize size, int spriteHeight, double displayScale)
    {
        var pixelSize = 0;
        // All of them up to the chosen one, because each has to look larger than the one before. Two sizes of
        // a tall sprite can still be the same, when one pixel more would be too much.
        foreach (var height in Heights.Take((int)size + 1))
        {
            var exact = height * displayScale / spriteHeight;
            var least = Math.Ceiling(exact * Smallest);
            pixelSize = (int)Math.Clamp(Math.Max(Math.Round(exact), pixelSize + 1), least, Math.Max(least, exact * Largest));
        }
        return new(pixelSize, displayScale);
    }

    public double ToUnits(int spritePixels) => spritePixels * PixelSize / DisplayScale;
    public int ToSpritePixels(double units) => (int)Math.Floor(units * DisplayScale / PixelSize + 0.001);
}
