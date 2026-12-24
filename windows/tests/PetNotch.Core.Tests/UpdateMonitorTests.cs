using Microsoft.Extensions.Time.Testing;
using PetNotch.Core.Modules;
using PetNotch.Core.Updates;

namespace PetNotch.Tests;

public sealed class UpdateMonitorTests : IDisposable
{
    private readonly FakeTimeProvider _time = new();
    private readonly FakeSettings _settings = new();
    private readonly FakeIsland _island = new();
    private readonly FakeUpdates _updates = new();
    private readonly UpdateMonitor _monitor;

    public UpdateMonitorTests() => _monitor = new(_updates, _settings, _island, new KeyText(), _time, new ImmediateDispatcher());

    public void Dispose() => _monitor.Dispose();

    [Fact]
    public void Nothing_is_asked_unless_the_user_wants_it()
    {
        _time.Advance(TimeSpan.FromDays(3));
        Assert.Equal(0, _updates.Requests);

        ChecksAutomatically(true);
        _time.Advance(TimeSpan.FromMinutes(1));
        Assert.Equal(1, _updates.Requests);

        ChecksAutomatically(false);
        _time.Advance(TimeSpan.FromDays(3));
        Assert.Equal(1, _updates.Requests);
    }

    [Fact]
    public void Each_new_version_is_mentioned_once()
    {
        _updates.Answer = New("1.1.0");
        ChecksAutomatically(true);
        _time.Advance(TimeSpan.FromMinutes(1));
        _time.Advance(TimeSpan.FromDays(1));
        Assert.Equal(2, _updates.Requests);
        Assert.Equal("1.1.0", Assert.IsType<CompactPresentation>(Assert.Single(_island.Posted).Content).Detail);

        _updates.Answer = New("1.2.0");
        _time.Advance(TimeSpan.FromDays(1));
        Assert.Equal(2, _island.Posted.Count);
    }

    [Fact]
    public async Task Check_by_hand_uses_the_chosen_channel_and_only_changes_the_settings_window()
    {
        var changes = 0;
        _updates.Answer = New("2.0.0");
        _settings.Update(s => s with { Updates = new() { IncludesPrereleases = true } });
        _monitor.Changed += () => changes++;

        await _monitor.CheckAsync();

        Assert.True(_updates.IncludedPrereleases);
        Assert.Equal((_updates.Answer, false, 2), (_monitor.Result, _monitor.IsChecking, changes));
        Assert.Empty(_island.Posted);
    }

    [Fact]
    public async Task Unexpected_failure_does_not_block_the_next_check()
    {
        _updates.Failure = new InvalidOperationException();
        await Assert.ThrowsAsync<InvalidOperationException>(_monitor.CheckAsync);
        _updates.Failure = null;

        await _monitor.CheckAsync();

        Assert.IsType<UpdateResult.UpToDate>(_monitor.Result);
    }

    private void ChecksAutomatically(bool value) => _settings.Update(s => s with { Updates = new() { ChecksAutomatically = value } });

    private static UpdateResult.Available New(string text)
    {
        Assert.True(SemanticVersion.TryParse(text, out var version));
        return new(version, new("https://github.com/o/r/releases"), "");
    }

    private sealed class FakeUpdates : IUpdateService
    {
        public UpdateResult Answer { get; set; } = new UpdateResult.UpToDate();
        public Exception? Failure { get; set; }
        public int Requests { get; private set; }
        public bool IncludedPrereleases { get; private set; }

        public Task<UpdateResult> CheckAsync(bool includePrereleases, CancellationToken cancellation = default)
        {
            Requests++;
            IncludedPrereleases = includePrereleases;
            return Failure is null ? Task.FromResult(Answer) : Task.FromException<UpdateResult>(Failure);
        }
    }
}
