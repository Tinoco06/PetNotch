using PetNotch.Pets.Packs;

namespace PetNotch.Pets.Behavior;

public enum PetBehavior
{
    /// <summary>Not drawn: hiding for a while, or there is no island to be on.</summary>
    Hidden,
    /// <summary>Coming up from under the tide line.</summary>
    Entering,
    /// <summary>Diving under it.</summary>
    Exiting,
    Idle, Walking, Running, Sitting, Sleeping, WakingUp, Jumping, Curious, Playing,
    /// <summary>Surprised by a click.</summary>
    Reacting,
    Petted,
}

/// <param name="From">Position when it started, in sprite pixels from the left of the stage.</param>
/// <param name="EndsAt">Null when only something external ends it.</param>
/// <param name="Pace">How many times faster than usual its clip is seen.</param>
public sealed record PetAction(PetBehavior Behavior, bool FacesLeft, int From, int To, TimeSpan StartedAt, TimeSpan? EndsAt, double Pace = 1)
{
    public int PositionAt(TimeSpan now)
    {
        if (From == To || EndsAt is not { } end) return To;
        var progress = Math.Clamp((now - StartedAt) / (end - StartedAt), 0, 1);
        return (int)Math.Round(double.Lerp(From, To, progress));
    }

    public PetAction Within(int room) => this with { From = Math.Min(From, room), To = Math.Min(To, room) };
}

public static class PetBehaviors
{
    /// <summary>The only clip every pet must have.</summary>
    public const string Fallback = "idle";

    /// <summary>The clip of a behavior, or the closest one the pet has.</summary>
    public static string ClipName(PetBehavior behavior, PetManifest manifest) => Candidates(behavior).FirstOrDefault(manifest.Clips.ContainsKey) ?? Fallback;

    private static string[] Candidates(PetBehavior behavior) => behavior switch
    {
        PetBehavior.Walking => ["walk"],
        PetBehavior.Running => ["run", "walk"],
        PetBehavior.Sitting => ["sit"],
        PetBehavior.Sleeping => ["sleep", "sit"],
        PetBehavior.WakingUp => ["wake"],
        PetBehavior.Jumping => ["jump", "play"],
        PetBehavior.Curious => ["curious"],
        PetBehavior.Playing => ["play", "jump"],
        PetBehavior.Reacting => ["react", "jump", "play"],
        PetBehavior.Petted => ["petted", "react", "play"],
        _ => [],
    };
}
