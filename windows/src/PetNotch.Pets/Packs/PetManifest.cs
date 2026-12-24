using System.Text.Json;

namespace PetNotch.Pets.Packs;

/// <summary>
/// Contents of <c>manifest.json</c>, as <c>docs/PET_PACKS.md</c> explains. The Mac version uses the same
/// names, so a pet drawn for one can also live in the other.
/// </summary>
public sealed record PetManifest
{
    public const int CurrentSchema = 1;

    public int SchemaVersion { get; init; }
    public string Id { get; init; } = "";
    public string Name { get; init; } = "";
    public string Author { get; init; } = "";
    public string License { get; init; } = "";
    public string Description { get; init; } = "";
    public string Version { get; init; } = "";
    public string MinimumAppVersion { get; init; } = "";

    /// <summary>Width and height of every frame, in sprite pixels.</summary>
    public int[] Canvas { get; init; } = [];
    public Dictionary<string, PetClip> Clips { get; init; } = [];

    /// <summary>Multiplies how often the pet chooses each behavior, by the name of its clip.</summary>
    public Dictionary<string, double> Behavior { get; init; } = [];

    public int Width => Canvas[0];
    public int Height => Canvas[1];

    /// <exception cref="JsonException">The text is not a manifest.</exception>
    public static PetManifest Parse(ReadOnlySpan<byte> json) =>
        JsonSerializer.Deserialize<PetManifest>(json, Format) ?? throw new JsonException("Empty manifest.");

    private static readonly JsonSerializerOptions Format = new(JsonSerializerDefaults.Web)
    {
        ReadCommentHandling = JsonCommentHandling.Skip,
        AllowTrailingCommas = true,
        RespectNullableAnnotations = true,
    };
}

/// <summary>One animation, stored as a horizontal strip of frames that look to the right.</summary>
public sealed record PetClip
{
    public required string File { get; init; }
    public required int Frames { get; init; }
    public required double Fps { get; init; }

    /// <summary>False to be seen once, and stay on the last frame.</summary>
    public required bool Loop { get; init; }

    /// <summary>Order in which frames are shown, to hold or repeat them without drawing them again.</summary>
    public int[]? Sequence { get; init; }

    /// <summary>Loops before resting on the first frame, which costs nothing. Endless by default.</summary>
    public int? Laps { get; init; }

    /// <summary>Sprite pixels per second at which the feet do not slide.</summary>
    public double? Speed { get; init; }

    /// <summary>False when it cannot be turned around, for example because it has letters.</summary>
    public bool Mirrors { get; init; } = true;

    public TimeSpan Length => TimeSpan.FromMilliseconds(FrameTime * StepCount);

    private int StepCount => Sequence?.Length ?? Frames;

    /// <summary>In whole milliseconds, so that every wait ends exactly where a frame begins.</summary>
    private double FrameTime => Math.Round(1000 / Fps);

    /// <summary>The frame at a moment, and how long until a different one. Null when it no longer changes.</summary>
    public (int Frame, TimeSpan? Remaining) At(TimeSpan elapsed)
    {
        var step = (long)(elapsed.TotalMilliseconds / FrameTime);
        var last = Loop ? Laps * StepCount : StepCount - 1;
        if (step >= last) return (FrameOf(Loop ? 0 : StepCount - 1), null);

        var next = step + 1;
        while (next - step < StepCount && !(next >= last) && FrameOf(next) == FrameOf(step)) next++;
        return (FrameOf(step), TimeSpan.FromMilliseconds(next * FrameTime) - elapsed);
    }

    private int FrameOf(long step)
    {
        var index = (int)(step % StepCount);
        return Sequence?[index] ?? index;
    }
}
