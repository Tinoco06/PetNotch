using PetNotch.Core.Threading;

namespace PetNotch.Core.Platform;

public readonly record struct RgbColor(byte R, byte G, byte B)
{
    public static bool TryParse(string? text, out RgbColor color)
    {
        color = default;
        if (text is not ['#', .. { Length: 6 } hex] ||
            !int.TryParse(hex, System.Globalization.NumberStyles.HexNumber, null, out var value)) return false;
        color = new((byte)(value >> 16), (byte)(value >> 8), (byte)value);
        return true;
    }

    public override string ToString() => $"#{R:X2}{G:X2}{B:X2}";

    /// <summary>WCAG relative luminance.</summary>
    public double Luminance
    {
        get
        {
            static double Linear(byte channel)
            {
                var value = channel / 255.0;
                return value <= 0.04045 ? value / 12.92 : Math.Pow((value + 0.055) / 1.055, 2.4);
            }
            return 0.2126 * Linear(R) + 0.7152 * Linear(G) + 0.0722 * Linear(B);
        }
    }

    public double ContrastWith(RgbColor other)
    {
        var (light, dark) = (Math.Max(Luminance, other.Luminance), Math.Min(Luminance, other.Luminance));
        return (light + 0.05) / (dark + 0.05);
    }

    /// <summary>The closest shade of the same hue that can be seen on a background.</summary>
    public RgbColor EnsureContrast(RgbColor background, double ratio)
    {
        const double Step = 0.01;
        var direction = background.Luminance < 0.2 ? Step : -Step;
        var shade = this;
        for (var lightness = Lightness; shade.ContrastWith(background) < ratio && lightness is >= 0 and <= 1; lightness += direction)
            shade = WithLightness(lightness);
        return shade;
    }

    private double Highest => Math.Max(R, Math.Max(G, B)) / 255.0;
    private double Lowest => Math.Min(R, Math.Min(G, B)) / 255.0;
    private double Lightness => (Highest + Lowest) / 2;

    /// <summary>Changes the lightness in HSL, where the hue is how each channel sits between the lowest and the highest.</summary>
    private RgbColor WithLightness(double lightness)
    {
        static double Room(double lightness) => 1 - Math.Abs(2 * lightness - 1);

        var (lowest, spread) = (Lowest, Highest - Lowest);
        if (spread == 0) return new(ToByte(lightness), ToByte(lightness), ToByte(lightness));
        var newSpread = spread / Room(Lightness) * Room(lightness);
        byte Move(byte channel) => ToByte(lightness + newSpread * ((channel / 255.0 - lowest) / spread - 0.5));
        return new(Move(R), Move(G), Move(B));
    }

    private static byte ToByte(double value) => (byte)Math.Round(Math.Clamp(value, 0, 1) * 255);
}

/// <summary>The colors of a contrast theme of Windows, chosen by the user because they can tell them apart.</summary>
public sealed record ContrastTheme(RgbColor Window, RgbColor Text, RgbColor Highlight, RgbColor HighlightText, RgbColor Disabled);

/// <summary>What the user chose in Windows about how applications look and move.</summary>
/// <param name="Contrast">Null unless a contrast theme is on.</param>
public sealed record VisualPreferences(
    bool IsDark, RgbColor Accent, bool AreAnimationsEnabled, bool IsTransparencyEnabled, ContrastTheme? Contrast, double TextScale)
{
    public static readonly VisualPreferences Default = new(true, new(0xF4, 0xB0, 0x4F), true, true, null, 1);
}

public interface IVisualPreferences : IStateSource<VisualPreferences>;
