using System.Globalization;
using System.Windows;
using System.Windows.Threading;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Time.Testing;
using PetNotch.App;
using PetNotch.Core.Animation;
using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.Core.Updates;
using PetNotch.Infrastructure.Storage;
using PetNotch.UI.Island;
using PetNotch.UI.Localization;
using PetNotch.UI.Settings;

namespace PetNotch.Tests;

/// <summary>
/// The application, put together as it really is. Only Windows, chance and the passing of time are
/// pretended, and its windows are far away from what the user sees.
/// </summary>
internal sealed class Scene : IDisposable
{
    private const int LongestMovement = 600;
    private static readonly TimeSpan Frame = TimeSpan.FromSeconds(1 / 60.0), Tick = TimeSpan.FromMilliseconds(50);
    private static readonly CultureInfo English = CultureInfo.GetCultureInfo("en-US");

    private readonly TemporaryFolder _folder = new();
    private readonly Animator _animator = new();
    private readonly ResourceDictionary _resources;
    private readonly int _ownResources;
    private readonly ServiceProvider _services;

    public Scene(Application application)
    {
        (_resources, _ownResources) = (application.Resources, application.Resources.MergedDictionaries.Count);
        _services = Pretend(Composition.Describe(new(), AppPaths.Detect(AppContext.BaseDirectory, _folder.Path), application)).BuildServiceProvider();

        var text = Get<ILocalizationService>();
        Settings.Watch(settings => text.Use(settings.General.Language));
        LocalizedText.Shared.Use(text);

        Get<IslandStage>().OutlineChanged += outline => Outline = outline;
        Get<Session>().Start();
        Settle();
    }

    public FakeTimeProvider Time { get; } = new(new DateTimeOffset(2026, 12, 23, 10, 42, 0, TimeSpan.Zero));
    public FakePower Power { get; } = new(PowerState.Desktop);
    public FakeSession UserSession { get; } = new();
    public FakeFullscreen Fullscreen { get; } = new();
    public FakeAudio Audio { get; } = new(new("speakers", "Speakers", 0.4, false));
    public FakeMedia Media { get; } = new();
    public FakeNetwork Network { get; } = new();
    public FakeBluetooth Bluetooth { get; } = new();
    public FakePerformance Performance { get; } = new();
    public FakePreferences Preferences { get; } = new();
    public FakeDisplays Displays { get; } = new();
    public FakeWindows Windows { get; } = new();
    public FakeHotkeys Hotkeys { get; } = new("Ctrl+Alt+M");
    public FakeTray Tray { get; } = new();
    public FakeSounds Sounds { get; } = new();
    public FakeStartup Startup { get; } = new();
    public FakeLauncher Launcher { get; } = new();
    public FakeFiles Files { get; } = new();
    public FakeUpdates Updates { get; } = new();
    public FakeProcess Process => Get<IProcessMonitor>() as FakeProcess ?? throw new InvalidOperationException();

    public ISettingsService Settings => Get<ISettingsService>();
    public IIslandCoordinator Island => Get<IIslandCoordinator>();
    public IslandWindow Window => Get<IslandWindow>();
    public PanelViewModel Panel => Get<PanelViewModel>();
    public SettingsWindow? SettingsWindow { get; private set; }

    /// <summary>What was drawn last.</summary>
    public IslandOutline Outline { get; private set; }
    public bool IsMoving => _animator.IsActive;

    public T Get<T>() where T : notnull => _services.GetRequiredService<T>();
    public T Module<T>() where T : IIslandModule => _services.GetServices<IIslandModule>().OfType<T>().Single();

    /// <summary>Opens the settings as the user does, and returns the page that is open.</summary>
    public SettingsPage OpenSettings(string page)
    {
        Get<IApplicationCommands>().OpenSettings(page);
        Settle();
        return ((SettingsViewModel)SettingsWindow!.DataContext).Selected!;
    }

    /// <summary>Lets everything that is moving reach its place.</summary>
    public void Settle()
    {
        Pump();
        for (var frame = 0; frame < LongestMovement && IsMoving; frame++)
        {
            _animator.Step(Frame);
            Time.Advance(Frame);
            Pump();
        }
    }

    public void Wait(double seconds)
    {
        for (var elapsed = TimeSpan.Zero; elapsed < TimeSpan.FromSeconds(seconds); elapsed += Tick)
        {
            Time.Advance(Tick);
            Settle();
        }
    }

    /// <summary>All of it can be read, nothing goes out of the island, and the island does not go out of its window.</summary>
    public void AssertFits()
    {
        Window.AssertIsReadable();
        Window.AssertIsWhole();
        var (stage, island) = (Get<IslandStage>(), Outline.Bounds);
        // It is a real window, so Windows has the last word on its size.
        Assert.True(new Rect(stage.RenderSize).Contains(island), $"{island} in {stage.RenderSize}. Asked for {Windows.LastPlace} in pixels, and it is at {Window.RestoreBounds} in units");
        Assert.All(Window.Words(), text => Assert.True(island.Contains(text.BoundsIn(stage)), $"{text.Text}: {text.BoundsIn(stage)} in {island}"));
    }

    public void Dispose()
    {
        SettingsWindow?.Close();
        _services.Dispose();
        while (_resources.MergedDictionaries.Count > _ownResources) _resources.MergedDictionaries.RemoveAt(_ownResources);
        _folder.Dispose();
    }

    /// <summary>Does what WPF has pending, down to the layout and the bindings.</summary>
    private static void Pump() => Dispatcher.CurrentDispatcher.Invoke(() => { }, DispatcherPriority.ContextIdle);

    private IServiceCollection Pretend(IServiceCollection services)
    {
        var createSettings = services.Single(service => service.ServiceType == typeof(Func<SettingsWindow>)).ImplementationFactory!;
        services.Replace(ServiceDescriptor.Singleton<Func<SettingsWindow>>(provider => () => FarAway(((Func<SettingsWindow>)createSettings(provider))())));
        services.Replace(ServiceDescriptor.Singleton<IProcessMonitor>(new FakeProcess(Time)));
        Use<ILocalizationService>(new LocalizationService(English, English));
        Use(new Random(7));
        Use<TimeProvider>(Time);
        Use<IAnimationService>(_animator);
        Use<IPowerService>(Power);
        Use<ISessionService>(UserSession);
        Use<IFullscreenDetector>(Fullscreen);
        Use<IAudioService>(Audio);
        Use<IMediaService>(Media);
        Use<INetworkService>(Network);
        Use<IBluetoothService>(Bluetooth);
        Use<IPerformanceService>(Performance);
        Use<IVisualPreferences>(Preferences);
        Use<IDisplayService>(Displays);
        Use<IWindowManager>(Windows);
        Use<IHotkeyService>(Hotkeys);
        Use<ITrayIcon>(Tray);
        Use<ISystemSounds>(Sounds);
        Use<IStartupService>(Startup);
        Use<ILauncher>(Launcher);
        Use<IFilePicker>(Files);
        Use<IUpdateService>(Updates);
        return services;

        void Use<T>(T service) where T : class => services.Replace(ServiceDescriptor.Singleton(service));
    }

    private SettingsWindow FarAway(SettingsWindow window)
    {
        var place = FakeDisplays.Main.WorkArea;
        (window.WindowStartupLocation, window.Left, window.Top) = (WindowStartupLocation.Manual, place.X, place.Y);
        (window.ShowActivated, window.ShowInTaskbar) = (false, false);
        return SettingsWindow = window;
    }
}
