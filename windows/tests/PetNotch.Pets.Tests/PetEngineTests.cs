using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Time.Testing;
using PetNotch.Core.Island;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Pets;
using PetNotch.Pets.Behavior;
using PetNotch.Pets.Packs;

namespace PetNotch.Tests;

public sealed class PetEngineTests : IDisposable
{
    private const int Width = 60, SpriteWidth = 16, SpriteHeight = 12, Seed = 1;
    private static readonly TimeSpan DiveTime = TimeSpan.FromMilliseconds(480);

    private readonly TemporaryFolder _folder = new();
    private readonly FakeTimeProvider _time = new();
    private readonly FakeSettings _settings = new(new() { Pet = new() { PetId = "testy" } });
    private readonly FakeIsland _island = new();
    private readonly FakeSession _session = new();
    private readonly FocusMode _focus = new(new ImmediateDispatcher());
    private readonly PetLibrary _library;
    private readonly PetEngine _pet;
    private int _frames;

    public PetEngineTests()
    {
        var ui = new ImmediateDispatcher();
        _library = new(_folder.File("built-in"), _folder.File("user"), new(0, 1, 0), _ => true, NullLogger<PetLibrary>.Instance);
        _library.Install(new PetPackBuilder().ToArchive());
        _pet = new(_time, ui, _library, _settings, _island, _focus, new EnergySaver(ui, _settings, new FakePower(PowerState.Desktop)), _session, new Random(Seed));
        _pet.FrameChanged += () => _frames++;
    }

    public void Dispose()
    {
        _pet.Dispose();
        _folder.Dispose();
    }

    [Fact]
    public void It_comes_out_of_the_tide_line_and_lives_without_leaving_the_stage()
    {
        _pet.SetStage(Width, isVisible: true);
        Assert.Equal((PetBehavior.Entering, SpriteHeight), (_pet.Frame.Behavior, _pet.Frame.Sink));

        _time.Advance(DiveTime);
        Assert.Equal((PetBehavior.Idle, 0), (_pet.Frame.Behavior, _pet.Frame.Sink));

        _pet.FrameChanged += () => Assert.InRange(_pet.Frame.X, 0, Width - SpriteWidth);
        for (var step = 0; step < 6000; step++) _time.Advance(TimeSpan.FromMilliseconds(100));
        Assert.True(_frames > 200, $"{_frames}");
    }

    [Fact]
    public void Nothing_happens_while_nobody_can_see_it()
    {
        _pet.SetStage(Width, isVisible: true);
        _time.Advance(DiveTime);
        _pet.SetStage(Width, isVisible: false);
        _frames = 0;

        _time.Advance(TimeSpan.FromHours(2));

        Assert.Equal((0, PetBehavior.Hidden), (_frames, _pet.Frame.Behavior));
    }

    [Fact]
    public void Turning_it_off_or_removing_it_leaves_the_island_without_a_pet()
    {
        var changes = 0;
        _pet.PackChanged += () => changes++;
        _pet.SetStage(Width, isVisible: true);

        Change(pet => pet with { IsEnabled = false });
        Assert.Null(_pet.Pack);
        _frames = 0;
        _time.Advance(TimeSpan.FromMinutes(5));
        _pet.Click();
        Assert.Equal(0, _frames);

        Change(pet => pet with { IsEnabled = true });
        Assert.Equal("testy", _pet.Pack!.Manifest.Id);
        _library.Uninstall("testy");
        Assert.Equal((null, 3), (_pet.Pack, changes));
    }

    [Fact]
    public void Saving_energy_puts_it_to_sleep()
    {
        Settle();

        _settings.Update(s => s with { Performance = new() { BatterySaver = BatterySaverBehavior.AlwaysSave } });
        Assert.Equal(PetBehavior.Sleeping, _pet.Frame.Behavior);

        _settings.Update(s => s with { Performance = new() });
        Assert.Equal(PetBehavior.WakingUp, _pet.Frame.Behavior);
    }

    [Fact]
    public void It_wakes_up_with_the_computer()
    {
        Settle();
        for (var second = 0; second < 7200 && _pet.Frame.Behavior != PetBehavior.Sleeping; second++) _time.Advance(TimeSpan.FromSeconds(1));
        Assert.Equal(PetBehavior.Sleeping, _pet.Frame.Behavior);

        _session.Set(new(IsActive: true, ResumeCount: 1));

        Assert.Equal(PetBehavior.WakingUp, _pet.Frame.Behavior);
    }

    [Fact]
    public void It_looks_at_what_appears_on_the_island_once_and_reacts_to_clicks()
    {
        Settle();
        var volume = new IslandEvent("volume", ModuleIds.Volume, IslandPriority.Medium, "", TimeSpan.FromSeconds(2));
        _island.Show(IslandState.TemporaryEvent, volume);
        Assert.Equal(PetBehavior.Curious, _pet.Frame.Behavior);

        _pet.Click();
        Assert.Equal(PetBehavior.Reacting, _pet.Frame.Behavior);
        _island.Show(IslandState.TemporaryEvent, volume with { Content = "louder" });
        Assert.Equal(PetBehavior.Reacting, _pet.Frame.Behavior);
    }

    [Fact]
    public void Pointer_is_ignored_when_the_user_prefers_it()
    {
        Change(pet => pet with { ReactsToPointer = false });
        Settle();
        _pet.PointerMoved(3);
        Assert.Equal(PetBehavior.Idle, _pet.Frame.Behavior);

        Change(pet => pet with { ReactsToPointer = true });
        _pet.PointerMoved(3);
        Assert.Equal(PetBehavior.Curious, _pet.Frame.Behavior);
    }

    [Fact]
    public void Its_letters_are_never_seen_backwards()
    {
        Settle();
        _pet.PointerMoved(0);
        Assert.Equal((PetBehavior.Curious, true), (_pet.Frame.Behavior, _pet.Frame.FacesLeft));

        _settings.Update(s => s with { Performance = new() { BatterySaver = BatterySaverBehavior.AlwaysSave } });
        while (_pet.Frame.Behavior != PetBehavior.Sleeping) _time.Advance(TimeSpan.FromMilliseconds(100));
        Assert.False(_pet.Frame.FacesLeft);
        _pet.Click();
        Assert.Equal((PetBehavior.WakingUp, true), (_pet.Frame.Behavior, _pet.Frame.FacesLeft));
    }

    [Fact]
    public void Without_a_clip_for_running_its_legs_move_as_fast_as_it_does()
    {
        Settle();
        while (_pet.Frame.X < 20 || _pet.Frame.Behavior != PetBehavior.Idle) _time.Advance(TimeSpan.FromMilliseconds(100));
        _pet.SetStage(SpriteWidth, isVisible: true);
        _time.Advance(TimeSpan.FromMilliseconds(50));
        Assert.Equal((PetBehavior.Running, "walk.png", 1), (_pet.Frame.Behavior, _pet.Frame.File, _pet.Frame.Index));
    }

    [Fact]
    public void Faster_pet_does_everything_in_less_time()
    {
        Change(pet => pet with { AnimationSpeed = 2 });
        _pet.SetStage(Width, isVisible: true);

        _time.Advance(DiveTime / 2);

        Assert.Equal(PetBehavior.Idle, _pet.Frame.Behavior);
    }

    [Theory]
    [InlineData(1)]
    [InlineData(1.25)]
    [InlineData(1.5)]
    [InlineData(1.75)]
    [InlineData(2)]
    [InlineData(3)]
    public void Sprite_pixels_cover_whole_physical_ones_on_every_monitor(double displayScale)
    {
        foreach (var spriteHeight in new[] { 14, 16, 22, 24 })
        {
            var smaller = 0;
            foreach (var (size, height) in new[] { (PetSize.Small, 16), (PetSize.Medium, 32), (PetSize.Large, 48) })
            {
                var scale = PetScale.For(size, spriteHeight, displayScale);

                Assert.InRange(scale.ToUnits(spriteHeight), height * 0.75, height * 1.5);
                Assert.Equal(scale.PixelSize, scale.ToUnits(1) * displayScale, precision: 6);
                Assert.All(Enumerable.Range(0, 100), pixels => Assert.Equal(pixels, scale.ToSpritePixels(scale.ToUnits(pixels))));
                Assert.True(scale.PixelSize > smaller, $"{size} is not larger than the one before for {spriteHeight} rows.");
                smaller = scale.PixelSize;
            }
        }
    }

    [Fact]
    public void A_drawing_as_large_as_it_can_be_is_not_enlarged() =>
        Assert.All(Enum.GetValues<PetSize>(), size => Assert.Equal(1, PetScale.For(size, PetPackReader.MaximumCanvas, 1).PixelSize));

    private void Settle()
    {
        _pet.SetStage(Width, isVisible: true);
        _time.Advance(DiveTime);
        Assert.Equal(PetBehavior.Idle, _pet.Frame.Behavior);
    }

    private void Change(Func<PetSettings, PetSettings> change) => _settings.Update(settings => settings with { Pet = change(settings.Pet) });
}
