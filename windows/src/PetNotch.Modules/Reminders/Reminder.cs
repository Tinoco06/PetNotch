namespace PetNotch.Modules.Reminders;

public enum Repetition { Once, Daily, Weekdays, Weekly }

/// <param name="Next">Local time of the next occurrence.</param>
public sealed record Reminder(Guid Id, string Text, DateTime Next, Repetition Repetition)
{
    public const int MaximumLength = 120;

    /// <summary>The first occurrence after a moment, or null when there are no more.</summary>
    public Reminder? After(DateTime now)
    {
        if (Repetition == Repetition.Once) return null;
        var days = Math.Max(1, (now.Date - Next.Date).Days);
        var next = Next.AddDays(days);
        while (next <= now || !Matches(next)) next = next.AddDays(1);
        return this with { Next = next };
    }

    private bool Matches(DateTime day) => Repetition switch
    {
        Repetition.Weekdays => day.DayOfWeek is not (DayOfWeek.Saturday or DayOfWeek.Sunday),
        Repetition.Weekly => day.DayOfWeek == Next.DayOfWeek,
        _ => true,
    };
}
