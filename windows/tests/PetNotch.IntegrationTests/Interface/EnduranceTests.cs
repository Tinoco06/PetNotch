using PetNotch.Core.Settings;

namespace PetNotch.Tests;

/// <summary>It stays open for weeks, so nothing that it does may leave something behind.</summary>
[Collection(nameof(WpfHost))]
public sealed class EnduranceTests(WpfHost host)
{
    private const int WarmUp = 3, Rounds = 12;
    private const long AllowedPerRound = 40_000;

    [Fact]
    public void A_lot_of_use_does_not_pile_up_memory() => host.Run(scene =>
    {
        scene.Fill();
        var closed = new List<WeakReference>();
        long before = 0;
        for (var round = 0; round < Rounds; round++)
        {
            if (round == WarmUp) before = MemoryInUse();
            UseEverything(scene, round);
            closed.AddRange([new(scene.SettingsWindow), new(scene.SettingsWindow!.DataContext)]);
        }
        Assert.InRange((MemoryInUse() - before) / (Rounds - WarmUp), long.MinValue, AllowedPerRound);
        // This test itself still holds the last window.
        Assert.Equal(2, closed.Count(reference => reference.IsAlive));
    });

    private static void UseEverything(Scene scene, int round)
    {
        var isEven = round % 2 == 0;
        scene.Audio.Set(new("speakers", "Speakers", isEven ? 0.4 : 0.6, false));
        scene.Media.Set(new([Samples.Song($"Track {round}", "Someone")]));
        scene.Performance.Set(Samples.Load with { Cpu = isEven ? 0.2 : 0.7 });
        scene.Settings.Update(settings => settings with { Appearance = settings.Appearance with { Theme = isEven ? AppTheme.Light : AppTheme.Dark } });
        scene.Settle();

        scene.Island.Open();
        foreach (var tab in scene.Panel.Tabs)
        {
            scene.Panel.SelectedTab = tab;
            scene.Settle();
        }
        scene.Island.Close();
        foreach (var page in new[] { "Modules", "Pets", "Productivity" }) scene.OpenSettings(page);
        scene.SettingsWindow!.Close();
        scene.Wait(3);
    }

    private static long MemoryInUse()
    {
        for (var pass = 0; pass < 3; pass++)
        {
            GC.Collect();
            GC.WaitForPendingFinalizers();
        }
        return GC.GetTotalMemory(forceFullCollection: true);
    }
}
