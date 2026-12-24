namespace PetNotch.Core.Island;

public enum IslandPriority { Low, Medium, High, Critical }

/// <summary>Something a module wants to show. Whether and when it is seen is up to the scheduler.</summary>
/// <param name="Id">Posting the same id again updates the event instead of stacking another.</param>
/// <param name="Content">Presentation model, drawn by the interface.</param>
/// <param name="Duration">Time on screen. Without it, the event stays until it is withdrawn.</param>
public sealed record IslandEvent(string Id, string ModuleId, IslandPriority Priority, object Content, TimeSpan? Duration = null)
{
    public bool IsTemporary => Duration is not null;

    /// <summary>
    /// How long an activity remains valid without being updated, or a temporary event without being seen.
    /// Unless it says otherwise, an event of low or medium priority is news for a few seconds, and an
    /// important one waits as long as necessary.
    /// </summary>
    public TimeSpan? ExpiresAfter { get; init; }
}
