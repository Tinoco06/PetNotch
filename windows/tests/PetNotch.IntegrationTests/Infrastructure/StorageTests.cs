using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Time.Testing;
using PetNotch.Infrastructure.Logging;
using PetNotch.Infrastructure.Storage;
using PetNotch.Modules.Reminders;
using PetNotch.Modules.Timers;

namespace PetNotch.Tests;

public sealed class StorageTests : IDisposable
{
    private readonly TemporaryFolder _folder = new();

    public void Dispose() => _folder.Dispose();

    private JsonStateStore Store => new(_folder.File("State"), new FakeTimeProvider(), NullLogger<JsonStateStore>.Instance);

    [Fact]
    public void State_of_the_modules_survives_a_round_trip()
    {
        var timers = new TimersState { CountdownMinutes = 5, Countdown = new(TimeSpan.FromSeconds(9), DateTimeOffset.UnixEpoch), Phase = PomodoroPhase.LongBreak };
        var reminders = new RemindersState([new(Guid.NewGuid(), "Water", new(2026, 5, 4, 10, 0, 0), Repetition.Weekdays)]);
        Store.Save("timers", timers);
        Store.Save("reminders", reminders);
        Assert.Equal(timers, Store.Load<TimersState>("timers"));
        Assert.Equal(reminders.Items, Store.Load<RemindersState>("reminders")!.Items);
    }

    [Fact]
    public void Missing_state_starts_again()
    {
        Assert.Null(Store.Load<TimersState>("timers"));
        Assert.False(Directory.Exists(_folder.File("State")));
    }

    [Fact]
    public void Reminders_with_nothing_in_one_of_their_places_start_again()
    {
        var store = Store;
        store.Save("reminders", new RemindersState([]));
        File.WriteAllText(Path.Combine(_folder.File("State"), "reminders.json"), """{ "items": [null] }""");
        Assert.Null(store.Load<RemindersState>("reminders"));
    }

    [Theory]
    [InlineData("{ \"round\": ", false)]
    [InlineData("{ \"round\": 3 }", true)]
    public void State_that_cannot_be_read_starts_again_but_is_kept_aside(string contents, bool isLocked)
    {
        var (store, path) = (Store, Path.Combine(_folder.File("State"), "timers.json"));
        store.Save("timers", new TimersState());
        File.WriteAllText(path, contents);
        using (isLocked ? new FileStream(path, FileMode.Open, FileAccess.ReadWrite, FileShare.None) : null)
        {
            Assert.Null(store.Load<TimersState>("timers"));
        }

        store.Save("timers", new TimersState());
        store.Save("timers", new TimersState());
        Assert.NotNull(store.Load<TimersState>("timers"));
        Assert.Equal(contents, File.ReadAllText(Assert.Single(Directory.GetFiles(_folder.File("State"), "timers.*.json"))));
    }

    [Fact]
    public void Portable_copy_keeps_its_data_beside_the_program()
    {
        Assert.EndsWith(@"AppData\Local\PetNotch", AppPaths.Detect(_folder.Path).Data);
        File.WriteAllText(_folder.File(AppPaths.PortableMarker), "");
        Assert.Equal(_folder.File("Data"), AppPaths.Detect(_folder.Path).Data);
        Assert.Equal(@"C:\elsewhere", AppPaths.Detect(_folder.Path, @"C:\elsewhere").Data);
    }

    [Fact]
    public void Log_rotates_before_growing_too_much()
    {
        using var provider = new FileLoggerProvider(_folder.Path, new FakeTimeProvider(), maximumSize: 2000);
        var logger = provider.CreateLogger("PetNotch.Some.Category");
        for (var i = 0; i < 100; i++) logger.LogWarning("Message number {Number}", i);
        logger.LogError(new InvalidOperationException("Broken"), "Failure");

        var current = File.ReadAllText(_folder.File(FileLoggerProvider.FileName));
        Assert.Contains("Error       Category: Failure", current);
        Assert.Contains("InvalidOperationException: Broken", current);
        Assert.InRange(new FileInfo(_folder.File(FileLoggerProvider.PreviousFileName)).Length, 1, 2200);
    }

    [Fact]
    public void Log_can_be_shared_without_telling_who_the_user_is()
    {
        var profile = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        using var provider = new FileLoggerProvider(_folder.Path, new FakeTimeProvider());
        provider.CreateLogger("Any").LogError(new IOException($"Access to '{profile}\\file' is denied"), "Failure in {Path}", profile.ToUpperInvariant());

        var log = File.ReadAllText(_folder.File(FileLoggerProvider.FileName));
        Assert.Contains(@"Failure in %USERPROFILE%", log);
        Assert.Contains(@"'%USERPROFILE%\file'", log);
        Assert.DoesNotContain(profile, log, StringComparison.OrdinalIgnoreCase);
    }

    [Fact]
    public void Log_that_cannot_be_written_is_not_an_error()
    {
        File.WriteAllText(_folder.File("Logs"), "A file where the folder should be");
        using var provider = new FileLoggerProvider(_folder.File("Logs"), TimeProvider.System);
        provider.CreateLogger("Any").LogError("Lost");
    }
}
