namespace PetNotch.Pets.Packs;

/// <summary>Why a pack was rejected. The interface has a text for each one, as <c>PetPack.{Problem}</c>.</summary>
public enum PetPackProblem
{
    NotAnArchive, TooLarge, UnsafeFile, ManifestMissing, ManifestInvalid, UnsupportedSchema, RequiresNewerApp,
    IdentifierInvalid, IdentifierReserved, MetadataInvalid, CanvasInvalid, ClipInvalid, ImageInvalid,
}

public sealed class PetPackException(PetPackProblem problem, string detail = "", Exception? inner = null)
    : Exception($"{problem}: {Shorten(detail)}", inner)
{
    private const int LongestDetail = 200;

    public PetPackProblem Problem { get; } = problem;

    /// <summary>What is wrong. It can be a text of the pack, so it may have any length.</summary>
    public string Detail { get; } = Shorten(detail);

    private static string Shorten(string detail) => detail.Length <= LongestDetail ? detail : detail[..LongestDetail] + "…";
}
