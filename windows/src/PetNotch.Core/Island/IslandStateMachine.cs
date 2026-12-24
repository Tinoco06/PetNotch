namespace PetNotch.Core.Island;

public enum RestMode { Clock, Pet, Minimized, Hidden }

public enum FullscreenBehavior { Hide, Minimize, Show }

/// <summary>Everything outside the pointer that determines what the island looks like.</summary>
public sealed record IslandConditions
{
    public bool IsEnabled { get; init; } = true;
    public bool IsSessionActive { get; init; } = true;
    public bool IsFullscreen { get; init; }
    public bool IsMinimized { get; init; }
    public FullscreenBehavior FullscreenBehavior { get; init; }
    public RestMode RestMode { get; init; }

    public bool IsSuppressed => IsFullscreen && FullscreenBehavior == FullscreenBehavior.Hide;

    /// <summary>Whether what happens on the island would be seen.</summary>
    public bool CanBeSeen => IsEnabled && IsSessionActive && !IsSuppressed;
}

public sealed record IslandTiming
{
    /// <summary>How long the pointer must rest on the island, so passing over it does nothing.</summary>
    public TimeSpan HoverDelay { get; init; } = TimeSpan.FromMilliseconds(220);

    /// <summary>How long the pointer may stray outside before the island closes.</summary>
    public TimeSpan LeaveDelay { get; init; } = TimeSpan.FromMilliseconds(450);
}

/// <summary>
/// The only place that decides the state of the island. It is deterministic: the same inputs at the
/// same times always give the same states.
/// </summary>
public sealed class IslandStateMachine(IslandTiming? timing = null)
{
    private enum Interaction { None, Hover, Open }

    private readonly IslandTiming _timing = timing ?? new();
    private Interaction _interaction;
    private bool _isPointerInside;

    /// <summary>The state being shown, or <see cref="IslandState.Transitioning"/>.</summary>
    public IslandState State => IsSettled ? Target : IslandState.Transitioning;
    public IslandState Target { get; private set; } = IslandState.Hidden;
    public IslandState Previous { get; private set; } = IslandState.Hidden;
    public int TransitionId { get; private set; }
    public bool IsSettled { get; private set; } = true;

    /// <summary>When <see cref="Advance"/> must be called next.</summary>
    public TimeSpan? Deadline { get; private set; }

    public IslandConditions Conditions { get; private set; } = new() { IsEnabled = false };
    public IslandEvent? Activity { get; private set; }

    public void Update(IslandConditions conditions, IslandEvent? activity)
    {
        Conditions = conditions;
        Activity = activity;
        Resolve();
    }

    public void PointerMoved(bool inside, TimeSpan now)
    {
        if (inside == _isPointerInside) return;
        _isPointerInside = inside;
        var isOpen = _interaction != Interaction.None;
        Deadline = inside == isOpen ? null : now + (inside ? _timing.HoverDelay : _timing.LeaveDelay);
    }

    /// <summary>Opens the panel. It stays until dismissed, or until the pointer enters and leaves.</summary>
    public void Open() => Interact(Interaction.Open);

    public void Close() => Interact(Interaction.None);

    /// <summary>Applies whatever became due.</summary>
    public void Advance(TimeSpan now)
    {
        if (Deadline > now || Deadline is null) return;
        Interact(_isPointerInside ? Interaction.Hover : Interaction.None);
    }

    /// <summary>Reports that the interface finished moving. Late reports of replaced transitions are ignored.</summary>
    public void CompleteTransition(int id)
    {
        if (id == TransitionId) IsSettled = true;
    }

    private void Interact(Interaction interaction)
    {
        Deadline = null;
        _interaction = interaction;
        Resolve();
    }

    private void Resolve()
    {
        var next = Decide();
        if (!next.IsVisible())
        {
            _interaction = Interaction.None;
            _isPointerInside = false;
            Deadline = null;
        }
        if (next == Target) return;
        Previous = Target;
        Target = next;
        TransitionId++;
        IsSettled = false;
    }

    private IslandState Decide() => this switch
    {
        { Conditions.IsEnabled: false } or { Conditions.IsSessionActive: false } => IslandState.Hidden,
        { Conditions.IsSuppressed: true } => IslandState.FullscreenSuppressed,
        { _interaction: Interaction.Open } => IslandState.Expanded,
        { _interaction: Interaction.Hover } => IslandState.HoverPreview,
        { Activity.IsTemporary: true } => IslandState.TemporaryEvent,
        { Conditions.IsMinimized: true } => IslandState.Minimized,
        { Conditions: { IsFullscreen: true, FullscreenBehavior: FullscreenBehavior.Minimize } } => IslandState.Minimized,
        { Activity: not null } => IslandState.PersistentActivity,
        _ => Conditions.RestMode switch
        {
            RestMode.Clock => IslandState.Compact,
            RestMode.Pet => IslandState.Idle,
            RestMode.Minimized => IslandState.Minimized,
            _ => IslandState.Hidden,
        },
    };
}
