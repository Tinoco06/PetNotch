using Microsoft.Extensions.Time.Testing;
using PetNotch.Core.Settings;
using PetNotch.Modules.Clock;

namespace PetNotch.Tests;

public sealed class ClockModuleTests : IDisposable
{
    private readonly FakeTimeProvider _time = new(new DateTimeOffset(2026, 12, 23, 14, 5, 40, TimeSpan.Zero));
    private readonly FakeSettings _settings = new();
    private readonly FakeSession _session = new();
    private readonly KeyText _text = new();
    private readonly ClockModule _module;

    public ClockModuleTests()
    {
        _module = new ClockModule(_time, new ImmediateDispatcher(), _settings, _session, _text);
        _module.Run();
    }

    public void Dispose() => _module.Dispose();

    private ClockFace Face => Assert.IsType<ClockFace>(_module.Ambient);
    private CalendarPanel Calendar => Assert.IsType<CalendarPanel>(_module.Panel);

    [Fact]
    public void Changes_exactly_with_the_minute()
    {
        Assert.Equal(("2:05 PM", "Wed, Dec 23"), (Face.Time, Face.Date));
        _time.Advance(TimeSpan.FromSeconds(19));
        Assert.Equal("2:05 PM", Face.Time);
        _time.Advance(TimeSpan.FromSeconds(1));
        Assert.Equal("2:06 PM", Face.Time);
        _time.Advance(TimeSpan.FromMinutes(1));
        Assert.Equal("2:07 PM", Face.Time);
    }

    [Fact]
    public void Follows_format_and_language()
    {
        _settings.Update(settings => settings with { Clock = new() { HourFormat = HourFormat.Hour24, ShowsDate = true } });
        Assert.Equal(("14:05", true), (Face.Time, Face.ShowsDate));
        _text.Use("es-ES");
        Assert.Equal("mié 23 dic", Face.Date);
        _settings.Update(settings => settings with { Clock = new() { HourFormat = HourFormat.Hour12 } });
        Assert.StartsWith("2:05", Face.Time);
    }

    [Fact]
    public void Sleeps_while_the_session_is_locked()
    {
        _session.Set(new(false, 0));
        _time.Advance(TimeSpan.FromHours(1));
        Assert.Equal("2:05 PM", Face.Time);
        _session.Set(new(true, 1));
        Assert.Equal("3:05 PM", Face.Time);
    }

    [Fact]
    public void Follows_time_zone_changes()
    {
        _time.SetLocalTimeZone(TimeZoneInfo.CreateCustomTimeZone("test", TimeSpan.FromHours(-5), null, null));
        _session.ChangeClock();
        Assert.Equal("9:05 AM", Face.Time);
    }

    [Fact]
    public void Calendar_starts_the_week_as_the_culture_does()
    {
        Assert.Equal(("S", new DateOnly(2026, 11, 29)), (Calendar.WeekDays[0], Calendar.Days[0].Date));
        Assert.Equal(new DateOnly(2026, 12, 23), Assert.Single(Calendar.Days, day => day.IsToday).Date);
        Assert.Equal((42, 31), (Calendar.Days.Count, Calendar.Days.Count(day => day.IsInMonth)));

        _text.Use("es-ES");
        Assert.Equal(new DateOnly(2026, 11, 30), Calendar.Days[0].Date);
        Assert.Equal("diciembre de 2026", Calendar.MonthName);
    }

    [Fact]
    public void Calendar_moves_between_months_and_comes_back()
    {
        Calendar.ShowNextCommand.Execute(null);
        Assert.Equal("January 2027", Calendar.MonthName);
        Assert.DoesNotContain(Calendar.Days, day => day.IsToday);
        _time.Advance(TimeSpan.FromMinutes(1));
        Assert.Equal("January 2027", Calendar.MonthName);
        Calendar.ShowTodayCommand.Execute(null);
        Calendar.ShowPreviousCommand.Execute(null);
        Assert.Equal("November 2026", Calendar.MonthName);
    }

    [Fact]
    public void World_clocks_ignore_unknown_zones()
    {
        _settings.Update(settings => settings with
        {
            Clock = new() { HourFormat = HourFormat.Hour24, WorldClocks = ["Asia/Kolkata", "Mars/Olympus", "America/New_York"] },
        });
        Assert.Equal([new("Kolkata", "19:35", "+5.5 h"), new("New York", "09:05", "−5 h")], Calendar.WorldClocks);
    }

    [Fact]
    public void Every_suggested_zone_exists_in_windows() => Assert.All(
        WorldClock.SuggestedZones, zone => Assert.NotNull(WorldClock.For(zone, _time.GetUtcNow(), HourFormat.System, _text)));
}
