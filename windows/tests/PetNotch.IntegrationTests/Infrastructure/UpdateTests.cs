using System.Net;
using Microsoft.Extensions.Logging;
using PetNotch.Core.Updates;
using PetNotch.Infrastructure.Logging;
using PetNotch.Infrastructure.Updates;

namespace PetNotch.Tests;

public sealed class UpdateTests : IDisposable
{
    private const string Releases = """
        [
          { "tag_name": "windows-v9.0.0", "html_url": "https://github.com/o/r/releases/9", "body": "", "draft": true, "prerelease": false },
          { "tag_name": "v7.0.0", "html_url": "https://github.com/o/r/releases/7", "body": "For the Mac", "draft": false, "prerelease": false },
          { "tag_name": "windows-v1.3.0-beta.2", "html_url": "https://github.com/o/r/releases/3", "body": "Beta", "draft": false, "prerelease": true },
          { "tag_name": "windows-nightly", "html_url": "https://github.com/o/r/releases/n", "body": "", "draft": false, "prerelease": false },
          { "tag_name": "windows-v8.0.0", "html_url": "https://example.com/fake", "body": "", "draft": false, "prerelease": false },
          { "tag_name": "windows-v1.2.0", "html_url": "https://github.com/o/r/releases/2", "body": "Notes", "draft": false, "prerelease": false },
          { "tag_name": "windows-v1.1.0", "html_url": "https://github.com/o/r/releases/1", "body": null, "draft": false, "prerelease": false }
        ]
        """;

    private readonly TemporaryFolder _folder = new();

    public void Dispose() => _folder.Dispose();

    private sealed class FakeServer(Func<HttpRequestMessage, HttpResponseMessage> respond) : HttpMessageHandler
    {
        public List<Uri> Requests { get; } = [];

        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellation)
        {
            Requests.Add(request.RequestUri!);
            return Task.FromResult(respond(request));
        }
    }

    private static FakeServer Answer(string body, HttpStatusCode status = HttpStatusCode.OK) =>
        new(_ => new(status) { Content = new StringContent(body, System.Text.Encoding.UTF8, "application/json") });

    private async Task<UpdateResult> CheckAsync(FakeServer server, string version, bool prereleases = false)
    {
        Assert.True(SemanticVersion.TryParse(version, out var current));
        using var log = new LoggerFactory([new FileLoggerProvider(_folder.Path, TimeProvider.System)]);
        using var service = new GitHubUpdateService(new(current, new("https://github.com/o/r")), server, log.CreateLogger<GitHubUpdateService>());
        return await service.CheckAsync(prereleases, TestContext.Current.CancellationToken);
    }

    [Theory]
    [InlineData("1.1.0", false, "1.2.0")]
    [InlineData("1.2.0", false, null)]
    [InlineData("1.2.0", true, "1.3.0-beta.2")]
    [InlineData("1.3.0", true, null)]
    public async Task Offers_only_what_is_newer_in_the_chosen_channel(string current, bool prereleases, string? expected)
    {
        var server = Answer(Releases);
        var result = await CheckAsync(server, current, prereleases);
        Assert.Equal(expected, (result as UpdateResult.Available)?.Version.ToString());
        Assert.Equal("https://api.github.com/repos/o/r/releases?per_page=50", Assert.Single(server.Requests).ToString());
    }

    [Theory]
    [InlineData("<html>", HttpStatusCode.OK)]
    [InlineData("{}", HttpStatusCode.OK)]
    [InlineData("", HttpStatusCode.Forbidden)]
    public async Task Unexpected_answers_are_reported_and_never_thrown(string body, HttpStatusCode status) =>
        Assert.IsType<UpdateResult.Failed>(await CheckAsync(Answer(body, status), "1.0.0"));

    [Fact]
    public async Task Being_offline_is_a_normal_situation_and_the_log_says_so()
    {
        Assert.IsType<UpdateResult.Failed>(await CheckAsync(new(_ => throw new HttpRequestException("No network")), "1.0.0"));
        Assert.EndsWith("GitHubUpdateService: The check for a new version failed: No network", Assert.Single(File.ReadAllLines(_folder.File(FileLoggerProvider.FileName))));
    }
}
