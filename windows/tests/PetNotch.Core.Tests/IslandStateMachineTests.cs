using PetNotch.Core.Island;

namespace PetNotch.Tests;

public class IslandStateMachineTests
{
    private static readonly IslandConditions Normal = new();
    private static readonly IslandEvent Volume = new("volume", "volume", IslandPriority.Medium, "", TimeSpan.FromSeconds(2));
    private static readonly IslandEvent Media = new("media", "media", IslandPriority.Low, "");

    private readonly IslandStateMachine _machine = new(new() { HoverDelay = At(200), LeaveDelay = At(400) });

    public static TheoryData<IslandConditions, IslandEvent?, IslandState> Situations => new()
    {
        { Normal with { IsEnabled = false }, Volume, IslandState.Hidden },
        { Normal with { IsSessionActive = false }, Media, IslandState.Hidden },
        { Normal with { RestMode = RestMode.Hidden }, null, IslandState.Hidden },
        { Normal with { RestMode = RestMode.Hidden }, Volume, IslandState.TemporaryEvent },
        { Normal with { RestMode = RestMode.Pet }, null, IslandState.Idle },
        { Normal with { RestMode = RestMode.Clock }, null, IslandState.Compact },
        { Normal with { RestMode = RestMode.Minimized }, null, IslandState.Minimized },
        { Normal, Volume, IslandState.TemporaryEvent },
        { Normal, Media, IslandState.PersistentActivity },
        { Normal with { IsMinimized = true }, Media, IslandState.Minimized },
        { Normal with { IsMinimized = true }, Volume, IslandState.TemporaryEvent },
        { Normal with { IsFullscreen = true }, Volume, IslandState.FullscreenSuppressed },
        { Normal with { IsFullscreen = true, FullscreenBehavior = FullscreenBehavior.Minimize }, Media, IslandState.Minimized },
        { Normal with { IsFullscreen = true, FullscreenBehavior = FullscreenBehavior.Show }, Media, IslandState.PersistentActivity },
    };

    [Theory]
    [MemberData(nameof(Situations))]
    public void Situation_determines_the_state(IslandConditions conditions, IslandEvent? activity, IslandState expected)
    {
        _machine.Update(conditions, activity);

        Assert.Equal(expected, _machine.Target);
    }

    [Fact]
    public void It_is_transitioning_until_the_interface_catches_up()
    {
        _machine.Update(Normal, null);
        Assert.Equal(IslandState.Transitioning, _machine.State);

        _machine.CompleteTransition(_machine.TransitionId);

        Assert.Equal(IslandState.Compact, _machine.State);
    }

    [Fact]
    public void Late_completion_of_an_interrupted_transition_is_ignored()
    {
        _machine.Update(Normal, null);
        var interrupted = _machine.TransitionId;
        _machine.Update(Normal, Volume);

        _machine.CompleteTransition(interrupted);

        Assert.Equal(IslandState.Transitioning, _machine.State);
        Assert.Equal((IslandState.Compact, IslandState.TemporaryEvent), (_machine.Previous, _machine.Target));
    }

    [Fact]
    public void Passing_over_the_island_does_not_open_it()
    {
        _machine.Update(Normal, null);
        _machine.PointerMoved(inside: true, At(0));
        _machine.PointerMoved(inside: false, At(150));
        _machine.Advance(At(5000));

        Assert.Equal(IslandState.Compact, _machine.Target);
    }

    [Fact]
    public void Hover_opens_the_preview_and_leaving_closes_it_after_a_grace_period()
    {
        _machine.Update(Normal, null);
        _machine.PointerMoved(inside: true, At(0));
        Assert.Equal(At(200), _machine.Deadline);
        _machine.Advance(At(200));
        Assert.Equal(IslandState.HoverPreview, _machine.Target);

        _machine.PointerMoved(inside: false, At(1000));
        _machine.PointerMoved(inside: true, At(1300));
        _machine.Advance(At(2000));
        Assert.Equal(IslandState.HoverPreview, _machine.Target);

        _machine.PointerMoved(inside: false, At(3000));
        _machine.Advance(At(3400));
        Assert.Equal(IslandState.Compact, _machine.Target);
        Assert.Null(_machine.Deadline);
    }

    [Fact]
    public void Panel_opened_from_the_keyboard_waits_for_the_pointer_to_come_and_go()
    {
        _machine.Update(Normal, null);
        _machine.Open();
        _machine.Advance(At(60_000));
        Assert.Equal(IslandState.Expanded, _machine.Target);

        _machine.PointerMoved(inside: true, At(61_000));
        _machine.PointerMoved(inside: false, At(62_000));
        _machine.Advance(At(62_400));

        Assert.Equal(IslandState.Compact, _machine.Target);
    }

    [Fact]
    public void Events_do_not_take_away_a_panel_the_user_opened()
    {
        _machine.Update(Normal, null);
        _machine.Open();
        _machine.Update(Normal, Volume);

        Assert.Equal(IslandState.Expanded, _machine.Target);
        _machine.Close();
        Assert.Equal(IslandState.TemporaryEvent, _machine.Target);
    }

    [Fact]
    public void Panel_does_not_reopen_by_itself_after_a_full_screen_application()
    {
        _machine.Update(Normal, null);
        _machine.PointerMoved(inside: true, At(0));
        _machine.Open();
        _machine.Update(Normal with { IsFullscreen = true }, null);
        _machine.Update(Normal, null);
        _machine.Advance(At(9000));

        Assert.Equal(IslandState.Compact, _machine.Target);
    }

    [Fact]
    public void Same_state_does_not_start_another_transition()
    {
        _machine.Update(Normal, null);
        var id = _machine.TransitionId;

        _machine.Update(Normal with { FullscreenBehavior = FullscreenBehavior.Show }, null);

        Assert.Equal(id, _machine.TransitionId);
    }

    private static TimeSpan At(double milliseconds) => TimeSpan.FromMilliseconds(milliseconds);
}
