using System.Windows;
using System.Windows.Media;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;

namespace PetNotch.UI.Theming;

public interface IThemeService
{
    Palette Palette { get; }

    /// <summary>How much larger than usual the user needs the text.</summary>
    double TextScale { get; }
    event Action? Changed;
}

/// <summary>
/// Turns the choices of the user and of Windows into resources: brushes as <c>Brush.*</c> and text
/// sizes as <c>Size.*</c>. Everything that uses them changes at once.
/// </summary>
public sealed class ThemeService : IThemeService, IDisposable
{
    private readonly ResourceDictionary _application;
    private readonly ISettingsService _settings;
    private readonly IVisualPreferences _preferences;
    private readonly DisposableBag _subscriptions = new();
    private (AppearanceSettings, VisualPreferences)? _applied;
    private ResourceDictionary? _resources;

    public ThemeService(ResourceDictionary application, ISettingsService settings, IVisualPreferences preferences)
    {
        (_application, _settings, _preferences) = (application, settings, preferences);
        _subscriptions.Add(settings.Subscribe(_ => Apply()));
        _subscriptions.Add(preferences.Subscribe(_ => Apply()));
        Apply();
    }

    public Palette Palette { get; private set; } = Palette.Dark(VisualPreferences.Default.Accent);
    public double TextScale => _preferences.Current.TextScale;
    public event Action? Changed;

    public void Dispose() => _subscriptions.Dispose();

    private void Apply()
    {
        var (appearance, preferences) = (_settings.Current.Appearance, _preferences.Current);
        if (_applied == (appearance, preferences)) return;
        _applied = (appearance, preferences);

        Palette = Choose(appearance, preferences);
        var isOpaque = Palette.NeedsOutlines || !preferences.IsTransparencyEnabled;
        var resources = Colors(Palette, isOpaque ? 1 : appearance.Opacity);
        resources.MergedDictionaries.Add(Sizes(preferences.TextScale));
        _application.MergedDictionaries.Add(resources);
        if (_resources is not null) _application.MergedDictionaries.Remove(_resources);
        _resources = resources;
        Changed?.Invoke();
    }

    private static Palette Choose(AppearanceSettings appearance, VisualPreferences preferences)
    {
        if (preferences.Contrast is { } contrast) return Palette.Contrast(contrast);
        var accent = RgbColor.TryParse(appearance.Accent, out var chosen) ? chosen : preferences.Accent;
        var isDark = appearance.Theme == AppTheme.Dark || appearance.Theme == AppTheme.System && preferences.IsDark;
        return isDark ? Palette.Dark(accent) : Palette.Light(accent);
    }

    /// <summary>What <c>Size.*</c> means for some scale of the text.</summary>
    internal static ResourceDictionary Sizes(double textScale) => new()
    {
        ["Size.Caption"] = 11 * textScale,
        ["Size.Hint"] = 12 * textScale,
        ["Size.Body"] = 13 * textScale,
        ["Size.Title"] = 15 * textScale,
        ["Size.Icon"] = 16 * textScale,
        ["Size.Heading"] = 22 * textScale,
        ["Size.Display"] = 36 * textScale,
    };

    private static ResourceDictionary Colors(Palette palette, double islandOpacity) => new()
    {
        ["Brush.Surface"] = Solid(palette.Surface),
        ["Brush.Raised"] = Solid(palette.Raised),
        ["Brush.Hover"] = Solid(palette.Hover),
        ["Brush.Line"] = Solid(palette.Line, palette.LineOpacity),
        ["Brush.Outline"] = Solid(palette.Accent, palette.NeedsOutlines ? 1 : 0),
        ["Brush.LineStrong"] = Solid(palette.Line, Math.Min(1, palette.LineOpacity * 3)),
        ["Brush.Track"] = Solid(palette.Track, palette.TrackOpacity),
        ["Brush.Text"] = Solid(palette.Text),
        ["Brush.TextSecondary"] = Solid(palette.TextSecondary),
        ["Brush.TextMuted"] = Solid(palette.TextMuted),
        ["Brush.Accent"] = Solid(palette.Accent),
        ["Brush.OnAccent"] = Solid(palette.OnAccent),
        ["Brush.Positive"] = Solid(palette.Positive),
        ["Brush.Warning"] = Solid(palette.Warning),
        ["Brush.Critical"] = Solid(palette.Critical),
        ["Brush.Island"] = Gradient(palette.SurfaceLight, palette.Surface, islandOpacity),
    };

    private static SolidColorBrush Solid(RgbColor color, double opacity = 1) => Frozen(new SolidColorBrush(ToColor(color, opacity)));

    private static LinearGradientBrush Gradient(RgbColor top, RgbColor bottom, double opacity) =>
        Frozen(new LinearGradientBrush(ToColor(top, opacity), ToColor(bottom, opacity), 90));

    private static Color ToColor(RgbColor color, double opacity) => Color.FromArgb((byte)Math.Round(opacity * 255), color.R, color.G, color.B);

    private static T Frozen<T>(T brush) where T : Freezable
    {
        brush.Freeze();
        return brush;
    }
}
