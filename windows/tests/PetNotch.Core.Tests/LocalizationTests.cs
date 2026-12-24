using System.Collections;
using System.Globalization;
using System.Resources;
using System.Text.RegularExpressions;
using PetNotch.Core.Localization;

namespace PetNotch.Tests;

public sealed partial class LocalizationTests
{
    private static readonly ResourceManager Resources = new("PetNotch.Core.Localization.Strings", typeof(LocalizationService).Assembly);
    private static readonly CultureInfo Spain = CultureInfo.GetCultureInfo("es-ES");

    [Fact]
    public void Every_language_has_the_same_texts_with_the_same_gaps_to_fill()
    {
        var english = Read("en");
        Assert.True(english.Count > 300);
        foreach (var language in LocalizationService.Languages)
        {
            var texts = Read(language);
            Assert.Equal(english.Keys.Order(), texts.Keys.Order());
            Assert.All(texts, pair =>
            {
                Assert.False(string.IsNullOrWhiteSpace(pair.Value), pair.Key);
                Assert.Equal(Gaps(english[pair.Key]), Gaps(pair.Value));
            });
        }
    }

    [Fact]
    public void Language_changes_while_running_and_can_follow_Windows_again()
    {
        var text = new LocalizationService(Spain, Spain);
        var changes = 0;
        text.Changed += () => changes++;

        Assert.Equal("Salir", text["Tray.Exit"]);
        text.Use("en");
        Assert.Equal("Exit", text["Tray.Exit"]);
        text.Use("en");
        text.Use(null);

        Assert.Equal(("Salir", 2), (text["Tray.Exit"], changes));
    }

    [Theory]
    [InlineData("fi")]
    [InlineData("not a language")]
    [InlineData("")]
    public void Unknown_language_follows_Windows(string language)
    {
        var text = new LocalizationService(Spain, Spain);
        text.Use(language);
        Assert.Equal("Salir", text["Tray.Exit"]);
    }

    [Fact]
    public void Unknown_text_still_says_something()
    {
        var text = new LocalizationService(Spain, Spain);
        Assert.Equal(("Nothing.Like.This", null), (text["Nothing.Like.This"], text.Find("Nothing.Like.This")));
    }

    [Theory]
    [InlineData("en-US", "es-ES", "Wednesday 23/12/2026 14:05 1,5", DayOfWeek.Monday)]
    [InlineData("en-US", "en-GB", "Wednesday 23/12/2026 14:05 1.5", DayOfWeek.Monday)]
    [InlineData("es-ES", "en-US", "miércoles 12/23/2026 2:05 p. m. 1.5", DayOfWeek.Sunday)]
    [InlineData("de-DE", "de-DE", "Wednesday 23.12.2026 14:05 1,5", DayOfWeek.Monday)]
    public void Words_are_those_of_the_language_and_formats_those_of_the_region(string display, string region, string expected, DayOfWeek firstDay)
    {
        var culture = new LocalizationService(CultureInfo.GetCultureInfo(display), CultureInfo.GetCultureInfo(region)).Culture;
        var written = string.Format(culture, "{0:dddd} {0:d} {0:t} {1}", new DateTime(2026, 12, 23, 14, 5, 0), 1.5);
        Assert.Equal((expected, firstDay), (AnySpace().Replace(written, " "), culture.DateTimeFormat.FirstDayOfWeek));
    }

    private static Dictionary<string, string> Read(string language) =>
        Resources.GetResourceSet(language == "en" ? CultureInfo.InvariantCulture : CultureInfo.GetCultureInfo(language), createIfNotExists: true, tryParents: false)!
            .Cast<DictionaryEntry>().ToDictionary(entry => (string)entry.Key, entry => (string)entry.Value!);

    private static string Gaps(string text) => string.Join(' ', Gap().Matches(text).Select(match => match.Value).Order());

    [GeneratedRegex(@"\{\d[^}]*\}")]
    private static partial Regex Gap();

    [GeneratedRegex(@"\s")]
    private static partial Regex AnySpace();
}
