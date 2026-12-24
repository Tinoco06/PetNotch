using Microsoft.Extensions.Time.Testing;
using PetNotch.Modules.Reminders;

namespace PetNotch.Tests;

public sealed class RemindersModuleTests : IDisposable
{
    /// <summary>A Friday.</summary>
    private static readonly DateTime Start = new(2026, 5, 8, 10, 0, 0);

    private readonly FakeTimeProvider _time = new(new DateTimeOffset(Start, TimeSpan.Zero));
    private readonly FakeSession _session = new();
    private readonly MemoryStore _store = new();
    private readonly RecordingNotifier _notifier = new();
    private readonly FakeApplication _application = new();
    private readonly ReminderList _list;
    private readonly RemindersModule _module;
    private readonly RecordingContext _context;

    public RemindersModuleTests()
    {
        var ui = new ImmediateDispatcher();
        _list = new ReminderList(ui, _store);
        _module = new RemindersModule(_time, ui, _list, new FakeSettings(), _session, _notifier, _application, new KeyText());
        _context = _module.Run();
    }

    public void Dispose()
    {
        _module.Dispose();
        _list.Dispose();
    }

    private RemindersPanel Panel => Assert.IsType<RemindersPanel>(_module.Panel);

    [Fact]
    public void Fires_once_at_its_time_and_disappears()
    {
        _list.Add("  Water the plants ", Start.AddMinutes(30), Repetition.Once);
        _time.Advance(TimeSpan.FromMinutes(29));
        Assert.Empty(_context.Shown);
        _time.Advance(TimeSpan.FromMinutes(1));
        Assert.Equal(("Water the plants", "10:30 AM"), (_context.Last.Title, _context.Last.Detail));
        Assert.Equal("Module.Reminders|Water the plants", Assert.Single(_notifier.Alerts));
        Assert.Empty(_list.Current);
    }

    [Theory]
    [InlineData(Repetition.Daily, 9)]
    [InlineData(Repetition.Weekdays, 11)]
    [InlineData(Repetition.Weekly, 15)]
    public void Repeats_on_the_right_day(Repetition repetition, int expectedDay)
    {
        _list.Add("Stretch", Start.AddMinutes(5), repetition);
        _time.Advance(TimeSpan.FromMinutes(5));
        Assert.Single(_context.Shown);
        Assert.Equal(new DateTime(2026, 5, expectedDay, 10, 5, 0), Assert.Single(_list.Current).Next);
    }

    [Fact]
    public void One_missed_for_days_is_shown_only_once()
    {
        _list.Add("Stretch", Start.AddMinutes(5), Repetition.Daily);
        _module.Stop();
        _time.Advance(TimeSpan.FromDays(3));
        _module.Start();
        Assert.Single(_context.Shown);
        Assert.Equal(Start.AddDays(3).AddMinutes(5).AddDays(0), Assert.Single(_list.Current).Next);
    }

    [Fact]
    public void Far_reminders_are_reached_in_steps()
    {
        _list.Add("Birthday", Start.AddDays(90), Repetition.Once);
        for (var half = 0; half < 180; half++) _time.Advance(TimeSpan.FromHours(12));
        Assert.Single(_context.Shown);
    }

    [Fact]
    public void Is_on_time_the_day_the_clock_changes()
    {
        _time.SetLocalTimeZone(TimeZoneInfo.FindSystemTimeZoneById("Europe/Madrid"));
        _time.SetUtcNow(new(2027, 3, 27, 19, 0, 0, TimeSpan.Zero));
        _list.Add("Breakfast", new(2027, 3, 28, 7, 0, 0), Repetition.Daily);
        _time.Advance(TimeSpan.FromHours(10) - TimeSpan.FromSeconds(1));
        Assert.Empty(_context.Shown);
        _time.Advance(TimeSpan.FromSeconds(1));
        Assert.Single(_context.Shown);
        Assert.Equal(new DateTime(2027, 3, 29, 7, 0, 0), Assert.Single(_list.Current).Next);
    }

    [Fact]
    public void Card_lists_the_next_ones_and_leads_to_settings()
    {
        _list.Add("Later", Start.AddDays(3), Repetition.Once);
        _list.Add("Today", Start.AddHours(1), Repetition.Once);
        _list.Add("Tomorrow", Start.AddDays(1), Repetition.Once);
        _list.Add("Hidden", Start.AddDays(9), Repetition.Once);
        Assert.Equal([new("Today", "11:00 AM"), new("Tomorrow", "Reminders.Tomorrow"), new("Later", "Mon, May 11, 10:00 AM")], Panel.Items);
        Panel.ManageCommand.Execute(null);
        Assert.Equal(["settings Productivity"], _application.Calls);
    }

    [Fact]
    public void Reminders_are_kept_between_sessions()
    {
        _list.Add("Kept", Start.AddDays(1), Repetition.Weekly);
        using var other = new ReminderList(new ImmediateDispatcher(), _store);
        using var _ = other.Subscribe(_ => { });
        Assert.Equal(_list.Current, other.Current);
        other.Remove(other.Current[0].Id);
        Assert.Empty(other.Current);
    }

    [Fact]
    public void Text_and_number_of_reminders_are_limited()
    {
        Assert.Throws<ArgumentException>(() => _list.Add("  ", Start, Repetition.Once));
        for (var i = 0; i < 60; i++) _list.Add(new string('x', 500), Start.AddDays(1), Repetition.Once);
        Assert.Equal((ReminderList.Capacity, false), (_list.Current.Count, _list.CanAdd));
        Assert.Equal(Reminder.MaximumLength, _list.Current[0].Text.Length);
    }
}
