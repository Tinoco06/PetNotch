using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.UI.Theming;

namespace PetNotch.Tests;

[Collection(nameof(WpfHost))]
public sealed class ThemeTests(WpfHost host)
{
    private static readonly ContrastTheme
        Aquatic = new(new(0x20, 0x20, 0x20), new(0xFF, 0xFF, 0xFF), new(0x8E, 0xE3, 0xF0), new(0x26, 0x3B, 0x50), new(0xA6, 0xA6, 0xA6)),
        Desert = new(new(0xFF, 0xFA, 0xEF), new(0x3D, 0x3D, 0x3D), new(0x90, 0x39, 0x09), new(0xFF, 0xF5, 0xE3), new(0x67, 0x67, 0x67));

    public static TheoryData<string> Accents => ["#F4B04F", "#F2785C", "#E86A92", "#A98BF5", "#5AA7F0", "#3FC1B0", "#79C267", "#000000", "#FFFFFF", "#FFFF00", "#0000FF"];

    [Theory, MemberData(nameof(Accents))]
    public void Everything_can_be_read_with_any_accent(string accent)
    {
        Assert.True(RgbColor.TryParse(accent, out var color));
        foreach (var palette in new[] { Palette.Dark(color), Palette.Light(color) })
        {
            foreach (var background in new[] { palette.Surface, palette.SurfaceLight, palette.Raised })
            {
                AssertContrast(Palette.TextContrast, background, palette.Text, palette.TextSecondary, palette.TextMuted, palette.Critical);
                AssertContrast(Palette.GraphicContrast, background, palette.Accent, palette.Positive, palette.Warning);
            }
            AssertContrast(Palette.TextContrast, palette.Hover, palette.Text);
            AssertContrast(Palette.TextContrast, palette.Accent, palette.OnAccent);
        }
    }

    [Fact]
    public void Contrast_themes_decide_every_color() => host.Run(scene =>
    {
        foreach (var contrast in new[] { Aquatic, Desert })
        {
            scene.Preferences.Set(scene.Preferences.Current with { Contrast = contrast });
            scene.Settle();
            var palette = scene.Get<IThemeService>().Palette;
            Assert.Equal((contrast.Window, contrast.Text, contrast.Highlight), (palette.Surface, palette.Text, palette.Accent));
            AssertContrast(Palette.TextContrast, palette.Hover, palette.Text, palette.TextSecondary, palette.Accent);
            scene.AssertFits();
        }
    });

    [Fact]
    public void What_is_chosen_can_be_told_apart_in_a_contrast_theme() => host.Run(scene =>
    {
        scene.Preferences.Set(scene.Preferences.Current with { Contrast = Aquatic });
        scene.Window.OpenWithKeyboard();
        scene.Settle();
        var tabs = scene.Window.Find<ListBoxItem>().ToList();
        Assert.All(tabs, tab => Assert.Equal(tab.IsSelected, tab.Find<Border>().Any(IsOutlined)));
        Assert.Single(tabs, tab => tab.IsSelected);

        static bool IsOutlined(Border border) => border is { BorderThickness.Left: > 0, BorderBrush: SolidColorBrush { Color: { R: 0x8E, A: 0xFF } } };
    });

    [Theory]
    [InlineData("Segoe Fluent Icons")]
    [InlineData("Segoe MDL2 Assets")]
    public void Every_icon_exists_in_the_font_of_each_version_of_Windows(string name)
    {
        var font = Fonts.SystemTypefaces.FirstOrDefault(typeface => typeface.FontFamily.Source == name);
        Assert.SkipWhen(font is null, $"{name} is not installed");
        Assert.True(new Typeface(font!.FontFamily, FontStyles.Normal, FontWeights.Normal, FontStretches.Normal).TryGetGlyphTypeface(out var glyphs));
        Assert.All(Enum.GetValues<IconKind>().Where(kind => kind != IconKind.None),
            kind => Assert.Contains(char.ConvertToUtf32(IconGlyphs.For(kind), 0), glyphs.CharacterToGlyphMap.Keys));
    }

    private static void AssertContrast(double minimum, RgbColor background, params RgbColor[] colors) =>
        Assert.All(colors, color => Assert.True(color.ContrastWith(background) >= minimum, $"{color} on {background}: {color.ContrastWith(background):0.00}"));
}
