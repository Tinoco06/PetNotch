namespace PetNotch.Core.Island;

/// <summary>Decides which event deserves the island. Callers provide the time, so it needs no clock.</summary>
public interface IEventScheduler
{
    IslandEvent? Current { get; }

    /// <summary>When <see cref="Advance"/> must be called next, if anything is due to change.</summary>
    TimeSpan? NextDeadline { get; }

    /// <summary>Temporary events below this priority wait unseen, and go stale if it does not change.</summary>
    IslandPriority MinimumPriority { get; set; }

    /// <summary>Whether someone can see the island. While nobody can, temporary events wait.</summary>
    bool IsSeen { get; set; }

    void Post(IslandEvent item, TimeSpan now);

    /// <summary>Removes the current event. If it is an activity, its updates are ignored until it is withdrawn.</summary>
    void Dismiss(TimeSpan now);
    void Withdraw(string id, TimeSpan now);
    void WithdrawModule(string moduleId, TimeSpan now);
    void Advance(TimeSpan now);
}

/// <remarks>
/// Highest priority first; temporary before persistent; most recent before older. A temporary event
/// only spends its duration while it is the one on screen, and an interrupted one returns if it is
/// still news.
/// </remarks>
public sealed class EventScheduler(int capacity = 32) : IEventScheduler
{
    /// <summary>A temporary event that is not important stops being news after this time.</summary>
    private static readonly TimeSpan Freshness = TimeSpan.FromSeconds(10);

    /// <summary>Less than this on screen would look like a flicker.</summary>
    private static readonly TimeSpan ShortestDisplay = TimeSpan.FromMilliseconds(400);

    private readonly List<Entry> _entries = [];
    private Entry? _current;
    private long _sequence;

    public IslandEvent? Current => _current?.Event;
    public IslandPriority MinimumPriority { get; set; }
    public bool IsSeen { get; set; } = true;

    public TimeSpan? NextDeadline => _entries.Min(entry => entry.Deadline);

    public void Post(IslandEvent item, TimeSpan now)
    {
        var existing = _entries.Find(entry => entry.Event.Id == item.Id);
        if (existing is not null) _entries.Remove(existing);

        // Updating an activity must not push it ahead of the others, nor bring it back.
        var isUpdate = existing is { Event.IsTemporary: false } && !item.IsTemporary;
        var entry = new Entry(item, isUpdate ? existing!.Sequence : ++_sequence, now) { IsDismissed = isUpdate && existing!.IsDismissed };
        _entries.Add(entry);
        if (existing is not null && existing == _current) _current = null;

        if (_entries.Count > capacity) _entries.Remove(_entries.Where(candidate => candidate != entry).MinBy(Rank)!);
        Advance(now);
    }

    public void Dismiss(TimeSpan now)
    {
        if (_current is null) return;
        if (_current.Event.IsTemporary) _entries.Remove(_current);
        else _current.IsDismissed = true;
        Advance(now);
    }

    public void Withdraw(string id, TimeSpan now) => Remove(entry => entry.Event.Id == id, now);

    public void WithdrawModule(string moduleId, TimeSpan now) => Remove(entry => entry.Event.ModuleId == moduleId, now);

    public void Advance(TimeSpan now)
    {
        _entries.RemoveAll(entry => entry.Deadline <= now);

        var next = _entries.Where(CanShow).MaxBy(Rank);
        if (next == _current) return;

        if (_current is not null && _entries.Contains(_current) && !_current.Interrupt(now, ShortestDisplay))
            _entries.Remove(_current);
        _current = next;
        _current?.Show(now);
    }

    private void Remove(Predicate<Entry> match, TimeSpan now)
    {
        if (_entries.RemoveAll(match) > 0) Advance(now);
    }

    private bool CanShow(Entry entry) => entry.Event.IsTemporary ? IsSeen && entry.Event.Priority >= MinimumPriority : !entry.IsDismissed;

    private static (IslandPriority, bool, long) Rank(Entry entry) =>
        (entry.Event.Priority, entry.Event.IsTemporary, entry.Sequence);

    private sealed class Entry(IslandEvent item, long sequence, TimeSpan now)
    {
        private TimeSpan _remaining = item.Duration ?? TimeSpan.Zero;

        public IslandEvent Event { get; } = item;
        public long Sequence { get; } = sequence;
        public bool IsDismissed { get; set; }

        /// <summary>When it leaves, if nothing changes.</summary>
        public TimeSpan? Deadline { get; private set; } = now + PatienceOf(item);

        public void Show(TimeSpan now)
        {
            if (Event.IsTemporary) Deadline = now + _remaining;
        }

        /// <returns>Whether enough display time is left to come back later.</returns>
        public bool Interrupt(TimeSpan now, TimeSpan shortest)
        {
            if (!Event.IsTemporary) return true;
            _remaining = Deadline!.Value - now;
            Deadline = now + PatienceOf(Event);
            return _remaining >= shortest;
        }

        private static TimeSpan? PatienceOf(IslandEvent item) =>
            item.ExpiresAfter ?? (item is { IsTemporary: true, Priority: < IslandPriority.High } ? Freshness : null);
    }
}
