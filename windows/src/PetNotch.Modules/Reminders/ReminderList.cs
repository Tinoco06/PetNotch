using PetNotch.Core.Platform;
using PetNotch.Core.Threading;

namespace PetNotch.Modules.Reminders;

public sealed record RemindersState(EquatableList<Reminder> Items);

/// <summary>The reminders of the user, stored on this computer only.</summary>
public sealed class ReminderList(IUiDispatcher ui, IStateStore store) : StateSource<EquatableList<Reminder>>(ui, [])
{
    public const int Capacity = 50;

    private const string StateName = "reminders";

    public bool CanAdd => Current.Count < Capacity;

    public void Add(string text, DateTime next, Repetition repetition)
    {
        var trimmed = text.Trim();
        ArgumentException.ThrowIfNullOrEmpty(trimmed);
        if (CanAdd) Replace(Current.Append(new(Guid.NewGuid(), trimmed[..Math.Min(trimmed.Length, Reminder.MaximumLength)], next, repetition)));
    }

    public void Remove(Guid id) => Replace(Current.Where(reminder => reminder.Id != id));

    /// <summary>Takes out what is due, leaving the next occurrence of the ones that repeat.</summary>
    internal IReadOnlyList<Reminder> TakeDue(DateTime now)
    {
        var due = Current.Where(reminder => reminder.Next <= now).ToArray();
        if (due.Length > 0) Replace(Current.Select(reminder => reminder.Next <= now ? reminder.After(now) : reminder).OfType<Reminder>());
        return due;
    }

    protected override EquatableList<Reminder> Start() => Load();
    protected override void Stop() { }

    private EquatableList<Reminder> Load() =>
        store.Load<RemindersState>(StateName)?.Items.OrderBy(reminder => reminder.Next).Take(Capacity).ToEquatableList() ?? [];

    private void Replace(IEnumerable<Reminder> items)
    {
        var sorted = items.OrderBy(reminder => reminder.Next).ToEquatableList();
        store.Save(StateName, new RemindersState(sorted));
        Publish(sorted);
    }
}
