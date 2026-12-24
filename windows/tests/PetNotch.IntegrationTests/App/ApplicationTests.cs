using System.Diagnostics;
using System.Text.RegularExpressions;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using PetNotch.App;
using PetNotch.Core.Modules;
using PetNotch.Infrastructure.Instances;
using PetNotch.Infrastructure.Logging;
using PetNotch.Infrastructure.Settings;
using PetNotch.Infrastructure.Storage;
using PetNotch.UI.Settings;

namespace PetNotch.Tests;

/// <summary>The application with everything real. The island stays hidden, so it does not bother whoever is at the computer.</summary>
[Collection(nameof(WpfHost))]
public sealed class ApplicationTests : IDisposable
{
    private static readonly TimeSpan Patience = TimeSpan.FromSeconds(30);

    private readonly WpfHost _host;
    private readonly TemporaryFolder _folder = new();
    private readonly AppPaths _paths;

    public ApplicationTests(WpfHost host)
    {
        (_host, _paths) = (host, AppPaths.Detect(AppContext.BaseDirectory, _folder.Path));
        new SettingsFile(_paths.SettingsFile, SettingsMigrator.Default, TimeProvider.System, NullLogger<SettingsFile>.Instance)
            .Save(new() { General = new() { IsIslandEnabled = false, IsTrayIconVisible = false } });
    }

    public void Dispose() => _folder.Dispose();

    [Fact]
    public void Everything_can_be_put_together() => _host.Run(application =>
    {
        using var services = Composition.Describe(new(), _paths, application)
            .BuildServiceProvider(new ServiceProviderOptions { ValidateOnBuild = true, ValidateScopes = true });
        services.GetRequiredService<Session>().Start();
        Assert.All(services.GetRequiredService<ModuleRegistry>().Modules, module =>
            Assert.Equal(ModuleStatus.Running, services.GetRequiredService<ModuleRegistry>().StatusOf(module.Descriptor.Id)));
        Assert.Equal(7, services.GetServices<SettingsPage>().Count());
    });

    [Fact]
    public async Task One_copy_runs_until_another_asks_it_to_close()
    {
        using var first = Start();
        Assert.True(first.WaitForInputIdle(Patience));
        Assert.True(await SingleInstance.SendAsync(new StartupOptions { DataFolder = _folder.Path }.InstanceName, InstanceCommand.Exit));
        Assert.Equal(0, await ExitCodeOf(first));

        using var second = Start();
        Assert.True(second.WaitForInputIdle(Patience));
        using var background = Start("--background");
        Assert.Equal(0, await ExitCodeOf(background));
        Assert.False(second.HasExited);
        using var quit = Start("--quit");
        Assert.Equal((0, 0), (await ExitCodeOf(quit), await ExitCodeOf(second)));
        AssertNothingWentWrong();
    }

    /// <summary>The log also has what is not a problem, such as a computer without speakers.</summary>
    private void AssertNothingWentWrong()
    {
        var file = Path.Combine(_paths.Logs, FileLoggerProvider.FileName);
        var log = File.Exists(file) ? File.ReadAllText(file) : "";
        TestContext.Current.TestOutputHelper?.WriteLine(log);
        Assert.False(Regex.IsMatch(log, "Z (Warning|Error|Critical) "), log);
    }

    private Process Start(params string[] arguments) =>
        Process.Start(Path.Combine(AppContext.BaseDirectory, "PetNotch.exe"), ["--data", _folder.Path, .. arguments]);

    private static async Task<int> ExitCodeOf(Process process)
    {
        await process.WaitForExitAsync(TestContext.Current.CancellationToken).WaitAsync(Patience, TestContext.Current.CancellationToken);
        return process.ExitCode;
    }
}
