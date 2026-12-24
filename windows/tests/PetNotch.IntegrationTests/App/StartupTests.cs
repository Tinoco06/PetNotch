using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Time.Testing;
using PetNotch.App;
using PetNotch.Core.Island;

namespace PetNotch.Tests;

public sealed class StartupTests
{
    [Fact]
    public void The_command_line_is_understood()
    {
        Assert.Equal(new(), StartupOptions.Parse([]));
        Assert.Equal(new() { OpensSettings = true, IsBackground = true }, StartupOptions.Parse(["--settings", "--background", "--unknown"]));
        Assert.Equal(
            new() { ClosesOther = true, PreviousProcess = 42, DataFolder = @"C:\Some data" },
            StartupOptions.Parse(["--quit", "--restart", "42", "--data", @"C:\Some data"]));
        Assert.Equal(new(), StartupOptions.Parse(["--restart", "soon"]));
        Assert.Equal(new(), StartupOptions.Parse(["--data"]));
    }

    [Fact]
    public void The_next_copy_waits_for_this_one_and_uses_the_same_files()
    {
        var next = StartupOptions.Parse(new StartupOptions { DataFolder = @"C:\Data", OpensSettings = true }.ForNextCopy());
        Assert.Equal(new() { PreviousProcess = Environment.ProcessId, DataFolder = @"C:\Data" }, next);
    }

    [Fact]
    public void Copies_with_other_files_do_not_know_about_each_other()
    {
        static string NameOf(string? folder) => new StartupOptions { DataFolder = folder }.InstanceName;
        Assert.Equal("PetNotch", NameOf(null));
        Assert.Equal(NameOf(@"C:\Data"), NameOf(@"c:\other\..\DATA"));
        Assert.Equal(3, new[] { NameOf(null), NameOf(@"C:\Data"), NameOf(@"C:\Other") }.Distinct().Count());
    }

    [Fact]
    public void A_few_errors_are_tolerated_but_not_many_together()
    {
        var time = new FakeTimeProvider();
        var policy = new ErrorPolicy(time, NullLogger<ErrorPolicy>.Instance);
        policy.MarkStarted();
        for (var i = 0; i < ErrorPolicy.Tolerated; i++) Assert.True(policy.Accept(new InvalidOperationException()));
        Assert.False(policy.Accept(new InvalidOperationException()));
        time.Advance(ErrorPolicy.Memory + TimeSpan.FromSeconds(1));
        Assert.True(policy.Accept(new InvalidOperationException()));
    }

    [Fact]
    public void An_error_while_starting_is_never_tolerated() =>
        Assert.False(new ErrorPolicy(TimeProvider.System, NullLogger<ErrorPolicy>.Instance).Accept(new InvalidOperationException()));

    [Theory]
    [InlineData(IslandState.Compact, true, true, 1, 0)]
    [InlineData(IslandState.FullscreenSuppressed, true, true, 1, 1)]
    [InlineData(IslandState.Hidden, false, true, 0, 1)]
    [InlineData(IslandState.Hidden, true, false, 1, 0)]
    public void Windows_notifies_only_what_the_island_cannot_show(IslandState state, bool playsSound, bool notifies, int sounds, int notifications)
    {
        var settings = new FakeSettings(new() { Productivity = new() { PlaysSound = playsSound, NotifiesWhenHidden = notifies } });
        var (island, player, tray) = (new FakeIsland(), new FakeSounds(), new FakeTray());
        island.Show(state);
        new UserNotifier(settings, island, player, tray).Alert("Title", "Message");
        Assert.Equal((sounds, notifications), (player.Alerts, tray.Notifications.Count));
    }
}
