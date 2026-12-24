using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.Extensions.Logging;
using PetNotch.Core.Updates;

namespace PetNotch.Infrastructure.Updates;

/// <summary>One anonymous request to the public API of GitHub, made only when the user wants it.</summary>
public sealed partial class GitHubUpdateService(AppInfo app, HttpMessageHandler handler, ILogger<GitHubUpdateService> logger) : IUpdateService, IDisposable
{
    private const int MaximumResponse = 2 * 1024 * 1024, MaximumNotes = 4000;
    private const string Host = "github.com";

    /// <summary>The Mac version publishes in the same repository, and its tags start with the number.</summary>
    private const string TagPrefix = "windows-";

    private readonly HttpClient _client = new(handler) { Timeout = TimeSpan.FromSeconds(15), MaxResponseContentBufferSize = MaximumResponse };

    public async Task<UpdateResult> CheckAsync(bool includePrereleases, CancellationToken cancellation = default)
    {
        try
        {
            using var request = new HttpRequestMessage(HttpMethod.Get, $"https://api.github.com/repos{app.Repository.AbsolutePath}/releases?per_page=50");
            request.Headers.UserAgent.ParseAdd("PetNotch");
            request.Headers.Accept.ParseAdd("application/vnd.github+json");
            using var response = await _client.SendAsync(request, cancellation);
            response.EnsureSuccessStatusCode();
            return Newest(await response.Content.ReadFromJsonAsync<Release[]>(cancellation) ?? [], includePrereleases);
        }
        catch (Exception error) when (error is HttpRequestException or JsonException or TaskCanceledException { InnerException: TimeoutException })
        {
            LogFailure(logger, error.Message);
            return new UpdateResult.Failed();
        }
    }

    public void Dispose() => _client.Dispose();

    private UpdateResult Newest(IEnumerable<Release> releases, bool includePrereleases)
    {
        var newest = releases.Select(release => release.ToUpdate()).OfType<UpdateResult.Available>()
            .Where(release => includePrereleases || !release.Version.IsPrerelease)
            .MaxBy(release => release.Version);
        return newest is not null && newest.Version > app.Version ? newest : new UpdateResult.UpToDate();
    }

    [LoggerMessage(LogLevel.Warning, "The check for a new version failed: {Reason}")]
    private static partial void LogFailure(ILogger logger, string reason);

    private sealed record Release(
        [property: JsonPropertyName("tag_name")] string? Tag, [property: JsonPropertyName("html_url")] Uri? Page,
        string? Body, bool Draft, bool Prerelease)
    {
        /// <returns>Null for anything that is not a published version for Windows with a page on GitHub.</returns>
        public UpdateResult.Available? ToUpdate()
        {
            if (Draft || Page is not { IsAbsoluteUri: true, Scheme: "https", Host: Host }) return null;
            if (Tag?.StartsWith(TagPrefix, StringComparison.Ordinal) != true || !SemanticVersion.TryParse(Tag[TagPrefix.Length..], out var version)) return null;
            var notes = Body ?? "";
            return new(
                Prerelease && !version.IsPrerelease ? version with { Prerelease = "preview" } : version,
                Page, notes[..Math.Min(notes.Length, MaximumNotes)]);
        }
    }
}
