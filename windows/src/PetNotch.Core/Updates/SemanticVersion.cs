using System.Text.RegularExpressions;

namespace PetNotch.Core.Updates;

/// <summary>A version ordered by the rules of semver.org. Build metadata is accepted and ignored.</summary>
public sealed partial record SemanticVersion(int Major, int Minor, int Patch, string Prerelease = "") : IComparable<SemanticVersion>
{
    public bool IsPrerelease => Prerelease.Length > 0;

    public static bool TryParse(string? text, out SemanticVersion version)
    {
        var match = Pattern().Match(text ?? "");
        version = match.Success && int.TryParse(match.Groups[1].Value, out var major)
                                && int.TryParse(match.Groups[2].Value, out var minor)
                                && int.TryParse(match.Groups[3].Value, out var patch)
            ? new(major, minor, patch, match.Groups[4].Value)
            : new(0, 0, 0);
        return match.Success;
    }

    public int CompareTo(SemanticVersion? other)
    {
        if (other is null) return 1;
        var release = (Major, Minor, Patch).CompareTo((other.Major, other.Minor, other.Patch));
        if (release != 0) return release;
        // A release goes after its own prereleases.
        return (IsPrerelease, other.IsPrerelease) switch
        {
            (true, true) => ComparePrerelease(Prerelease.Split('.'), other.Prerelease.Split('.')),
            _ => other.IsPrerelease.CompareTo(IsPrerelease),
        };
    }

    public static bool operator <(SemanticVersion left, SemanticVersion right) => left.CompareTo(right) < 0;
    public static bool operator >(SemanticVersion left, SemanticVersion right) => left.CompareTo(right) > 0;
    public static bool operator <=(SemanticVersion left, SemanticVersion right) => left.CompareTo(right) <= 0;
    public static bool operator >=(SemanticVersion left, SemanticVersion right) => left.CompareTo(right) >= 0;

    public override string ToString() => $"{Major}.{Minor}.{Patch}{(IsPrerelease ? "-" + Prerelease : "")}";

    private static int ComparePrerelease(string[] left, string[] right)
    {
        foreach (var (a, b) in left.Zip(right))
        {
            var order = (int.TryParse(a, out var x), int.TryParse(b, out var y)) switch
            {
                (true, true) => x.CompareTo(y),
                (true, false) => -1,
                (false, true) => 1,
                _ => string.CompareOrdinal(a, b),
            };
            if (order != 0) return order;
        }
        return left.Length.CompareTo(right.Length);
    }

    [GeneratedRegex(@"^v?(\d{1,9})\.(\d{1,9})\.(\d{1,9})(?:-([0-9A-Za-z.-]+))?(?:\+[0-9A-Za-z.-]+)?\z")]
    private static partial Regex Pattern();
}
