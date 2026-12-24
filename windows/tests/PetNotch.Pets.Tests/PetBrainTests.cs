using PetNotch.Core.Settings;
using PetNotch.Pets.Behavior;
using PetNotch.Pets.Packs;

namespace PetNotch.Tests;

public class PetBrainTests
{
    private const int Room = 60;

    private readonly PetBrain _brain = Create(seed: 7);
    private TimeSpan _now = TimeSpan.FromHours(1);

    [Fact]
    public void It_comes_up_when_the_island_appears_and_goes_with_it()
    {
        Assert.Equal(PetBehavior.Hidden, Behavior);

        _brain.SetStage(Room, isVisible: true, _now);
        Assert.Equal(PetBehavior.Entering, Behavior);
        Finish();
        Assert.Equal(PetBehavior.Idle, Behavior);

        _brain.SetStage(Room, isVisible: false, _now);
        Assert.Equal((PetBehavior.Hidden, null), (Behavior, _brain.Action.EndsAt));
    }

    [Theory]
    [InlineData(1)]
    [InlineData(2)]
    [InlineData(3)]
    public void Long_life_is_varied_and_never_leaves_the_stage(int seed)
    {
        var seen = Live(Create(seed), PetCircumstances.Default, steps: 3000);

        Assert.Superset(
            new HashSet<PetBehavior>
            {
                PetBehavior.Idle, PetBehavior.Walking, PetBehavior.Running, PetBehavior.Sitting, PetBehavior.Sleeping, PetBehavior.WakingUp,
                PetBehavior.Jumping, PetBehavior.Curious, PetBehavior.Playing, PetBehavior.Entering, PetBehavior.Exiting, PetBehavior.Hidden,
            },
            seen.Keys.ToHashSet());
    }

    [Fact]
    public void Same_seed_gives_the_same_life() =>
        Assert.Equal(Live(Create(5), PetCircumstances.Default, 500), Live(Create(5), PetCircumstances.Default, 500));

    [Fact]
    public void Playful_pet_moves_more_than_a_calm_one()
    {
        var playful = Live(Create(4), PetCircumstances.Default with { ActivityLevel = PetActivityLevel.Playful }, 2000);
        var calm = Live(Create(4), PetCircumstances.Default with { ActivityLevel = PetActivityLevel.Calm }, 2000);

        Assert.True(playful[PetBehavior.Walking] > calm[PetBehavior.Walking] * 1.5);
        Assert.True(calm[PetBehavior.Sleeping] > playful[PetBehavior.Sleeping]);
    }

    [Fact]
    public void Focus_keeps_it_still_and_music_makes_it_play()
    {
        var focused = Live(Create(4), PetCircumstances.Default with { Mood = PetMood.Focused }, 500);
        var musical = Live(Create(4), PetCircumstances.Default with { Mood = PetMood.Musical }, 500);

        Assert.DoesNotContain(PetBehavior.Walking, focused.Keys);
        Assert.DoesNotContain(PetBehavior.Jumping, focused.Keys);
        Assert.Contains(PetBehavior.Playing, musical.Keys);
        Assert.DoesNotContain(PetBehavior.Sleeping, musical.Keys);
    }

    [Fact]
    public void Saving_energy_puts_it_to_sleep_until_it_ends()
    {
        Settle();
        _brain.SetCircumstances(PetCircumstances.Default with { SavesEnergy = true }, _now);
        Assert.Equal((PetBehavior.Sleeping, null), (Behavior, _brain.Action.EndsAt));

        _brain.SetCircumstances(PetCircumstances.Default, _now);
        Assert.Equal(PetBehavior.WakingUp, Behavior);
    }

    [Fact]
    public void Clicks_surprise_it_then_make_it_jump_and_wake_it_up()
    {
        Settle();
        _brain.Click(_now);
        Assert.Equal(PetBehavior.Reacting, Behavior);
        _brain.Click(_now);
        Assert.Equal(PetBehavior.Jumping, Behavior);

        Finish();
        _brain.SetCircumstances(PetCircumstances.Default with { SavesEnergy = true }, _now);
        _brain.Click(_now);
        Assert.Equal(PetBehavior.WakingUp, Behavior);
    }

    [Fact]
    public void What_repeats_lasts_a_while_in_whole_loops_and_the_rest_is_seen_once()
    {
        Settle();
        _brain.Click(_now);
        Assert.Equal(TimeSpan.FromMilliseconds(2 * 125), _brain.Action.EndsAt - _now);
        _brain.Click(_now);
        Assert.Equal(TimeSpan.FromMilliseconds(4 * 4 * 200), _brain.Action.EndsAt - _now);
    }

    [Fact]
    public void What_it_has_no_clip_for_is_over_soon()
    {
        var slowToStand = new PetPackBuilder().WithManifest("\"fps\": 5, \"loop\": true, \"laps\": 3", "\"fps\": 0.1, \"loop\": true");
        var brain = new PetBrain(PetManifest.Parse(slowToStand.Read("manifest.json")), new Random(7));
        brain.SetStage(Room, isVisible: true, _now);
        brain.Advance(_now = brain.Action.EndsAt!.Value);

        brain.Notice(_now);

        Assert.Equal((PetBehavior.Curious, TimeSpan.FromSeconds(3)), (brain.Action.Behavior, brain.Action.EndsAt - _now));
    }

    [Fact]
    public void Moving_the_pointer_back_and_forth_is_petting()
    {
        Settle();
        for (var i = 0; i < 12; i++)
        {
            _brain.PointerMoved(i % 2 * 6, _now);
            _now += TimeSpan.FromMilliseconds(80);
        }

        Assert.Equal(PetBehavior.Petted, Behavior);
    }

    [Fact]
    public void Pointer_makes_it_curious_but_not_all_the_time()
    {
        Settle();
        _brain.PointerMoved(0, _now);
        Assert.Equal((PetBehavior.Curious, true), (Behavior, _brain.Action.FacesLeft));

        Finish();
        _now += TimeSpan.FromSeconds(1);
        _brain.PointerMoved(3, _now);
        Assert.Equal(PetBehavior.Idle, Behavior);
    }

    [Fact]
    public void It_runs_back_when_the_stage_shrinks()
    {
        Settle();
        while (_brain.Action.PositionAt(_now) < 20) Finish();

        _brain.SetStage(5, isVisible: true, _now);

        Assert.Equal((PetBehavior.Running, 5, true), (Behavior, _brain.Action.To, _brain.Action.FacesLeft));
        Assert.True(_brain.Action.EndsAt - _now <= TimeSpan.FromMilliseconds(240), "It would be in front of the text for too long.");
        Assert.True(_brain.Action.Pace > 1, "It runs with the legs of someone who walks.");
    }

    [Theory]
    [InlineData(PetBehavior.Exiting)]
    [InlineData(PetBehavior.Hidden)]
    [InlineData(PetBehavior.Entering)]
    public void It_does_not_come_back_early_because_the_stage_shrinks(PetBehavior behavior)
    {
        Settle();
        while (Behavior != PetBehavior.Exiting || _brain.Action.To < 20) Finish();
        while (Behavior != behavior) Finish();
        var end = _brain.Action.EndsAt;

        _brain.SetStage(5, isVisible: true, _now);

        Assert.Equal((behavior, end, 5, 5), (Behavior, _brain.Action.EndsAt, _brain.Action.From, _brain.Action.To));
    }

    [Fact]
    public void It_stays_in_its_place_beside_a_text()
    {
        var seen = Live(Create(4), PetCircumstances.Default, 1000, room: 6);

        Assert.DoesNotContain(PetBehavior.Walking, seen.Keys);
        Assert.DoesNotContain(PetBehavior.Exiting, seen.Keys);
        Assert.Contains(PetBehavior.Curious, seen.Keys);
    }

    [Fact]
    public void It_continues_its_nap_when_the_island_returns()
    {
        Settle();
        while (Behavior != PetBehavior.Sleeping) Finish();
        var end = _brain.Action.EndsAt;

        _brain.SetStage(Room, isVisible: false, _now);
        _now += TimeSpan.FromSeconds(1);
        _brain.SetStage(Room, isVisible: true, _now);

        Assert.Equal((PetBehavior.Sleeping, end), (Behavior, _brain.Action.EndsAt));
    }

    [Fact]
    public void Preferences_of_the_pack_change_its_character()
    {
        var manifest = Manifest() with { Behavior = new() { ["walk"] = 0 } };

        var seen = Live(new PetBrain(manifest, new Random(3)), PetCircumstances.Default, 500);

        Assert.DoesNotContain(PetBehavior.Walking, seen.Keys);
    }

    private PetBehavior Behavior => _brain.Action.Behavior;

    private static PetManifest Manifest() => PetManifest.Parse(new PetPackBuilder().Read("manifest.json"));
    private static PetBrain Create(int seed) => new(Manifest(), new Random(seed));

    private void Settle()
    {
        _brain.SetStage(Room, isVisible: true, _now);
        Finish();
    }

    private void Finish()
    {
        _now = _brain.Action.EndsAt!.Value;
        _brain.Advance(_now);
    }

    private static SortedDictionary<PetBehavior, int> Live(PetBrain brain, PetCircumstances circumstances, int steps, int room = Room)
    {
        var now = TimeSpan.FromHours(1);
        var seen = new SortedDictionary<PetBehavior, int>();
        brain.SetCircumstances(circumstances, now);
        brain.SetStage(room, isVisible: true, now);
        for (var i = 0; i < steps; i++)
        {
            var action = brain.Action;
            Assert.InRange(action.From, 0, room);
            Assert.InRange(action.To, 0, room);
            Assert.True(action.EndsAt > now, $"{action.Behavior} would never end.");
            seen[action.Behavior] = seen.GetValueOrDefault(action.Behavior) + 1;
            now = action.EndsAt.Value;
            brain.Advance(now);
        }
        return seen;
    }
}
