using System.Text.Json;
using System.Text.RegularExpressions;
using PetNotch.Core.Updates;
using PetNotch.Pets.Behavior;

namespace PetNotch.Pets.Packs;

/// <summary>A pet that passed every check and can be shown.</summary>
/// <param name="Images">Encoded strips, by file name.</param>
public sealed record PetPack(PetManifest Manifest, IReadOnlyDictionary<string, byte[]> Images, bool IsBuiltIn)
{
    public PetClip ClipFor(PetBehavior behavior) => Manifest.Clips[PetBehaviors.ClipName(behavior, Manifest)];
}

/// <summary>
/// Validates packs. They come from strangers, so nothing in them is trusted: only a manifest and images
/// are accepted, with limits on every size.
/// </summary>
public static partial class PetPackReader
{
    public const string ManifestFile = "manifest.json";
    public const int MaximumClips = 32, MaximumCanvas = 64, MaximumFrames = 32, MaximumFps = 30, MaximumSequence = 256, MaximumLaps = 1000;
    public const int MaximumFileSize = 1024 * 1024;

    /// <param name="read">Returns the contents of a file of the pack, or null when it does not exist.</param>
    /// <param name="canDecode">Whether an image can really be shown. Only asked about those of strangers.</param>
    /// <exception cref="PetPackException">The pack breaks one of the rules.</exception>
    public static PetPack Read(Func<string, byte[]?> read, SemanticVersion appVersion, Func<byte[], bool> canDecode, bool isBuiltIn)
    {
        var manifest = ParseManifest(read(ManifestFile) ?? throw new PetPackException(PetPackProblem.ManifestMissing));
        CheckCompatibility(manifest, appVersion);
        CheckMetadata(manifest);

        var images = new Dictionary<string, byte[]>();
        foreach (var (name, clip) in manifest.Clips)
        {
            CheckClip(name, clip);
            if (!images.ContainsKey(clip.File)) images[clip.File] = read(clip.File) ?? [];
            CheckImage(images[clip.File], clip, manifest);
        }
        // At the end, when all of them are known to be small.
        foreach (var (file, image) in images) Require(isBuiltIn || canDecode(image), PetPackProblem.ImageInvalid, file);
        return new(manifest, images, isBuiltIn);
    }

    public static bool IsSafeIdentifier(string id) => Identifier().IsMatch(id) && !ReservedName().IsMatch(id);
    public static bool IsImageName(string name) => ImageName().IsMatch(name) && !ReservedName().IsMatch(name);

    private static PetManifest ParseManifest(byte[] json)
    {
        try
        {
            return PetManifest.Parse(json);
        }
        catch (JsonException error)
        {
            throw new PetPackException(PetPackProblem.ManifestInvalid, error.Message, error);
        }
    }

    private static void CheckCompatibility(PetManifest manifest, SemanticVersion appVersion)
    {
        Require(manifest.SchemaVersion is > 0 and <= PetManifest.CurrentSchema, PetPackProblem.UnsupportedSchema, $"{manifest.SchemaVersion}");
        Require(SemanticVersion.TryParse(manifest.MinimumAppVersion, out var minimum), PetPackProblem.MetadataInvalid, "minimumAppVersion");
        // The prereleases of a version already have what it will have.
        Require(minimum <= appVersion with { Prerelease = "" }, PetPackProblem.RequiresNewerApp, manifest.MinimumAppVersion);
    }

    private static void CheckMetadata(PetManifest manifest)
    {
        Require(IsSafeIdentifier(manifest.Id), PetPackProblem.IdentifierInvalid, manifest.Id);
        Require(SemanticVersion.TryParse(manifest.Version, out _), PetPackProblem.MetadataInvalid, "version");
        Require(IsLine(manifest.Name, 40), PetPackProblem.MetadataInvalid, "name");
        Require(IsLine(manifest.Author, 80), PetPackProblem.MetadataInvalid, "author");
        Require(IsLine(manifest.License, 80), PetPackProblem.MetadataInvalid, "license");
        Require(manifest.Description is "" || IsLine(manifest.Description, 200), PetPackProblem.MetadataInvalid, "description");
        Require(manifest.Canvas is [>= 8 and <= MaximumCanvas, >= 8 and <= MaximumCanvas], PetPackProblem.CanvasInvalid, string.Join("×", manifest.Canvas));
        Require(manifest.Clips.Count <= MaximumClips, PetPackProblem.TooLarge, "clips");
        Require(manifest.Clips.ContainsKey(PetBehaviors.Fallback), PetPackProblem.ClipInvalid, PetBehaviors.Fallback);
    }

    /// <summary>These texts are shown where only one line fits.</summary>
    private static bool IsLine(string text, int longest) => text is not "" && text.Length <= longest && text.ReplaceLineEndings("") == text;

    private static void CheckClip(string name, PetClip clip) => Require(
        clip is not null
        && IsImageName(clip.File)
        && clip.Frames is > 0 and <= MaximumFrames
        && clip.Fps is >= 0.1 and <= MaximumFps
        && clip.Laps is null or (> 0 and <= MaximumLaps)
        && clip.Speed is null or (>= 1 and <= 200)
        && (clip.Sequence is null || clip.Sequence.Length is > 0 and <= MaximumSequence && clip.Sequence.All(frame => frame >= 0 && frame < clip.Frames)),
        PetPackProblem.ClipInvalid, name);

    private static void CheckImage(byte[] image, PetClip clip, PetManifest manifest) => Require(
        image.Length <= MaximumFileSize
        && PngHeader.TryRead(image, out var width, out var height)
        && (width, height) == (manifest.Width * clip.Frames, manifest.Height),
        PetPackProblem.ImageInvalid, clip.File);

    private static void Require(bool condition, PetPackProblem problem, string detail)
    {
        if (!condition) throw new PetPackException(problem, detail);
    }

    [GeneratedRegex(@"^[a-z][a-z0-9-]{1,31}\z")]
    private static partial Regex Identifier();

    [GeneratedRegex(@"^[a-z0-9][a-z0-9_-]{0,31}\.png\z")]
    private static partial Regex ImageName();

    /// <summary>Device names that Windows treats specially, with or without extension.</summary>
    [GeneratedRegex(@"^(con|prn|aux|nul|com\d|lpt\d)(\.|\z)")]
    private static partial Regex ReservedName();
}
