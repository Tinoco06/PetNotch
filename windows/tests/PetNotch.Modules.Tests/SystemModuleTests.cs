using PetNotch.Core.Island;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Modules.Battery;
using PetNotch.Modules.Bluetooth;
using PetNotch.Modules.Network;
using PetNotch.Modules.Performance;
using PetNotch.Modules.QuickActions;
using PetNotch.Modules.Volume;

namespace PetNotch.Tests;

public sealed class SystemModuleTests
{
    private static readonly AudioState Speakers = new("1", "Speakers", 0.5, false);
    private static readonly PowerState Laptop = new(true, 80, false, false, false, TimeSpan.FromMinutes(125));

    private readonly KeyText _text = new();

    [Fact]
    public void Volume_shows_level_changes_and_new_devices()
    {
        var audio = new FakeAudio(Speakers);
        using var module = new VolumeModule(audio, _text);
        var context = module.Run();
        Assert.Empty(context.Shown);

        audio.Set(Speakers with { Level = 0.8 });
        Assert.Equal(new CompactPresentation(IconKind.VolumeHigh, "Module.Volume", "80%", 0.8, Tone.Accent), context.Last);

        audio.Set(Speakers with { Level = 0.8, IsMuted = true });
        Assert.Equal((IconKind.VolumeMute, "Volume.Muted", 0.0), (context.Last.Icon, context.Last.Title, context.Last.Progress));
        Assert.Equal((context.Last.Icon, context.Last.Detail), (module.Glance!.Icon, module.Glance.Text));

        audio.Set(new("2", "Headphones", 0.2, false));
        Assert.Equal(("device", "Headphones"), (context.Shown[^1].Key, context.Last.Title));
    }

    [Fact]
    public void Volume_announces_nothing_while_its_card_is_on_screen()
    {
        var audio = new FakeAudio(Speakers with { IsMuted = true });
        using var module = new VolumeModule(audio, _text);
        var context = module.Run();
        module.SetPanelVisible(true);
        var panel = Assert.IsType<VolumePanel>(module.Panel);

        panel.Level = 0.304;
        Assert.Equal(Speakers with { Level = 0.3 }, audio.Current);
        panel.IsMuted = true;
        Assert.True(audio.Current!.IsMuted);
        Assert.Empty(context.Shown);
    }

    [Fact]
    public void Volume_has_nothing_to_show_without_an_output()
    {
        using var module = new VolumeModule(new FakeAudio(null), _text);
        Assert.Empty(module.Run().Shown);
        Assert.Null(module.Panel);
        Assert.Null(module.Glance);
    }

    [Theory]
    [InlineData(0, false, IconKind.VolumeMute)]
    [InlineData(0.2, false, IconKind.VolumeLow)]
    [InlineData(0.5, false, IconKind.VolumeMedium)]
    [InlineData(1, false, IconKind.VolumeHigh)]
    [InlineData(1, true, IconKind.VolumeMute)]
    public void Volume_icon_follows_the_level(double level, bool isMuted, IconKind expected)
    {
        using var module = new VolumeModule(new FakeAudio(Speakers with { Level = level, IsMuted = isMuted }), _text);
        module.Run();
        Assert.Equal(expected, module.Glance!.Icon);
    }

    [Fact]
    public void Battery_announces_the_charger()
    {
        var power = new FakePower(Laptop);
        using var module = new BatteryModule(power, new FakeSettings(), _text);
        var context = module.Run();
        Assert.Empty(context.Shown);

        power.Set(Laptop with { IsPluggedIn = true, IsCharging = true });
        Assert.Equal(new CompactPresentation(IconKind.BatteryCharging, "Battery.PluggedIn", "80%", 0.8, Tone.Positive), context.Last);
        power.Set(Laptop);
        Assert.Equal("Battery.Unplugged", context.Last.Title);
    }

    [Fact]
    public void Battery_warns_once_per_level_with_growing_priority()
    {
        var power = new FakePower(Laptop with { Percent = 21 });
        using var module = new BatteryModule(power, new FakeSettings(), _text);
        var context = module.Run();

        foreach (var percent in new[] { 20, 19, 15 }) power.Set(Laptop with { Percent = percent });
        Assert.Equal(("low", IslandPriority.High), (Assert.Single(context.Shown).Key, context.Shown[0].Priority));

        foreach (var percent in new[] { 10, 9 }) power.Set(Laptop with { Percent = percent });
        Assert.Equal(2, context.Shown.Count);
        Assert.Equal((IslandPriority.Critical, Tone.Critical), (context.Shown[^1].Priority!.Value, context.Last.Tone));
    }

    [Fact]
    public void Battery_already_low_is_announced_at_start()
    {
        using var module = new BatteryModule(new FakePower(Laptop with { Percent = 4 }), new FakeSettings(), _text);
        Assert.Equal("Battery.Critical", module.Run().Last.Title);
    }

    [Fact]
    public void Battery_limits_come_from_settings()
    {
        var settings = new FakeSettings(new() { Battery = new() { LowPercent = 50, CriticalPercent = 30 } });
        using var module = new BatteryModule(new FakePower(Laptop with { Percent = 45 }), settings, _text);
        Assert.Equal("Battery.Low", module.Run().Last.Title);
    }

    [Fact]
    public void Battery_saver_changes_are_announced()
    {
        var power = new FakePower(Laptop);
        using var module = new BatteryModule(power, new FakeSettings(), _text);
        var context = module.Run();
        power.Set(Laptop with { IsBatterySaverOn = true });
        Assert.Equal(("Battery.Saver", "On"), (context.Last.Title, context.Last.Detail));
    }

    [Fact]
    public void Battery_stays_quiet_on_a_desktop()
    {
        var power = new FakePower(PowerState.Desktop);
        using var module = new BatteryModule(power, new FakeSettings(), _text);
        var context = module.Run();
        power.Set(PowerState.Desktop with { IsPluggedIn = false });
        Assert.Empty(context.Shown);
        Assert.Null(module.Panel);
        Assert.Null(module.Glance);
    }

    [Fact]
    public void Battery_card_only_estimates_time_when_windows_does()
    {
        var power = new FakePower(Laptop);
        using var module = new BatteryModule(power, new FakeSettings(), _text);
        module.Run();
        Assert.Equal("Battery.Remaining", Assert.IsType<StatusPanel>(module.Panel).Detail);
        power.Set(Laptop with { TimeRemaining = null });
        Assert.Equal("Battery.OnBattery", Assert.IsType<StatusPanel>(module.Panel).Detail);
    }

    [Fact]
    public void Network_announces_what_changed()
    {
        var home = new NetworkState(NetworkKind.WiFi, "Home", true);
        var network = new FakeNetwork();
        using var module = new NetworkModule(network, _text);
        var context = module.Run();
        Assert.Null(module.Panel);

        network.Set(home);
        Assert.Empty(context.Shown);
        network.Set(home with { HasInternet = false });
        Assert.Equal(new CompactPresentation(IconKind.WiFi, "Home", "Network.NoInternet", null, Tone.Warning), context.Last);
        network.Set(NetworkState.Offline);
        Assert.Equal((IconKind.Offline, "Network.Offline"), (context.Last.Icon, context.Last.Title));
        network.Set(new(NetworkKind.Ethernet, null, true));
        Assert.Equal("Network.Ethernet", context.Last.Title);
    }

    [Fact]
    public void Bluetooth_announces_devices_that_come_and_go()
    {
        var mouse = new BluetoothDeviceInfo("m", "Mouse", 60);
        var buds = new BluetoothDeviceInfo("b", "Buds", null);
        var bluetooth = new FakeBluetooth();
        using var module = new BluetoothModule(bluetooth, _text);
        var context = module.Run();
        Assert.Null(module.Panel);

        bluetooth.Set([mouse]);
        Assert.Empty(context.Shown);
        Assert.Equal("Mouse", Assert.IsType<StatusPanel>(module.Panel).Title);

        bluetooth.Set([mouse, buds]);
        Assert.Equal(("Buds", "Bluetooth.Connected"), (context.Last.Title, context.Last.Detail));
        Assert.Equal("Mouse, Buds", Assert.IsType<StatusPanel>(module.Panel).Detail);

        bluetooth.Set([buds with { BatteryPercent = 50 }]);
        Assert.Equal(("Mouse", "Bluetooth.Disconnected", 2), (context.Last.Title, context.Last.Detail, context.Shown.Count));
    }

    [Fact]
    public void Batteries_are_read_again_when_someone_looks_at_them()
    {
        var bluetooth = new FakeBluetooth();
        using var module = new BluetoothModule(bluetooth, _text);
        module.Run();
        module.SetPanelVisible(true);
        module.SetPanelVisible(false);
        Assert.Equal(1, bluetooth.Refreshes);
    }

    [Fact]
    public void Performance_has_everything_in_its_place_before_measuring()
    {
        var performance = new FakePerformance();
        using var module = new PerformanceModule(performance, new FakePower(PowerState.Desktop), _text);
        module.Run();
        var panel = Assert.IsType<PerformancePanel>(module.Panel);

        module.SetPanelVisible(true);
        Assert.Equal(["—", "—", "—", "—"], panel.Meters.Select(meter => meter.Value));
        Assert.Equal(("—", "—"), (panel.Download, panel.Upload));

        performance.Set(new(0.5, 0.5, 8_000_000_000, 16_000_000_000, 0.1, 0.2, 0, 0));
        Assert.Equal(["50%", "7.5 GB / 14.9 GB", "10%", "20%"], panel.Meters.Select(meter => meter.Value));
        Assert.Equal([0.5], panel.History);

        module.SetPanelVisible(false);
        performance.Set(null);
        module.SetPanelVisible(true);
        Assert.Empty(panel.History);
    }

    [Fact]
    public void Performance_includes_the_battery_of_a_laptop()
    {
        var power = new FakePower(PowerState.Desktop);
        using var module = new PerformanceModule(new FakePerformance(), power, _text);
        module.Run();
        var panel = Assert.IsType<PerformancePanel>(module.Panel);
        Assert.Null(panel.Battery);

        power.Set(Laptop);
        Assert.Equal(new(IconKind.Battery, "80%"), panel.Battery);
        power.Set(Laptop with { IsPluggedIn = true, Percent = 81 });
        Assert.Equal(new(IconKind.Plug, "81%"), panel.Battery);
    }

    [Fact]
    public void Performance_measures_only_while_watched()
    {
        var performance = new FakePerformance();
        using var module = new PerformanceModule(performance, new FakePower(PowerState.Desktop), _text);
        module.Run();
        Assert.Equal(0, performance.Starts);

        module.SetPanelVisible(true);
        performance.Set(new(0.5, 0.25, 8L << 30, 32L << 30, 0.95, null, 1536, 0));
        var panel = Assert.IsType<PerformancePanel>(module.Panel);
        Assert.Equal(["Performance.Cpu", "Performance.Memory", "Performance.Gpu"], panel.Meters.Select(meter => meter.Name));
        Assert.Equal(["50%", "8.0 GB / 32.0 GB", "95%"], panel.Meters.Select(meter => meter.Value));
        Assert.Equal((Tone.Critical, "2 KB/s", "0 B/s"), (panel.Meters[2].Tone, panel.Download, panel.Upload));
        Assert.Equal([0.5], panel.History);

        module.SetPanelVisible(false);
        Assert.Equal((1, 1), (performance.Starts, performance.Stops));
        module.SetPanelVisible(true);
        module.Stop();
        Assert.Equal((2, 2), (performance.Starts, performance.Stops));
    }

    [Fact]
    public void Quick_actions_open_tools_and_the_programs_of_the_user()
    {
        var launcher = new FakeLauncher();
        var application = new FakeApplication();
        var settings = new FakeSettings(new() { QuickActions = [new("Editor", @"C:\editor.exe"), new("Gone", "missing.exe")] });
        using var module = new QuickActionsModule(launcher, application, settings, _text);
        var context = module.Run();

        var items = Assert.IsType<QuickActionsPanel>(module.Panel).Items;
        foreach (var item in items) item.Command.Execute(null);
        Assert.Equal(["settings", "tasks", "files", @"C:\editor.exe"], launcher.Opened);
        Assert.Equal(["toggle"], application.Calls);
        Assert.Equal(("QuickActions.TaskManager", "QuickActions.TaskManager.Label"), (items[1].Name, items[1].Label));
        Assert.Equal(("Editor", "Editor"), (items[4].Name, items[4].Label));
        Assert.Equal(("Gone", "QuickActions.Missing"), (context.Last.Title, context.Last.Detail));
    }

    [Fact]
    public void Modules_stop_listening_when_stopped_and_tell_when_they_change()
    {
        var power = new FakePower(Laptop);
        using var module = new BatteryModule(power, new FakeSettings(), _text);
        var changes = 0;
        module.Changed += () => changes++;
        module.Run();
        power.Set(Laptop with { Percent = 79 });
        Assert.Equal(1, changes);
        module.Stop();
        Assert.Equal((1, 1), (power.Starts, power.Stops));
    }
}
