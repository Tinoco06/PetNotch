using System.Globalization;
using System.Resources;

namespace PetNotch.Core.Localization;

public interface ILocalizationService
{
    /// <summary>Words in the language of the texts, and formats as chosen in the regional settings of Windows.</summary>
    CultureInfo Culture { get; }

    /// <summary>Text for a key of <c>Strings.resx</c>, in the current language.</summary>
    string this[string key] { get; }

    event Action? Changed;

    /// <param name="language">One of <see cref="LocalizationService.Languages"/>. Anything else follows Windows.</param>
    void Use(string? language);
}

/// <param name="display">The language Windows is in.</param>
/// <param name="region">The formats Windows uses, which may be those of another language.</param>
public sealed class LocalizationService(CultureInfo display, CultureInfo region) : ILocalizationService
{
    /// <summary>The first one is the fallback.</summary>
    public static readonly IReadOnlyList<string> Languages = ["en", "es"];

    private static readonly ResourceManager Resources =
        new("PetNotch.Core.Localization.Strings", typeof(LocalizationService).Assembly);

    public CultureInfo Culture { get; private set; } = CultureFor(null, display, region);

    public string this[string key] => Resources.GetString(key, Culture) ?? key;

    public event Action? Changed;

    public void Use(string? language)
    {
        var culture = CultureFor(language, display, region);
        if (culture.Equals(Culture)) return;
        Culture = culture;
        Changed?.Invoke();
    }

    private static CultureInfo CultureFor(string? language, CultureInfo display, CultureInfo region)
    {
        var code = Languages.FirstOrDefault(known => known == language)
            ?? Languages.FirstOrDefault(known => known == display.TwoLetterISOLanguageName)
            ?? Languages[0];
        return code == region.TwoLetterISOLanguageName ? region : CultureInfo.ReadOnly(new(code, useUserOverride: false)
        {
            NumberFormat = region.NumberFormat,
            DateTimeFormat =
            {
                FirstDayOfWeek = region.DateTimeFormat.FirstDayOfWeek,
                ShortDatePattern = region.DateTimeFormat.ShortDatePattern,
                ShortTimePattern = region.DateTimeFormat.ShortTimePattern,
            },
        });
    }
}

public static class LocalizationExtensions
{
    public static string Format(this ILocalizationService text, string key, params object[] values) =>
        string.Format(text.Culture, text[key], values);

    /// <summary>A text that may not exist.</summary>
    public static string? Find(this ILocalizationService text, string key) => text[key] is var value && value != key ? value : null;
}
