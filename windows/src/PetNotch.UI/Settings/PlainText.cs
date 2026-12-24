using System.Text.RegularExpressions;

namespace PetNotch.UI.Settings;

/// <summary>Takes the marks out of a Markdown text, for places where it is only read.</summary>
public static partial class PlainText
{
    public static string FromMarkdown(string text)
    {
        var lines = LineEnds().Replace(text, "\n");
        var paragraphs = InnerBreaks().Replace(lines, " ");
        return Links().Replace(Marks().Replace(paragraphs, ""), "$1 ($2)").Trim();
    }

    [GeneratedRegex(@"\r\n?")]
    private static partial Regex LineEnds();

    /// <summary>Breaks in the middle of a paragraph, which are only there to keep the source narrow.</summary>
    [GeneratedRegex(@"(?<![\n:>])(?<!^#.*)\n(?=[^\s#*<\-])", RegexOptions.Multiline)]
    private static partial Regex InnerBreaks();

    [GeneratedRegex(@"^#+\s*|\*\*|`|<(?=https?://)|(?<=https?://\S+)>", RegexOptions.Multiline)]
    private static partial Regex Marks();

    [GeneratedRegex(@"\[([^\]\n]+)\]\(([^)\s]+)\)")]
    private static partial Regex Links();
}
