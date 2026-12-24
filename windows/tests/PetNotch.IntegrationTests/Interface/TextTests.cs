using System.Globalization;
using System.Resources;
using System.Text.RegularExpressions;
using PetNotch.Core.Localization;

namespace PetNotch.Tests;

/// <summary>Looks at the source code, because a missing text is only seen on the screen that uses it.</summary>
public sealed partial class TextTests
{
    /// <summary>In English, because the tests of Core compare the other languages with it.</summary>
    [Fact]
    public void Every_text_that_the_code_asks_for_exists()
    {
        var texts = new ResourceManager("PetNotch.Core.Localization.Strings", typeof(LocalizationService).Assembly);
        var keys = Sources().SelectMany(file => Uses().Matches(File.ReadAllText(file))).Select(use => use.Groups[1].Value).Distinct().ToArray();
        Assert.True(keys.Length > 100, $"Only {keys.Length} were found");
        Assert.DoesNotContain(keys, key => texts.GetString(key, CultureInfo.InvariantCulture) is null);
    }

    private static IEnumerable<string> Sources()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root.FullName, "PetNotch.slnx"))) root = root.Parent ?? throw new InvalidOperationException("The source code is not here.");
        return Directory.EnumerateFiles(Path.Combine(root.FullName, "src"), "*.*", SearchOption.AllDirectories)
            .Where(file => Path.GetExtension(file) is ".cs" or ".xaml" && !file.Contains(@"\obj\", StringComparison.Ordinal));
    }

    [GeneratedRegex(@"(?:\{l:Text |[Tt]ext\[""|[Tt]ext\.Format\(""|Command\(""|Switch\(""|Slider\(""|Choice\("")([A-Z][\w.]+)")]
    private static partial Regex Uses();
}
