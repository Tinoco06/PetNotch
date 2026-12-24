using System.Text.Json.Nodes;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Time.Testing;
using PetNotch.Core.Island;
using PetNotch.Core.Settings;
using PetNotch.Infrastructure.Settings;

namespace PetNotch.Tests;

public sealed class SettingsTests : IDisposable
{
    private readonly FakeTimeProvider _time = new(new DateTimeOffset(2026, 5, 4, 10, 0, 0, TimeSpan.Zero));
    private readonly TemporaryFolder _folder = new();

    private string FilePath => _folder.File("settings.json");

    public void Dispose() => _folder.Dispose();

    private SettingsFile Open(SettingsMigrator? migrator = null) =>
        new(FilePath, migrator ?? SettingsMigrator.Default, _time, NullLogger<SettingsFile>.Instance);

    private SettingsService Serve() => new(Open(), _time, new ImmediateDispatcher());

    [Fact]
    public void Everything_survives_a_round_trip()
    {
        var settings = new PetNotchSettings
        {
            General = new() { Language = "es", FullscreenBehavior = FullscreenBehavior.Minimize, IsTrayIconVisible = false },
            Appearance = new() { Theme = AppTheme.Light, Accent = null, Opacity = 0.8, MonitorId = "monitor", RestMode = RestMode.Pet },
            Pet = new() { Size = PetSize.Large, SleepMinutes = 9 },
            Clock = new() { HourFormat = HourFormat.Hour24, WorldClocks = ["Asia/Tokyo"] },
            Shortcuts = new() { ToggleIsland = "Ctrl+Alt+N" },
            QuickActions = [new("Editor", @"C:\editor.exe")],
            Modules = [new("Volume") { IsEnabled = false, Priority = IslandPriority.High, DisplaySeconds = 4 }],
        };
        Open().Save(settings);
        var file = Open();
        Assert.Equal(settings, file.Load());
        Assert.Null(file.RescuedCopy);
        Assert.Contains("\"fullscreenBehavior\": \"minimize\"", File.ReadAllText(FilePath));
    }

    [Fact]
    public void First_run_uses_the_defaults_and_writes_nothing()
    {
        Assert.Equal(new(), Open().Load());
        Assert.False(File.Exists(FilePath));
    }

    [Theory]
    [InlineData("not json at all")]
    [InlineData("[1, 2]")]
    [InlineData("{ \"general\": ")]
    [InlineData("{ \"general\": {}, \"general\": {} }")]
    [InlineData("")]
    public void Unreadable_file_is_kept_aside_and_replaced(string contents)
    {
        File.WriteAllText(FilePath, contents);
        var file = Open();
        Assert.Equal(new(), file.Load());
        Assert.Equal(contents, File.ReadAllText(file.RescuedCopy!));
        Assert.EndsWith("settings.20260504-100000.json", file.RescuedCopy);

        // The replacement is fine, so it does not happen again.
        Assert.Equal(new(), file.Load());
        Assert.Null(file.RescuedCopy);
    }

    [Fact]
    public void A_file_that_cannot_be_opened_is_not_lost()
    {
        var chosen = new PetNotchSettings { General = new() { Language = "es" } };
        Open().Save(chosen);
        var file = Open();
        using (new FileStream(FilePath, FileMode.Open, FileAccess.ReadWrite, FileShare.None))
        {
            Assert.Equal(new(), file.Load());
            file.Save(new());
        }
        Assert.Equal(chosen, Open().Load());

        file.Save(new());
        Assert.Equal(new(), Open().Load());
        Assert.Contains("\"es\"", File.ReadAllText(file.RescuedCopy!));
    }

    [Fact]
    public void Wrong_section_does_not_cost_the_rest()
    {
        File.WriteAllText(FilePath, """
            {
              // Edited by hand.
              "general": { "language": "es" },
              "appearance": { "theme": "purple", "opacity": 0.7 },
              "pet": { "sleepMinutes": 500 },
              "clock": null,
              "quickActions": [ { "name": "No path" } ],
              "unknown": { "a": 1 },
            }
            """);
        var file = Open();
        var settings = file.Load();
        Assert.Equal(("es", 30), (settings.General.Language, settings.Pet.SleepMinutes));
        Assert.Equal((new(), new()), (settings.Appearance, settings.Clock));
        Assert.Empty(settings.QuickActions);
        Assert.NotNull(file.RescuedCopy);
    }

    [Theory]
    [InlineData("modules", "[null]")]
    [InlineData("quickActions", """[{ "name": "Notes", "path": "notes.exe" }, null]""")]
    [InlineData("clock", """{ "worldClocks": [null] }""")]
    public void A_list_with_nothing_in_one_of_its_places_is_damaged(string section, string value)
    {
        File.WriteAllText(FilePath, $$"""{ "general": { "language": "es" }, "{{section}}": {{value}} }""");
        var file = Open();
        Assert.Equal(new() { General = new() { Language = "es" } }, file.Load());
        Assert.NotNull(file.RescuedCopy);
    }

    [Fact]
    public void Missing_values_take_their_defaults()
    {
        File.WriteAllText(FilePath, """{ "schemaVersion": 1, "appearance": { "opacity": 0.7 } }""");
        var file = Open();
        Assert.Equal(new() { Appearance = new() { Opacity = 0.7 } }, file.Load());
        Assert.Null(file.RescuedCopy);
    }

    [Fact]
    public void Older_documents_go_through_every_step()
    {
        var migrator = new SettingsMigrator(
            document => document["pet"] = new JsonObject { ["petId"] = document["petName"]?.DeepClone() },
            document => document["pet"]!["petId"] = document["pet"]!["petId"]!.GetValue<string>().ToLowerInvariant());
        File.WriteAllText(FilePath, """{ "schemaVersion": 1, "petName": "NORI-2" }""");
        Assert.Equal("nori-2", Open(migrator).Load().Pet.PetId);

        var current = new JsonObject { ["schemaVersion"] = 3, ["petName"] = "KEPT" };
        Assert.False(migrator.Upgrade(current));
        Assert.Null(current["pet"]);
        Assert.Equal(PetNotchSettings.CurrentSchema, SettingsMigrator.Default.LatestSchema);
    }

    [Fact]
    public void File_of_a_newer_version_is_used_but_kept()
    {
        File.WriteAllText(FilePath, """{ "schemaVersion": 99, "general": { "language": "es" } }""");
        var file = Open();
        Assert.Equal("es", file.Load().General.Language);
        Assert.Contains("99", File.ReadAllText(file.RescuedCopy!));
    }

    [Fact]
    public void Changes_are_applied_at_once_and_written_together()
    {
        using var service = Serve();
        var changes = 0;
        using var _ = service.Subscribe(_ => changes++);
        for (var width = 100; width < 110; width++) service.Update(settings => settings with { Appearance = settings.Appearance with { Width = width } });
        Assert.Equal((10, false), (changes, File.Exists(FilePath)));

        _time.Advance(SettingsService.SaveDelay);
        Assert.Equal(109, Open().Load().Appearance.Width);
    }

    [Fact]
    public void Closing_writes_what_was_pending_and_values_are_kept_in_range()
    {
        using (var service = Serve()) service.Update(settings => settings with { Appearance = settings.Appearance with { Height = 9000 } });
        Assert.Equal(64, Open().Load().Appearance.Height);
        using (var service = Serve()) service.Reset();
        Assert.Equal(new(), Open().Load());
    }
}
