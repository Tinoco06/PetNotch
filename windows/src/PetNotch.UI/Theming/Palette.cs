using PetNotch.Core.Platform;

namespace PetNotch.UI.Theming;

/// <summary>Colors by what they are for. The interface never uses any other.</summary>
public sealed record Palette
{
    /// <summary>What text needs over its background to be readable, according to WCAG AA.</summary>
    public const double TextContrast = 4.5, GraphicContrast = 3;

    public required bool IsDark { get; init; }

    /// <summary>Background of windows, and the darkest part of the island.</summary>
    public required RgbColor Surface { get; init; }

    /// <summary>Upper part of the island, where light would hit it.</summary>
    public required RgbColor SurfaceLight { get; init; }
    public required RgbColor Raised { get; init; }
    public required RgbColor Hover { get; init; }

    /// <summary>Thin lines, drawn almost transparent.</summary>
    public required RgbColor Line { get; init; }
    public double LineOpacity { get; init; } = 0.1;

    /// <summary>The part of a bar that is still empty.</summary>
    public required RgbColor Track { get; init; }
    public double TrackOpacity { get; init; } = 0.3;
    public required RgbColor Text { get; init; }
    public required RgbColor TextSecondary { get; init; }
    public required RgbColor TextMuted { get; init; }
    public required RgbColor Accent { get; init; }
    public required RgbColor OnAccent { get; init; }
    public required RgbColor Positive { get; init; }
    public required RgbColor Warning { get; init; }
    public required RgbColor Critical { get; init; }

    /// <summary>With a single background, what is chosen or under the pointer needs an outline to be told apart.</summary>
    public bool NeedsOutlines { get; init; }

    private static readonly RgbColor DarkInk = new(0x1A, 0x12, 0x05), White = new(0xFF, 0xFF, 0xFF);

    public static Palette Dark(RgbColor accent) => new Palette
    {
        IsDark = true,
        Surface = new(0x12, 0x16, 0x1C),
        SurfaceLight = new(0x1B, 0x21, 0x2A),
        Raised = new(0x1E, 0x25, 0x2E),
        Hover = new(0x2A, 0x33, 0x3F),
        Line = White,
        Track = White,
        Text = new(0xF1, 0xF4, 0xF7),
        TextSecondary = new(0xAE, 0xB8, 0xC4),
        TextMuted = new(0x8E, 0x99, 0xA8),
        Accent = accent,
        OnAccent = DarkInk,
        Positive = new(0x7B, 0xD3, 0xA4),
        Warning = new(0xF4, 0xB0, 0x4F),
        Critical = new(0xF2, 0x7B, 0x76),
    }.WithReadableAccent();

    public static Palette Light(RgbColor accent) => new Palette
    {
        IsDark = false,
        Surface = new(0xF3, 0xF5, 0xF8),
        SurfaceLight = White,
        Raised = White,
        Hover = new(0xE4, 0xE9, 0xEF),
        Line = new(0x0E, 0x16, 0x20),
        Track = new(0x0E, 0x16, 0x20),
        Text = new(0x18, 0x20, 0x2B),
        TextSecondary = new(0x4D, 0x59, 0x69),
        TextMuted = new(0x62, 0x6E, 0x7E),
        Accent = accent,
        OnAccent = White,
        Positive = new(0x1B, 0x7F, 0x4F),
        Warning = new(0x9A, 0x5B, 0x00),
        Critical = new(0xC4, 0x32, 0x2D),
    }.WithReadableAccent();

    /// <summary>The colors of a contrast theme, and nothing else.</summary>
    public static Palette Contrast(ContrastTheme theme) => new()
    {
        IsDark = theme.Window.Luminance < 0.5,
        Surface = theme.Window,
        SurfaceLight = theme.Window,
        Raised = theme.Window,
        Hover = theme.Window,
        Line = theme.Text,
        LineOpacity = 1,
        Track = theme.Disabled,
        TrackOpacity = 1,
        Text = theme.Text,
        TextSecondary = theme.Text,
        TextMuted = theme.Text,
        Accent = theme.Highlight,
        OnAccent = theme.HighlightText,
        Positive = theme.Text,
        Warning = theme.Text,
        Critical = theme.Text,
        NeedsOutlines = true,
    };

    /// <summary>Any accent works with any theme: its shade is adjusted until it can be seen over the background closest to it.</summary>
    private Palette WithReadableAccent()
    {
        var accent = Accent.EnsureContrast(IsDark ? Raised : Surface, GraphicContrast);
        return this with { Accent = accent, OnAccent = accent.ContrastWith(White) >= TextContrast ? White : DarkInk };
    }
}
