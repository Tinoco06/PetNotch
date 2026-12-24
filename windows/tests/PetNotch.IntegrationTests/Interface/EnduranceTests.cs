using PetNotch.Core.Settings;
using PetNotch.UI.Settings;

namespace PetNotch.Tests;

/// <summary>It stays open for weeks, so nothing that it does may leave something behind.</summary>
[Collection(nameof(WpfHost))]
public sealed class EnduranceTests(WpfHost host)
{
    private const int WarmUp = 3, Rounds = 12;
    private const long AllowedPerRound = 10_000;

    [Fact]
    public void A_lot_of_use_does_not_pile_up_memory() => host.Run(scene =>
    {
        scene.Fill();
        var memory = new List<long>();
        for (var round = 0; round < Rounds; round++)
        {
            UseEverything(scene, round);
            // WPF only cleans its own lists some time after a collection, so there is one in every round.
            memory.Add(MemoryInUse());
        }
        var perRound = (memory[^1] - memory[WarmUp - 1]) / (Rounds - WarmUp);
        var report = $"{perRound} bytes more in each round: {string.Join(", ", memory)}";
        TestContext.Current.TestOutputHelper?.WriteLine(report);
        Assert.True(perRound <= AllowedPerRound, report);
    });

    [Fact]
    public void Nothing_of_the_settings_stays_when_they_are_closed() => host.Run(scene =>
    {
        scene.Fill();
        var parts = OpenAndCloseSettings(scene);
        // The scene remembers the last window, so there has to be another one.
        scene.OpenSettings("General");
        Collect();
        Assert.Empty(parts.Select(part => part.Target?.GetType().Name).OfType<string>());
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

    private static WeakReference[] OpenAndCloseSettings(Scene scene)
    {
        scene.OpenSettings("General");
        var window = scene.SettingsWindow!;
        var model = (SettingsViewModel)window.DataContext;
        foreach (var page in model.Pages) scene.OpenSettings(page.Id);
        WeakReference[] parts = [new(window), new(model), .. model.Pages.Select(page => new WeakReference(page))];
        window.Close();
        return parts;
    }

    private static long MemoryInUse()
    {
        Collect();
        return GC.GetTotalMemory(forceFullCollection: true);
    }

    private static void Collect()
    {
        for (var pass = 0; pass < 3; pass++)
        {
            GC.Collect();
            GC.WaitForPendingFinalizers();
        }
    }
}
