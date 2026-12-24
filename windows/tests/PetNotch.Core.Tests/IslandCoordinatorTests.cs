using System.Collections.Concurrent;
using Microsoft.Extensions.Time.Testing;
using PetNotch.Core.Island;
using PetNotch.Core.Threading;

namespace PetNotch.Tests;

public sealed class IslandCoordinatorTests : IDisposable
{
    private readonly FakeTimeProvider _time = new();
    private readonly FakeSettings _settings = new();
    private readonly FakeSession _session = new();
    private readonly FakeFullscreen _fullscreen = new();
    private readonly FocusMode _focus = new(new ImmediateDispatcher());
    private readonly IslandCoordinator _island;

    public IslandCoordinatorTests() => _island = Create(new ImmediateDispatcher());

    public void Dispose() => _island.Dispose();

    [Fact]
    public void Temporary_event_leaves_on_its_own_and_the_previous_activity_returns()
    {
        _island.Post(Activity("media"));
        _island.Post(Temporary("volume", seconds: 2));
        Assert.Equal(("volume", IslandState.TemporaryEvent), Shown);

        _time.Advance(TimeSpan.FromSeconds(2.01));

        Assert.Equal(("media", IslandState.PersistentActivity), Shown);
    }

    [Fact]
    public void Hover_opens_after_a_moment_without_any_polling()
    {
        _island.PointerMoved(inside: true);
        _time.Advance(TimeSpan.FromMilliseconds(100));
        Assert.Equal(IslandState.Compact, _island.Snapshot.Target);

        _time.Advance(TimeSpan.FromMilliseconds(150));

        Assert.Equal(IslandState.HoverPreview, _island.Snapshot.Target);
    }

    [Fact]
    public void Full_screen_and_locked_session_hide_the_island_and_give_it_back()
    {
        _fullscreen.Set(true);
        Assert.Equal(IslandState.FullscreenSuppressed, _island.Snapshot.Target);
        _session.Set(new(IsActive: false, ResumeCount: 0));
        Assert.Equal(IslandState.Hidden, _island.Snapshot.Target);

        _session.Set(new(IsActive: true, ResumeCount: 1));
        _fullscreen.Set(false);

        Assert.Equal(IslandState.Compact, _island.Snapshot.Target);
    }

    [Fact]
    public void Warnings_wait_for_the_island_to_be_visible()
    {
        _fullscreen.Set(true);
        _island.Post(new("battery", "battery", IslandPriority.Critical, "", TimeSpan.FromSeconds(4)));
        _time.Advance(TimeSpan.FromHours(1));
        _fullscreen.Set(false);
        Assert.Equal(("battery", IslandState.TemporaryEvent), Shown);
    }

    [Fact]
    public void Settings_apply_immediately()
    {
        _settings.Update(s => s with { Appearance = s.Appearance with { RestMode = RestMode.Pet } });
        Assert.Equal(IslandState.Idle, _island.Snapshot.Target);

        _settings.Update(s => s with { General = s.General with { IsIslandEnabled = false } });
        Assert.Equal(IslandState.Hidden, _island.Snapshot.Target);
    }

    [Fact]
    public void Focus_mode_keeps_unimportant_events_away()
    {
        _focus.Toggle();
        _island.Post(Temporary("volume", seconds: 2));
        Assert.Equal(IslandState.Compact, _island.Snapshot.Target);

        _focus.Toggle();
        Assert.Equal(IslandState.TemporaryEvent, _island.Snapshot.Target);
    }

    [Fact]
    public void Dismiss_undoes_the_nearest_thing()
    {
        _island.Post(Activity("media"));
        _island.Open();

        _island.Dismiss();
        Assert.Equal(IslandState.PersistentActivity, _island.Snapshot.Target);
        _island.Dismiss();
        Assert.Equal(IslandState.Compact, _island.Snapshot.Target);
        _island.Dismiss();
        Assert.Equal(IslandState.Minimized, _island.Snapshot.Target);
        _island.Open();
        _island.Close();
        Assert.Equal(IslandState.Compact, _island.Snapshot.Target);
    }

    [Fact]
    public void Dismiss_never_touches_what_cannot_be_seen()
    {
        _island.Post(Activity("media"));
        _fullscreen.Set(true);
        _island.Dismiss();
        _fullscreen.Set(false);
        Assert.Equal(("media", IslandState.PersistentActivity), Shown);

        _island.SetMinimized(true);
        _island.Dismiss();
        _island.SetMinimized(false);
        Assert.Equal(("media", IslandState.PersistentActivity), Shown);
    }

    [Fact]
    public void All_listeners_see_the_same_order_even_if_one_reacts()
    {
        List<int> first = [], second = [];
        _island.Changed += snapshot =>
        {
            first.Add(snapshot.TransitionId);
            if (snapshot.State == IslandState.Transitioning) _island.CompleteTransition(snapshot.TransitionId);
        };
        _island.Changed += snapshot => second.Add(snapshot.TransitionId);

        _island.Post(Activity("media"));
        _island.Withdraw("media");

        Assert.Equal(first, second);
        Assert.Equal(second.Order(), second);
        Assert.Equal(IslandState.Compact, _island.Snapshot.State);
    }

    [Fact]
    public async Task Events_can_be_posted_from_any_thread()
    {
        var queue = new QueueDispatcher();
        using var island = Create(queue);
        queue.RunAll();

        await Task.WhenAll(Enumerable.Range(0, 20).Select(i => Task.Run(() => island.Post(Activity($"activity{i}")))));
        Assert.Null(island.Snapshot.Activity);
        queue.RunAll();

        Assert.NotNull(island.Snapshot.Activity);
    }

    private (string?, IslandState) Shown => (_island.Snapshot.Activity?.Id, _island.Snapshot.Target);

    private IslandCoordinator Create(IUiDispatcher ui) =>
        new(_time, ui, new EventScheduler(), _settings, _session, _fullscreen, _focus);

    private static IslandEvent Activity(string id) => new(id, id, IslandPriority.Low, "");

    private static IslandEvent Temporary(string id, double seconds) =>
        new(id, id, IslandPriority.Medium, "", TimeSpan.FromSeconds(seconds));

    private sealed class QueueDispatcher : IUiDispatcher
    {
        private readonly ConcurrentQueue<Action> _actions = [];

        public bool CheckAccess() => false;
        public void Post(Action action) => _actions.Enqueue(action);

        public void RunAll()
        {
            while (_actions.TryDequeue(out var action)) action();
        }
    }
}
