using System.Globalization;
using System.Net.Http;
using System.Windows;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using PetNotch.Core.Animation;
using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.Core.Updates;
using PetNotch.Infrastructure.Logging;
using PetNotch.Infrastructure.Settings;
using PetNotch.Infrastructure.Storage;
using PetNotch.Infrastructure.Updates;
using PetNotch.Modules.Battery;
using PetNotch.Modules.Bluetooth;
using PetNotch.Modules.Clock;
using PetNotch.Modules.Media;
using PetNotch.Modules.Network;
using PetNotch.Modules.Performance;
using PetNotch.Modules.QuickActions;
using PetNotch.Modules.Reminders;
using PetNotch.Modules.Timers;
using PetNotch.Modules.Volume;
using PetNotch.Pets;
using PetNotch.Pets.Packs;
using PetNotch.Platform.Windows.Audio;
using PetNotch.Platform.Windows.Bluetooth;
using PetNotch.Platform.Windows.Display;
using PetNotch.Platform.Windows.Input;
using PetNotch.Platform.Windows.Interop;
using PetNotch.Platform.Windows.Media;
using PetNotch.Platform.Windows.Network;
using PetNotch.Platform.Windows.Performance;
using PetNotch.Platform.Windows.Power;
using PetNotch.Platform.Windows.Session;
using PetNotch.Platform.Windows.Shell;
using PetNotch.UI.Animation;
using PetNotch.UI.Controls;
using PetNotch.UI.Island;
using PetNotch.UI.Settings;
using PetNotch.UI.Settings.Pages;
using PetNotch.UI.Theming;
using PetNotch.UI.Threading;
using PetNotch.UI.Tray;

namespace PetNotch.App;

/// <summary>Says which class does each job. It is the only place that knows them all.</summary>
public static class Composition
{
    public static IServiceCollection Describe(StartupOptions options, AppPaths paths, Application application) => new ServiceCollection()
        .AddSingleton(options)
        .AddSingleton(paths)
        .AddSingleton(application.Resources)
        .AddSingleton(TimeProvider.System)
        .AddSingleton<IUiDispatcher>(new WpfDispatcher(application.Dispatcher))
        .AddLogging(logging => logging.Services.AddSingleton<ILoggerProvider>(
            services => new FileLoggerProvider(paths.Logs, services.GetRequiredService<TimeProvider>())))
        .AddStorage(paths)
        .AddWindowsServices()
        .AddIsland()
        .AddModules()
        .AddInterface()
        .AddSingleton<ErrorPolicy>()
        .AddSingleton<IUserNotifier, UserNotifier>()
        .AddSingleton<IApplicationCommands, ApplicationCommands>()
        .AddSingleton<Session>();

    private static IServiceCollection AddStorage(this IServiceCollection services, AppPaths paths) => services
        .AddSingleton(provider => ActivatorUtilities.CreateInstance<SettingsFile>(provider, paths.SettingsFile, SettingsMigrator.Default))
        .AddSingleton<SettingsService>()
        .AddSingleton<ISettingsService>(provider => provider.GetRequiredService<SettingsService>())
        .AddSingleton<IStateStore>(provider => ActivatorUtilities.CreateInstance<JsonStateStore>(provider, paths.State))
        .AddSingleton(provider => ActivatorUtilities.CreateInstance<PetLibrary>(
            provider, paths.BuiltInPets, paths.UserPets, provider.GetRequiredService<AppInfo>().Version, (Func<byte[], bool>)SpriteSheet.CanDecode))
        .AddSingleton(AppInfo.From(typeof(Composition).Assembly))
        .AddSingleton<IUpdateService>(provider => ActivatorUtilities.CreateInstance<GitHubUpdateService>(provider, new HttpClientHandler()))
        .AddSingleton<UpdateMonitor>();

    private static IServiceCollection AddWindowsServices(this IServiceCollection services) => services
        .AddSingleton<MessageWindow>()
        .AddSingleton<IPowerService, PowerService>()
        .AddSingleton<ISessionService, SessionService>()
        .AddSingleton<IAudioService, AudioService>()
        .AddSingleton<INetworkService, NetworkService>()
        .AddSingleton<IBluetoothService, BluetoothService>()
        .AddSingleton<IMediaService, MediaService>()
        .AddSingleton<IPerformanceService, PerformanceService>()
        .AddSingleton<IProcessMonitor, ProcessMonitor>()
        .AddSingleton<IDisplayService, DisplayService>()
        .AddSingleton<IFullscreenDetector, FullscreenDetector>()
        .AddSingleton<IWindowManager, WindowManager>()
        .AddSingleton<IVisualPreferences, VisualPreferencesSource>()
        .AddSingleton<IHotkeyService, HotkeyService>()
        .AddSingleton<ITrayIcon, TrayIcon>()
        .AddSingleton<ILauncher, Launcher>()
        .AddSingleton<ISystemSounds, SystemSounds>()
        .AddSingleton<IStartupService>(new StartupService(StartupOptions.BackgroundCommand));

    private static IServiceCollection AddIsland(this IServiceCollection services) => services
        .AddSingleton<ILocalizationService>(new LocalizationService(CultureInfo.CurrentUICulture, CultureInfo.CurrentCulture))
        .AddSingleton<FocusMode>()
        .AddSingleton<EnergySaver>()
        .AddSingleton<ShortcutManager>()
        .AddSingleton<IEventScheduler>(new EventScheduler())
        .AddSingleton<IIslandCoordinator, IslandCoordinator>()
        .AddSingleton(Random.Shared)
        .AddSingleton<IPetEngine, PetEngine>();

    /// <summary>A new module only has to be added here.</summary>
    private static IServiceCollection AddModules(this IServiceCollection services) => services
        .AddSingleton<ReminderList>()
        .AddSingleton<IIslandModule, MediaModule>()
        .AddSingleton<IIslandModule, VolumeModule>()
        .AddSingleton<IIslandModule, BatteryModule>()
        .AddSingleton<IIslandModule, NetworkModule>()
        .AddSingleton<IIslandModule, BluetoothModule>()
        .AddSingleton<IIslandModule, TimersModule>()
        .AddSingleton<IIslandModule, RemindersModule>()
        .AddSingleton<IIslandModule, ClockModule>()
        .AddSingleton<IIslandModule, PerformanceModule>()
        .AddSingleton<IIslandModule, QuickActionsModule>()
        .AddSingleton<ModuleRegistry>();

    private static IServiceCollection AddInterface(this IServiceCollection services) => services
        .AddSingleton<IThemeService, ThemeService>()
        .AddSingleton<IAnimationService, FrameAnimationService>()
        .AddSingleton<PanelViewModel>()
        .AddSingleton<IslandContent>()
        .AddSingleton<IslandStage>()
        .AddSingleton<IslandWindow>()
        .AddSingleton<TrayMenu>()
        .AddSingleton<IFilePicker, FilePicker>()
        .AddTransient<SettingsPage, GeneralPage>()
        .AddTransient<SettingsPage, AppearancePage>()
        .AddTransient<SettingsPage, ModulesPage>()
        .AddTransient<SettingsPage, PetsPage>()
        .AddTransient<SettingsPage, ProductivityPage>()
        .AddTransient<SettingsPage, PerformancePage>()
        .AddTransient<SettingsPage, AboutPage>()
        .AddSingleton<Func<SettingsWindow>>(provider => () => new SettingsWindow(
            new SettingsViewModel(provider.GetRequiredService<ILocalizationService>(), provider.GetServices<SettingsPage>),
            provider.GetRequiredService<IWindowManager>(), provider.GetRequiredService<IThemeService>()));
}
