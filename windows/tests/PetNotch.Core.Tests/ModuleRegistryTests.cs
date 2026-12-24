using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Time.Testing;
using PetNotch.Core.Island;
using PetNotch.Core.Modules;
using PetNotch.Core.Threading;

namespace PetNotch.Tests;

public sealed class ModuleRegistryTests : IDisposable
{
    private readonly FakeSettings _settings = new();
    private readonly FakeIsland _island = new();
    private readonly FakeSource<int> _system = new(0);
    private readonly FakeTimeProvider _time = new();
    private readonly TestModule _volume, _bluetooth;
    private readonly ModuleRegistry _registry;

    public ModuleRegistryTests()
    {
        _volume = new("Volume", _system, _time);
        _bluetooth = new("Bluetooth", _system, _time, isEnabledByDefault: false);
        _registry = new([_volume, _bluetooth], _island, _settings, NullLogger<ModuleRegistry>.Instance);
    }

    public void Dispose() => _registry.Dispose();

    [Fact]
    public void Only_enabled_modules_are_initialized_and_started()
    {
        _registry.StartEnabled();

        Assert.Equal(["initialize", "start"], _volume.Calls);
        Assert.Empty(_bluetooth.Calls);
    }

    [Fact]
    public void Turning_a_module_off_releases_the_system_and_removes_its_events()
    {
        _registry.StartEnabled();
        Assert.Equal(1, _system.Starts);

        SetEnabled("Volume", false);

        Assert.Equal(1, _system.Stops);
        Assert.Equal(ModuleStatus.Stopped, _registry.StatusOf("Volume"));
        Assert.Contains("withdraw module Volume", _island.Calls);
    }

    [Fact]
    public void Module_can_be_turned_on_again_without_initializing_it_twice()
    {
        _registry.StartEnabled();
        SetEnabled("Volume", false);
        SetEnabled("Volume", true);

        Assert.Equal(["initialize", "start", "stop", "start"], _volume.Calls);
    }

    [Fact]
    public void Failing_module_does_not_affect_the_others()
    {
        _volume.FailsToStart = true;
        SetEnabled("Bluetooth", true);

        _registry.StartEnabled();

        Assert.Equal(ModuleStatus.Failed, _registry.StatusOf("Volume"));
        Assert.Equal(ModuleStatus.Running, _registry.StatusOf("Bluetooth"));
        Assert.Equal([_bluetooth], _registry.Running);
    }

    [Fact]
    public void Module_that_could_not_be_prepared_can_be_tried_again()
    {
        _volume.FailsToInitialize = true;
        _registry.StartEnabled();
        Assert.Equal(ModuleStatus.Failed, _registry.StatusOf("Volume"));

        _volume.FailsToInitialize = false;
        SetEnabled("Volume", false);
        SetEnabled("Volume", true);
        Assert.Equal(ModuleStatus.Running, _registry.StatusOf("Volume"));
        Assert.Equal(["initialize", "initialize", "start"], _volume.Calls);
    }

    [Fact]
    public void Failing_module_releases_what_it_had_already_taken()
    {
        _volume.FailsToRead = true;
        _registry.StartEnabled();
        Assert.Equal((ModuleStatus.Failed, 1, 1), (_registry.StatusOf("Volume"), _system.Starts, _system.Stops));
        Assert.Equal("stop", _volume.Calls[^1]);
    }

    [Theory]
    [InlineData("change")]
    [InlineData("event")]
    [InlineData("alarm")]
    public void Module_that_fails_later_on_is_turned_off_and_the_others_go_on(string cause)
    {
        SetEnabled("Bluetooth", true);
        _registry.StartEnabled();
        var changes = 0;
        _registry.Changed += () => changes++;

        _volume.FailsToRead = true;
        if (cause == "change") _system.Set(1);
        else if (cause == "event") _volume.Raise();
        else _time.Advance(TestModule.Wait);

        Assert.Equal((ModuleStatus.Failed, ModuleStatus.Running), (_registry.StatusOf("Volume"), _registry.StatusOf("Bluetooth")));
        Assert.Equal(1, changes);
        Assert.Equal(["initialize", "start", "stop"], _volume.Calls);
        Assert.Contains("withdraw module Volume", _island.Calls);
    }

    [Fact]
    public void Module_that_failed_is_not_heard_any_more()
    {
        _registry.StartEnabled();
        _volume.FailsToRead = true;
        _system.Set(1);
        var reads = _volume.Reads;

        _system.Set(2);
        _volume.Raise();
        _time.Advance(TestModule.Wait);
        _volume.Post(null);

        Assert.Equal(reads, _volume.Reads);
        Assert.Empty(_island.Posted);
    }

    [Fact]
    public void Alarms_and_events_of_a_module_end_when_it_is_turned_off()
    {
        _registry.StartEnabled();
        _time.Advance(TestModule.Wait);
        _volume.Raise();
        Assert.Equal(3, _volume.Reads);

        SetEnabled("Volume", false);
        _time.Advance(TestModule.Wait);
        _volume.Raise();
        Assert.Equal(3, _volume.Reads);
    }

    [Fact]
    public void Pausing_stops_everything_until_resumed()
    {
        _registry.StartEnabled();

        _registry.SetPaused(true);
        SetEnabled("Bluetooth", true);
        Assert.Equal((1, 1), (_system.Starts, _system.Stops));

        _registry.SetPaused(false);
        Assert.Equal(2, _system.Starts);
        Assert.Equal("start", _bluetooth.Calls[^1]);
    }

    [Fact]
    public void User_preferences_apply_to_posted_events()
    {
        _settings.Update(s => s.WithModule(new("Volume") { Priority = IslandPriority.High, DisplaySeconds = 7 }));
        _registry.StartEnabled();

        _volume.Post(null);
        _volume.Post(IslandPriority.Low);
        _volume.Post(IslandPriority.Critical);

        Assert.Equal([IslandPriority.High, IslandPriority.High, IslandPriority.Critical], _island.Posted.Select(e => e.Priority));
        Assert.All(_island.Posted, e => Assert.Equal(("Volume.level", TimeSpan.FromSeconds(7)), (e.Id, e.Duration)));
    }

    private void SetEnabled(string id, bool enabled) =>
        _settings.Update(s => s.WithModule(s.Module(id) with { IsEnabled = enabled }));

    private sealed class TestModule : ModuleBase, IIslandModule
    {
        public static readonly TimeSpan Wait = TimeSpan.FromSeconds(1);

        private readonly FakeSource<int> _system;
        private readonly Alarm _alarm;

        public TestModule(string id, FakeSource<int> system, TimeProvider time, bool isEnabledByDefault = true) : base(
            new(id, IconKind.Speaker, new(1, 0), IslandPriority.Medium, TimeSpan.FromSeconds(2), PanelPage.Now, 0, isEnabledByDefault)) =>
            (_system, _alarm) = (system, NewAlarm(time, new ImmediateDispatcher(), Read));

        private event Action? Raised;

        public List<string> Calls { get; } = [];
        public int Reads { get; private set; }
        public bool FailsToInitialize { get; set; }
        public bool FailsToStart { get; set; }
        public bool FailsToRead { get; set; }

        public void Post(IslandPriority? priority) => Context.Show("level", "", priority);
        public void Raise() => Raised?.Invoke();

        void IIslandModule.Initialize(IModuleContext context)
        {
            Calls.Add("initialize");
            if (FailsToInitialize) throw new InvalidOperationException("No driver.");
            Initialize(context);
        }

        protected override void OnStart()
        {
            Calls.Add("start");
            if (FailsToStart) throw new InvalidOperationException("No audio.");
            Watch(_system, _ => Read());
            Listen(handler => Raised += handler, handler => Raised -= handler, Read);
            _alarm.Set(Wait);
        }

        private void Read()
        {
            Reads++;
            if (FailsToRead) throw new InvalidOperationException("Not a level.");
        }

        protected override void OnStop() => Calls.Add("stop");
    }
}
