using System.Windows.Input;
using Microsoft.Extensions.Time.Testing;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Updates;
using PetNotch.Modules.Reminders;
using PetNotch.UI.Settings;
using PetNotch.UI.Settings.Pages;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.Tests;

public sealed class SettingsRowTests
{
    private const ModifierKeys ControlAlt = ModifierKeys.Control | ModifierKeys.Alt;

    private readonly FakeTimeProvider _time = new(new DateTimeOffset(2026, 12, 23, 10, 42, 0, TimeSpan.Zero));
    private readonly ImmediateDispatcher _ui = new();
    private readonly FakeSettings _settings = new(new() { Shortcuts = new() { OpenSettings = "Ctrl+Alt+S" } });
    private readonly KeyText _text = new();

    /// <summary>Keeps a row up to date, as its page does while it is on screen.</summary>
    private T Show<T>(T row) where T : SettingsRow
    {
        _settings.Subscribe(_ => row.Refresh());
        row.Refresh();
        return row;
    }

    private ShortcutRow RecordShortcut(Key key, ModifierKeys modifiers)
    {
        var row = Show(new ShortcutRow(ShortcutAction.ToggleIsland, _settings, new ShortcutManager(new FakeHotkeys("Ctrl+Alt+M"), _settings), _text));
        row.Press(key, modifiers);
        Assert.False(row.HasKeys);
        row.RecordCommand.Execute(null);
        row.Press(Key.LeftCtrl, ModifierKeys.Control);
        Assert.True(row.IsRecording);
        row.Press(key, modifiers);
        Assert.False(row.IsRecording);
        return row;
    }

    [Fact]
    public void A_shortcut_is_recorded_and_removed()
    {
        var row = RecordShortcut(Key.N, ControlAlt);
        Assert.Equal(("Ctrl+Alt+N", null), (row.Label, row.Problem));
        Assert.Equal("Ctrl+Alt+N", _settings.Current.Shortcuts.ToggleIsland);
        row.ClearCommand.Execute(null);
        Assert.Null(_settings.Current.Shortcuts.ToggleIsland);
    }

    [Theory]
    [InlineData(Key.N, ModifierKeys.None, "Shortcuts.Invalid")]
    [InlineData(Key.N, ModifierKeys.Shift, "Shortcuts.Invalid")]
    [InlineData(Key.OemComma, ModifierKeys.Control, "Shortcuts.Invalid")]
    [InlineData(Key.S, ControlAlt, "Shortcuts.Repeated")]
    [InlineData(Key.M, ControlAlt, "Shortcuts.Taken")]
    [InlineData(Key.Escape, ModifierKeys.None, null)]
    public void A_combination_that_would_not_work_is_explained(Key key, ModifierKeys modifiers, string? problem)
    {
        var row = RecordShortcut(key, modifiers);
        Assert.Equal((problem, false), (row.Problem, row.HasKeys));
        Assert.Equal(problem == "Shortcuts.Taken", row.Alternative is not null);
    }

    [Fact]
    public void Another_combination_is_offered_for_one_that_is_taken()
    {
        var row = RecordShortcut(Key.M, ControlAlt);
        row.UseAlternativeCommand.Execute(null);
        Assert.Equal(("Alt+Shift+M", null), (_settings.Current.Shortcuts.ToggleIsland, row.Problem));
    }

    [Fact]
    public void Programs_are_added_and_removed()
    {
        var files = new FakeFiles();
        var row = Show(new QuickActionsRow(_settings, new FakeLauncher(), files, _text));
        void Add(string? path)
        {
            files.Choice = path;
            row.AddCommand.Execute(null);
        }

        Add(null);
        Assert.Empty(row.Entries);
        Add(@"C:\Tools\Editor.exe");
        Assert.Equal([new QuickAction("Editor", @"C:\Tools\Editor.exe")], _settings.Current.QuickActions);
        Add("missing.exe");
        Assert.Equal("QuickActions.NotAllowed", row.Problem);
        row.RemoveCommand.Execute(Assert.Single(row.Entries));
        Assert.Empty(_settings.Current.QuickActions);

        for (var i = 0; i < SettingsNormalizer.MaximumQuickActions; i++) Add($@"C:\Tools\{i}.exe");
        Assert.False(row.CanAdd);
    }

    [Fact]
    public void Cities_are_added_and_removed()
    {
        var row = Show(new WorldClocksRow(_settings, _text));
        foreach (var city in row.Cities.Take(SettingsNormalizer.MaximumWorldClocks)) row.Added = city;
        Assert.Equal((SettingsNormalizer.MaximumWorldClocks, false), (row.Entries.Count, row.CanAdd));
        Assert.Null(row.Added);
        row.RemoveCommand.Execute(row.Entries[0]);
        Assert.Equal(row.Cities.Skip(1).Take(row.Entries.Count).Select(city => city.Value), _settings.Current.Clock.WorldClocks);
    }

    [Fact]
    public void A_reminder_is_written_with_its_day_and_its_time()
    {
        var reminders = new ReminderList(_ui, new MemoryStore());
        var row = new RemindersRow(reminders, _settings, _time, _text);
        reminders.Subscribe(_ => row.Refresh());
        Assert.Equal("11:00 AM", row.Time);
        Assert.False(row.AddCommand.CanExecute(null));

        row.Text = "Water the plants";
        row.Time = "half past ten";
        row.AddCommand.Execute(null);
        Assert.Equal("Reminders.WrongTime", row.Problem);
        row.Time = "9:30 AM";
        row.AddCommand.Execute(null);
        Assert.Equal("Reminders.Past", row.Problem);

        (row.Day, row.Repetition) = (row.Days[1], row.Repetitions.Single(option => Equals(option.Value, Repetition.Daily)));
        row.AddCommand.Execute(null);
        var reminder = Assert.Single(reminders.Current);
        Assert.Equal(("Water the plants", new(2026, 12, 24, 9, 30, 0), Repetition.Daily), (reminder.Text, reminder.Next, reminder.Repetition));
        Assert.Equal(("", null), (row.Text, row.Problem));

        row.RemoveCommand.Execute(Assert.Single(row.Entries));
        Assert.Empty(reminders.Current);
    }

    [Fact]
    public void The_days_offered_follow_the_calendar()
    {
        var row = new RemindersRow(new(_ui, new MemoryStore()), _settings, _time, _text);
        _time.Advance(TimeSpan.FromDays(1));
        row.Refresh();
        Assert.Equal((new DateTime(2026, 12, 24), "Reminders.Today"), ((DateTime)row.Days[0].Value!, row.Days[0].Name));
        Assert.Equal(row.Days[0], row.Day);
    }

    [Fact]
    public void Resources_are_measured_only_while_someone_looks()
    {
        var process = new FakeProcess(_time);
        var row = new DiagnosticsRow(process, _time, _ui, _text);
        var watching = row.Measure();
        Assert.Equal(("48 MB", "…"), (row.Memory, row.Processor));
        _time.Advance(TimeSpan.FromSeconds(2));
        Assert.Equal((0.01 / Environment.ProcessorCount).ToString("P1", _text.Culture), row.Processor);
        Assert.Equal("0:00:02", row.Uptime);

        watching.Dispose();
        _time.Advance(TimeSpan.FromSeconds(10));
        Assert.Equal(2, process.Readings);
    }

    [Fact]
    public async Task A_new_version_is_shown_with_its_notes_and_its_page()
    {
        var (updates, launcher) = (new FakeUpdates(), new FakeLauncher());
        var row = new UpdateRow(new(updates, _settings, new FakeIsland(), _text, _time, _ui), launcher, _text);
        Assert.Equal(("Updates.Never", false), (row.Description, row.HasNewVersion));
        foreach (var (result, description) in new (UpdateResult, string)[]
        {
            (new UpdateResult.UpToDate(), "Updates.UpToDate"),
            (new UpdateResult.Failed(), "Updates.Failed"),
            (new UpdateResult.Available(new(0, 2, 0), new("https://github.com/someone/petnotch/releases/tag/windows-v0.2.0"), "## Added\n- **A pet**"), "Updates.Found"),
        })
        {
            updates.Result = result;
            await row.CheckCommand.ExecuteAsync(null);
            Assert.Equal(description, row.Description);
        }
        Assert.Equal((true, "Added\n- A pet"), (row.HasNewVersion, row.Notes));
        row.OpenPageCommand.Execute(null);
        Assert.Equal(["https://github.com/someone/petnotch/releases/tag/windows-v0.2.0"], launcher.Opened);
    }

    [Fact]
    public void The_project_and_the_people_who_make_it_are_one_click_away()
    {
        var (launcher, updates) = (new FakeLauncher(), new UpdateMonitor(new FakeUpdates(), _settings, new FakeIsland(), _text, _time, _ui));
        var page = new AboutPage(new(new(0, 1, 0), new("https://github.com/someone/petnotch")), updates, _settings, launcher, _text);
        foreach (var link in page.Groups[^1].Rows.OfType<ActionRow>()) link.RunCommand.Execute(null);
        Assert.Equal(["https://github.com/someone/petnotch", "https://github.com/someone/petnotch/graphs/contributors"], launcher.Opened);
    }

    [Fact]
    public void The_accent_is_chosen_or_typed()
    {
        var row = Show(new AccentRow(_settings, new FakePreferences(), _text));
        Assert.Equal("#F4B04F", row.Selected!.Value);
        row.Hex = "#12";
        Assert.Equal(("#12", "#F4B04F"), (row.Hex, _settings.Current.Appearance.Accent));
        row.Hex = " #12ab34 ";
        Assert.Equal(("#12AB34", null), (_settings.Current.Appearance.Accent, row.Selected));
        row.Selected = row.Swatches[^1];
        Assert.Null(_settings.Current.Appearance.Accent);
    }

    [Fact]
    public void What_cannot_be_undone_is_asked_twice()
    {
        var runs = 0;
        var row = new ActionRow("Title", null, "Do it", () => runs++, "Sure?");
        row.RunCommand.Execute(null);
        Assert.Equal((0, "Sure?"), (runs, row.Label));
        row.Refresh();
        row.RunCommand.Execute(null);
        row.RunCommand.Execute(null);
        Assert.Equal((1, "Do it"), (runs, row.Label));
    }

    [Fact]
    public void Notices_are_read_only_when_asked()
    {
        var row = new NoticesRow(_text);
        Assert.Empty(row.Text);
        row.IsExpanded = true;
        Assert.Contains("MIT License", row.Text);
        Assert.DoesNotContain("**", row.Text);
    }

    [Fact]
    public void A_monitor_that_is_not_connected_is_still_in_the_list()
    {
        var options = MonitorOptions.Read(new FakeDisplays(), "other", _text);
        Assert.Equal([null, "main", "other"], options.Select(option => (string?)option.Value));
        Assert.Equal("Appearance.Monitor.Missing", options[^1].Name);
        Assert.Equal(2, MonitorOptions.Read(new FakeDisplays(), "main", _text).Count);
    }

    [Theory]
    [InlineData("# Title\r\n\r\nA **bold** `word`", "Title\n\nA bold word")]
    [InlineData("One line\nthat goes on.\n\n- An item\n- Another\n  that goes on", "One line that goes on.\n\n- An item\n- Another\n  that goes on")]
    [InlineData("See [the page](https://example.com/a) or <https://example.com/b>.", "See the page (https://example.com/a) or https://example.com/b.")]
    public void Markdown_is_read_as_plain_text(string markdown, string expected) => Assert.Equal(expected, PlainText.FromMarkdown(markdown));
}
