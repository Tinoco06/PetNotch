using System.Globalization;
using Microsoft.Extensions.Time.Testing;
using PetNotch.Core.Threading;

namespace PetNotch.Tests;

public sealed class TimeTests
{
    private readonly FakeTimeProvider _time = new();

    [Fact]
    public void An_alarm_rings_once_and_only_as_it_was_set_last()
    {
        var rings = 0;
        using var alarm = new Alarm(_time, new ImmediateDispatcher(), () => rings++);
        alarm.Set(TimeSpan.FromSeconds(1));
        alarm.Set(TimeSpan.FromSeconds(3));
        _time.Advance(TimeSpan.FromSeconds(2));
        Assert.Equal(0, rings);
        _time.Advance(TimeSpan.FromSeconds(10));
        Assert.Equal(1, rings);

        alarm.Set(TimeSpan.FromSeconds(1));
        alarm.Set(null);
        _time.Advance(TimeSpan.FromSeconds(10));
        Assert.Equal(1, rings);
    }

    /// <summary>In Madrid the clock goes from 2:00 to 3:00 on March 28, 2027, and from 3:00 to 2:00 on October 25, 2026.</summary>
    [Theory]
    [InlineData("2027-03-27 19:00", "2027-03-28 07:00", 600)]
    [InlineData("2027-03-28 00:30", "2027-03-28 02:30", 60)]
    [InlineData("2026-10-24 18:00", "2026-10-25 07:00", 720)]
    [InlineData("2026-10-24 18:00", "2026-10-25 02:30", 390)]
    [InlineData("2026-10-25 01:10", "2026-10-25 02:30", 20)]
    [InlineData("2026-10-25 05:00", "2026-10-25 05:59", 0)]
    public void Time_that_is_left_takes_clock_changes_into_account(string utcNow, string local, int minutes)
    {
        _time.SetLocalTimeZone(TimeZoneInfo.FindSystemTimeZoneById("Europe/Madrid"));
        _time.SetUtcNow(DateTimeOffset.Parse(utcNow, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal));
        Assert.Equal(TimeSpan.FromMinutes(minutes), _time.GetTimeUntil(DateTime.Parse(local, CultureInfo.InvariantCulture)));
    }

    /// <summary>Otherwise an alarm that waits for that moment would ring over and over again.</summary>
    [Fact]
    public void What_has_not_come_yet_always_leaves_time_to_wait_in_every_zone()
    {
        var start = new DateTimeOffset(2026, 1, 1, 0, 0, 0, TimeSpan.Zero);
        foreach (var zone in TimeZoneInfo.GetSystemTimeZones())
        {
            var changes = Enumerable.Range(0, 730).Select(day => start.AddDays(day)).Where(day => zone.GetUtcOffset(day) != zone.GetUtcOffset(day.AddDays(1)));
            foreach (var now in changes.SelectMany(day => Enumerable.Range(0, 24 * 4).Select(quarter => day.AddMinutes(15 * quarter).AddSeconds(1))))
            {
                var time = new FakeTimeProvider(now);
                time.SetLocalTimeZone(zone);
                foreach (var minutes in (int[])[1, 14, 29, 59, 61, 119])
                {
                    var next = time.GetLocalNow().DateTime.AddMinutes(minutes);
                    Assert.True(time.GetTimeUntil(next) > TimeSpan.Zero, $"{zone.Id}, {now:u}, {next:s}");
                }
            }
        }
    }
}
