namespace PetNotch.Core.Island;

public enum IslandState
{
    /// <summary>Turned off by the user, or the session is locked.</summary>
    Hidden,
    /// <summary>At rest, with only the pet.</summary>
    Idle,
    /// <summary>At rest, showing ambient information such as the time.</summary>
    Compact,
    /// <summary>A summary, while the pointer rests on the island.</summary>
    HoverPreview,
    /// <summary>The full interactive panel.</summary>
    Expanded,
    /// <summary>Something that appears and leaves on its own.</summary>
    TemporaryEvent,
    /// <summary>Something that stays for as long as it lasts.</summary>
    PersistentActivity,
    /// <summary>A thin handle at the edge of the screen.</summary>
    Minimized,
    /// <summary>Out of the way of a full-screen application.</summary>
    FullscreenSuppressed,
    /// <summary>Moving towards the target state.</summary>
    Transitioning,
}

public static class IslandStateExtensions
{
    public static bool IsVisible(this IslandState state) =>
        state is not (IslandState.Hidden or IslandState.FullscreenSuppressed);

    /// <summary>Opened by the user rather than by an event.</summary>
    public static bool IsOpen(this IslandState state) => state is IslandState.HoverPreview or IslandState.Expanded;
}
