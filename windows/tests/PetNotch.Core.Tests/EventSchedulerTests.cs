using PetNotch.Core.Island;

namespace PetNotch.Tests;

public class EventSchedulerTests
{
    private readonly EventScheduler _scheduler = new(capacity: 4);

    [Fact]
    public void Highest_priority_wins_whatever_the_order()
    {
        Post("battery", IslandPriority.Critical, seconds: 4);
        Post("volume", IslandPriority.Medium, seconds: 2);

        AssertCurrent("battery");
    }

    [Fact]
    public void Temporary_event_covers_a_persistent_one_of_the_same_priority_and_gives_it_back()
    {
        Post("volume", IslandPriority.Low, seconds: 2);
        Post("media", IslandPriority.Low);

        AssertCurrent("volume");
        AssertCurrent("media", at: 2);
        Assert.Null(_scheduler.NextDeadline);
    }

    [Fact]
    public void Same_id_updates_the_event_and_renews_its_time()
    {
        Post("volume", IslandPriority.Medium, seconds: 2, content: "10 %");
        Post("volume", IslandPriority.Medium, seconds: 2, content: "20 %", at: 1.5);

        AssertCurrent("volume", at: 3);
        Assert.Equal("20 %", _scheduler.Current!.Content);
        AssertCurrent(null, at: 3.5);
    }

    [Fact]
    public void Interrupted_event_returns_with_the_time_it_had_left()
    {
        Post("volume", IslandPriority.Medium, seconds: 3);
        Post("battery", IslandPriority.Critical, seconds: 4, at: 1);

        AssertCurrent("battery", at: 4.9);
        AssertCurrent("volume", at: 5);
        Assert.Equal(Seconds(7), _scheduler.NextDeadline);
        AssertCurrent(null, at: 7);
    }

    [Fact]
    public void Interrupted_event_with_almost_no_time_left_does_not_flicker_back()
    {
        Post("volume", IslandPriority.Medium, seconds: 2);
        Post("battery", IslandPriority.Critical, seconds: 1, at: 1.8);

        AssertCurrent(null, at: 2.8);
    }

    [Fact]
    public void Event_that_waited_too_long_is_no_longer_news()
    {
        Post("battery", IslandPriority.Critical, seconds: 15);
        Post("volume", IslandPriority.Medium, seconds: 2);

        AssertCurrent(null, at: 15);
    }

    [Fact]
    public void Updating_a_persistent_activity_does_not_push_it_ahead()
    {
        Post("media", IslandPriority.Medium);
        Post("timer", IslandPriority.Medium);
        Post("media", IslandPriority.Medium, content: "next song");

        AssertCurrent("timer");
    }

    [Fact]
    public void Persistent_activity_expires_when_nobody_updates_it()
    {
        _scheduler.Post(new("media", "media", IslandPriority.Low, "") { ExpiresAfter = Seconds(30) }, Seconds(0));

        AssertCurrent("media", at: 29);
        AssertCurrent(null, at: 30);
    }

    [Fact]
    public void Queue_is_bounded_and_drops_the_least_important()
    {
        Post("critical", IslandPriority.Critical, seconds: 1);
        for (var i = 0; i < 20; i++) Post($"low{i}", IslandPriority.Low);

        AssertCurrent("critical");
        AssertCurrent("low19", at: 1);
        foreach (var i in Enumerable.Range(17, 3).Reverse()) _scheduler.Withdraw($"low{i}", Seconds(1));
        AssertCurrent(null, at: 1);
    }

    [Fact]
    public void Focus_hides_unimportant_events_but_not_ongoing_activities()
    {
        Post("timer", IslandPriority.Medium);
        _scheduler.MinimumPriority = IslandPriority.High;
        Post("volume", IslandPriority.Medium, seconds: 2);

        AssertCurrent("timer");
        Post("battery", IslandPriority.Critical, seconds: 2);
        AssertCurrent("battery");
    }

    [Fact]
    public void What_matters_waits_until_someone_can_see_it()
    {
        _scheduler.IsSeen = false;
        Post("battery", IslandPriority.High, seconds: 4);
        Post("volume", IslandPriority.Medium, seconds: 2);
        AssertCurrent(null, at: 3600);
        Assert.Null(_scheduler.NextDeadline);

        _scheduler.IsSeen = true;
        AssertCurrent("battery", at: 3600);
        Assert.Equal(Seconds(3604), _scheduler.NextDeadline);
        AssertCurrent(null, at: 3604);
    }

    [Fact]
    public void Event_that_was_hidden_halfway_returns_with_the_time_it_had_left()
    {
        Post("timer", IslandPriority.Low);
        Post("reminder", IslandPriority.High, seconds: 8);
        _scheduler.IsSeen = false;
        AssertCurrent("timer", at: 3);

        _scheduler.IsSeen = true;
        AssertCurrent("reminder", at: 100);
        AssertCurrent("timer", at: 105);
    }

    [Fact]
    public void Event_can_say_for_how_long_it_is_news()
    {
        _scheduler.IsSeen = false;
        _scheduler.Post(new("focus", "app", IslandPriority.High, "", Seconds(5)) { ExpiresAfter = Seconds(2) }, Seconds(0));
        _scheduler.Post(new("update", "app", IslandPriority.Low, "", Seconds(5)) { ExpiresAfter = Seconds(3600) }, Seconds(0));
        _scheduler.IsSeen = true;

        AssertCurrent("update", at: 2);
    }

    [Fact]
    public void Dismissed_activity_stays_away_until_it_begins_again()
    {
        Post("media", IslandPriority.Low);
        Post("timer", IslandPriority.Low);
        _scheduler.Dismiss(Seconds(0));
        Post("timer", IslandPriority.Low, content: "0:59", at: 1);
        AssertCurrent("media", at: 1);

        _scheduler.Withdraw("timer", Seconds(2));
        Post("timer", IslandPriority.Low, at: 3);
        AssertCurrent("timer", at: 3);
    }

    [Fact]
    public void Withdrawing_a_module_removes_only_its_events()
    {
        Post("media", IslandPriority.High);
        Post("timer", IslandPriority.Low);

        _scheduler.WithdrawModule("media", Seconds(0));

        AssertCurrent("timer");
    }

    private void Post(string id, IslandPriority priority, double? seconds = null, string content = "", double at = 0) =>
        _scheduler.Post(new(id, id, priority, content, seconds is { } value ? Seconds(value) : null), Seconds(at));

    private void AssertCurrent(string? id, double at = 0)
    {
        _scheduler.Advance(Seconds(at));
        Assert.Equal(id, _scheduler.Current?.Id);
    }

    private static TimeSpan Seconds(double value) => TimeSpan.FromSeconds(value);
}
