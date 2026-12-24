using System.Diagnostics;
using System.IO;
using System.Windows;
using Microsoft.Extensions.DependencyInjection;
using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Threading;
using PetNotch.Infrastructure.Instances;
using PetNotch.Infrastructure.Settings;
using PetNotch.Infrastructure.Storage;
using PetNotch.Platform.Windows.Display;
using PetNotch.UI.Localization;

namespace PetNotch.App;

public static class Program
{
    private const string Styles = "pack://application:,,,/PetNotch.UI;component/Styles/Theme.xaml";
    private static readonly TimeSpan Patience = TimeSpan.FromSeconds(10);

    [STAThread]
    private static int Main(string[] arguments)
    {
        var options = StartupOptions.Parse(arguments);
        if (options.PreviousProcess is { } previous) WaitForExit(previous);
        using var instance = SingleInstance.TryAcquire(options.InstanceName);
        if (instance is null) return AskRunningCopy(options);
        return options.ClosesOther ? 0 : Run(options, instance);
    }

    private static int Run(StartupOptions options, SingleInstance instance)
    {
        var application = new Application { ShutdownMode = ShutdownMode.OnMainWindowClose };
        application.Resources.MergedDictionaries.Add(new() { Source = new(Styles) });
        var paths = AppPaths.Detect(AppContext.BaseDirectory, options.DataFolder);
        var isFirstRun = !File.Exists(paths.SettingsFile);

        using var services = Composition.Describe(options, paths, application).BuildServiceProvider();
        HandleErrors(application, services.GetRequiredService<ErrorPolicy>(), services.GetRequiredService<ILocalizationService>());
        application.Startup += (_, _) => Start(services, options, instance, isFirstRun);
        application.SessionEnding += (_, _) => services.GetRequiredService<SettingsService>().Flush();
        return application.Run();
    }

    private static void Start(ServiceProvider services, StartupOptions options, SingleInstance instance, bool isFirstRun)
    {
        var (settings, text) = (services.GetRequiredService<SettingsService>(), services.GetRequiredService<ILocalizationService>());
        settings.Watch(current => text.Use(current.General.Language));
        LocalizedText.Shared.Use(text);

        var session = services.GetRequiredService<Session>();
        session.Start();
        _ = instance.ListenAsync(command => services.GetRequiredService<IUiDispatcher>().Post(() => session.Obey(command)));

        var file = services.GetRequiredService<SettingsFile>();
        if (isFirstRun) file.Save(settings.Current);
        if (file.RescuedCopy is not null) session.Tell(IconKind.Warning, "App.SettingsRescued", IslandPriority.High);
        else if (isFirstRun && !options.IsBackground) session.Tell(IconKind.Pet, "App.Welcome", IslandPriority.Medium);
        if (options.OpensSettings) session.Obey(InstanceCommand.OpenSettings);
        services.GetRequiredService<ErrorPolicy>().MarkStarted();
    }

    private static void HandleErrors(Application application, ErrorPolicy policy, ILocalizationService text)
    {
        application.DispatcherUnhandledException += (_, e) =>
        {
            e.Handled = true;
            if (policy.Accept(e.Exception)) return;
            MessageBox.Show(text["App.Broken.Description"], text["App.Broken"], MessageBoxButton.OK, MessageBoxImage.Error);
            application.Shutdown(1);
        };
        TaskScheduler.UnobservedTaskException += (_, e) => policy.Record(e.Exception);
        AppDomain.CurrentDomain.UnhandledException += (_, e) =>
        {
            if (e.ExceptionObject is Exception error) policy.Record(error);
        };
    }

    /// <summary>Leaves the request to the copy that is already running.</summary>
    private static int AskRunningCopy(StartupOptions options)
    {
        if (options.IsBackground) return 0;
        WindowManager.ShareForeground();
        var command = options.ClosesOther ? InstanceCommand.Exit : InstanceCommand.OpenSettings;
        if (!SingleInstance.SendAsync(options.InstanceName, command).GetAwaiter().GetResult()) return 1;
        return !options.ClosesOther || WaitUntilClosed(options.InstanceName) ? 0 : 1;
    }

    /// <summary>The installer cannot replace the files before that.</summary>
    private static bool WaitUntilClosed(string name)
    {
        var watch = Stopwatch.StartNew();
        while (watch.Elapsed < Patience)
        {
            using var instance = SingleInstance.TryAcquire(name);
            if (instance is not null) return true;
            Thread.Sleep(100);
        }
        return false;
    }

    private static void WaitForExit(int processId)
    {
        try
        {
            using var process = Process.GetProcessById(processId);
            process.WaitForExit(Patience);
        }
        catch (ArgumentException)
        {
            // It has already closed.
        }
    }
}
