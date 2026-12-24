using PetNotch.Core.Modules;

namespace PetNotch.UI.Theming;

internal static class ToneResources
{
    /// <summary>Name of the brush of a tone. A name keeps following the theme, which a brush would not.</summary>
    public static string For(Tone tone) => tone switch
    {
        Tone.Accent => "Brush.Accent",
        Tone.Positive => "Brush.Positive",
        Tone.Warning => "Brush.Warning",
        Tone.Critical => "Brush.Critical",
        _ => "Brush.Text",
    };
}
