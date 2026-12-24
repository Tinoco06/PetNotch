using System.Runtime.InteropServices;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Time.Testing;
using Microsoft.Win32;
using PetNotch.Core.Display;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using PetNotch.Infrastructure.Logging;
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
using Windows.Devices.Bluetooth;
using Windows.Win32;
using Windows.Win32.Foundation;
using Windows.Win32.UI.Shell;
using Windows.Win32.UI.WindowsAndMessaging;

namespace PetNotch.Tests;

/// <summary>Against the real Windows, in what is true on any computer.</summary>
public sealed class WindowsServicesTests
{
    private const int Hidden = 0, Shown = 4, Minimized = 7;
    private static readonly TimeSpan Patience = TimeSpan.FromSeconds(10);

    private readonly ImmediateDispatcher _ui = new();

    [Fact]
    public void The_session_is_followed_through_locks_and_sleep()
    {
        using var window = new MessageWindow(_ui);
        using var session = new SessionService(window, _ui, NullLogger<SessionService>.Instance);
        var clockChanges = 0;
        session.ClockChanged += () => clockChanges++;
        using var subscription = session.Subscribe(_ => { });

        void AssertAfter(uint message, uint reason, bool isActive, int resumes)
        {
            Native.SendMessage(window.Window, message, reason, 0);
            Assert.Equal(new(isActive, resumes), session.Current);
        }

        AssertAfter(PInvoke.WM_WTSSESSION_CHANGE, PInvoke.WTS_SESSION_LOCK, false, 0);
        AssertAfter(PInvoke.WM_WTSSESSION_CHANGE, PInvoke.WTS_SESSION_UNLOCK, true, 0);
        AssertAfter(PInvoke.WM_POWERBROADCAST, PInvoke.PBT_APMSUSPEND, false, 0);
        AssertAfter(PInvoke.WM_TIMECHANGE, 0, false, 0);
        Assert.Equal(0, clockChanges);
        AssertAfter(PInvoke.WM_POWERBROADCAST, PInvoke.PBT_APMRESUMEAUTOMATIC, true, 1);
        AssertAfter(PInvoke.WM_TIMECHANGE, 0, true, 1);
        Assert.Equal(1, clockChanges);
    }

    [Fact]
    public void Monitors_are_read_again_when_they_change()
    {
        using var window = new MessageWindow(_ui);
        using var displays = new DisplayService(window, _ui);
        using var subscription = displays.Subscribe(_ => { });
        Assert.Single(displays.Current, display => display.IsPrimary);
        Assert.All(displays.Current, display =>
        {
            Assert.True(display is { Bounds: { Width: > 0, Height: > 0 }, Scale: >= 1 and <= 5 });
            Assert.True(display.Bounds.Contains(display.WorkArea));
        });
        Assert.Distinct(displays.Current.Select(display => display.Id));

        var before = displays.Current;
        Native.SendMessage(window.Window, PInvoke.WM_DISPLAYCHANGE, 0, 0);
        Assert.Equal(before, displays.Current);
    }

    [Fact]
    public void What_the_computer_says_about_itself_makes_sense()
    {
        using var window = new MessageWindow(_ui);
        using var power = new PowerService(window, _ui);
        using var preferences = new VisualPreferencesSource(window, _ui);
        using var fullscreen = new FullscreenDetector(_ui);
        using var subscriptions = new DisposableBag();
        subscriptions.Add(power.Subscribe(_ => { }));
        subscriptions.Add(preferences.Subscribe(_ => { }));
        subscriptions.Add(fullscreen.Subscribe(_ => { }));
        Assert.True(power.Current is { HasBattery: false, Percent: null } or { HasBattery: true });
        Assert.InRange(preferences.Current.TextScale, 1, 2.25);

        var usage = new ProcessMonitor().Read();
        Assert.InRange(usage.Memory, 1 << 20, 1L << 32);
        Assert.True(usage is { ProcessorTime.Ticks: > 0, Uptime.Ticks: > 0 });
    }

    [Fact]
    public async Task Performance_is_measured_while_someone_listens()
    {
        using var performance = new PerformanceService(_ui, NullLogger<PerformanceService>.Instance);
        var first = new TaskCompletionSource<PerformanceSample>();
        using (performance.Subscribe(sample => first.TrySetResult(sample!)))
        {
            var sample = await first.Task.WaitAsync(Patience, TestContext.Current.CancellationToken);
            Assert.InRange(sample.Cpu, 0, 1);
            Assert.InRange(sample.Memory, 0.01, 1);
            Assert.True(sample.MemoryUsed < sample.MemoryTotal);
            Assert.True(sample.Gpu is null or >= 0 and <= 1);
        }
    }

    [Fact]
    public async Task The_connection_is_known_soon()
    {
        using var network = new NetworkService(_ui, NullLogger<NetworkService>.Instance);
        var first = new TaskCompletionSource<NetworkState>();
        using var subscription = network.Subscribe(state => first.TrySetResult(state!));
        var state = await first.Task.WaitAsync(Patience, TestContext.Current.CancellationToken);
        Assert.Equal(state.Kind == NetworkKind.None, state == NetworkState.Offline);
    }

    [Fact]
    public async Task Connected_devices_are_listed_once()
    {
        Assert.SkipWhen(await BluetoothAdapter.GetDefaultAsync() is null, "There is no Bluetooth");
        using var bluetooth = new BluetoothService(_ui, NullLogger<BluetoothService>.Instance);
        var first = new TaskCompletionSource<EquatableList<BluetoothDeviceInfo>>();
        using var subscription = bluetooth.Subscribe(devices => first.TrySetResult(devices!));
        var devices = await first.Task.WaitAsync(Patience, TestContext.Current.CancellationToken);
        Assert.Distinct(devices.Select(device => device.Id));
        Assert.All(devices, device => Assert.NotEmpty(device.Name));
    }

    /// <summary>The computer that runs the tests is also the computer of someone.</summary>
    [Fact]
    public async Task Setting_the_volume_to_what_it_is_changes_nothing()
    {
        using var audio = new AudioService(_ui, NullLogger<AudioService>.Instance);
        using var subscription = audio.Subscribe(_ => { });
        Assert.SkipWhen(audio.Current is null, "There is no audio output");
        var before = audio.Current!;
        Assert.NotEmpty(before.DeviceName);
        audio.SetLevel(before.Level);
        audio.SetMuted(before.IsMuted);
        await Task.Delay(100, TestContext.Current.CancellationToken);
        Assert.Equal(before, audio.Current);
    }

    [Fact]
    public async Task Every_listener_can_stop_and_start_again()
    {
        using var audio = new AudioService(_ui, NullLogger<AudioService>.Instance);
        using var media = new MediaService(_ui, NullLogger<MediaService>.Instance);
        using var network = new NetworkService(_ui, NullLogger<NetworkService>.Instance);
        using var bluetooth = new BluetoothService(_ui, NullLogger<BluetoothService>.Instance);
        using var subscriptions = new DisposableBag();
        for (var round = 0; round < 2; round++)
        {
            subscriptions.Add(audio.Subscribe(_ => { }));
            subscriptions.Add(media.Subscribe(_ => { }));
            subscriptions.Add(network.Subscribe(_ => { }));
            subscriptions.Add(bluetooth.Subscribe(_ => { }));
            await Task.Delay(250, TestContext.Current.CancellationToken);
            await media.TogglePlaybackAsync("a player that does not exist");
            subscriptions.Dispose();
        }
    }

    [Fact]
    public void A_combination_belongs_to_whoever_asks_first()
    {
        using var window = new MessageWindow(_ui);
        using var hotkeys = new HotkeyService(window);
        Assert.True(Hotkey.TryParse("Ctrl+Alt+Shift+F24", out var hotkey));
        var presses = 0;
        var registration = hotkeys.Register(hotkey, () => presses++);
        Assert.SkipWhen(registration is null, "Another application uses it");
        Assert.Null(hotkeys.Register(hotkey, () => { }));

        Native.SendMessage(window.Window, PInvoke.WM_HOTKEY, 1, 0);
        registration!.Dispose();
        Native.SendMessage(window.Window, PInvoke.WM_HOTKEY, 1, 0);
        Assert.Equal(1, presses);
        hotkeys.Register(hotkey, () => { })!.Dispose();
    }

    [Fact]
    public void An_overlay_never_takes_the_focus_nor_appears_among_the_open_windows()
    {
        using var window = new MessageWindow(_ui);
        var windows = new WindowManager(NullLogger<WindowManager>.Instance);
        WINDOW_EX_STYLE Style() => (WINDOW_EX_STYLE)PInvoke.GetWindowLong(window.Window, WINDOW_LONG_PTR_INDEX.GWL_EXSTYLE);

        windows.AttachOverlay(window.Window, isClickThrough: true);
        Assert.True(Style().HasFlag(WINDOW_EX_STYLE.WS_EX_NOACTIVATE | WINDOW_EX_STYLE.WS_EX_TOOLWINDOW | WINDOW_EX_STYLE.WS_EX_TRANSPARENT));
        Assert.False(Style().HasFlag(WINDOW_EX_STYLE.WS_EX_APPWINDOW));
        // Windows would hide the taskbar and the notifications behind one that covers the monitor.
        Assert.Equal(1, Native.GetProp(window.Window, "NonRudeHWND"));

        var place = new PixelRect(-20000, -20000, 300, 200);
        windows.Place(window.Window, place);
        Assert.True(PInvoke.GetWindowRect(window.Window, out var bounds));
        Assert.Equal((place.X, place.Y, place.Right, place.Bottom), (bounds.left, bounds.top, bounds.right, bounds.bottom));
        Assert.True(Style().HasFlag(WINDOW_EX_STYLE.WS_EX_TOPMOST));

        // Except while it is used with the keyboard.
        windows.SetKeyboardAccess(window.Window, allowed: true);
        Assert.False(Style().HasFlag(WINDOW_EX_STYLE.WS_EX_NOACTIVATE));
        windows.SetKeyboardAccess(window.Window, allowed: false);
        Assert.True(Style().HasFlag(WINDOW_EX_STYLE.WS_EX_NOACTIVATE));
        Assert.NotEqual(window.Window, (nint)PInvoke.GetForegroundWindow());
    }

    /// <summary>Nobody sees this window, because Windows does not draw a layered one until it is told what to draw.</summary>
    [Fact]
    public void An_application_that_covers_the_monitor_is_in_full_screen_and_the_island_is_not()
    {
        using var owner = new MessageWindow(_ui);
        using var displays = new DisplayService(owner, _ui);
        using var subscription = displays.Subscribe(_ => { });
        var windows = new WindowManager(NullLogger<WindowManager>.Instance);
        var window = (HWND)Native.CreateWindowEx((uint)WINDOW_EX_STYLE.WS_EX_LAYERED, "Static", null, (uint)WINDOW_STYLE.WS_POPUP, 0, 0, 0, 0, owner.Window, 0, 0, 0);
        windows.AttachOverlay(window, isClickThrough: true);
        windows.Place(window, displays.Current.Single(display => display.IsPrimary).Bounds);
        Native.ShowWindow(window, Shown);

        Assert.True(FullscreenDetector.IsFullscreen(window, observer: owner.Window));
        Assert.False(FullscreenDetector.IsFullscreen(window, observer: window));
    }

    /// <summary>It gets the keyboard if the window that had it closes while the panel is open.</summary>
    [Fact]
    public void The_application_in_front_is_the_first_window_that_can_be_used()
    {
        using var owner = new MessageWindow(_ui);
        var windows = new WindowManager(NullLogger<WindowManager>.Instance);
        var application = Open();
        Open(state: WINDOW_STYLE.WS_DISABLED);
        Open(show: Hidden);
        Open(show: Minimized);
        Native.Cloak(Open());
        Open(WINDOW_EX_STYLE.WS_EX_TRANSPARENT);
        Open(WINDOW_EX_STYLE.WS_EX_TOOLWINDOW);
        Open(WINDOW_EX_STYLE.WS_EX_NOACTIVATE);
        Assert.Equal(application, (nint)WindowManager.FindFrontApplication());

        // Each one in front of the others, and outside the screen. The owner closes them, and keeps them out of the taskbar.
        nint Open(WINDOW_EX_STYLE kind = 0, WINDOW_STYLE state = 0, int show = Shown)
        {
            var window = Native.CreateWindowEx((uint)kind, "Static", null, (uint)(WINDOW_STYLE.WS_POPUP | state), 0, 0, 0, 0, owner.Window, 0, 0, 0);
            Native.ShowWindow(window, show);
            windows.Place(window, new(-20000, -20000, 300, 200));
            return window;
        }
    }

    [Fact]
    public void A_window_that_does_not_go_where_it_should_is_in_the_log()
    {
        using var folder = new TemporaryFolder();
        using (var log = new LoggerFactory([new FileLoggerProvider(folder.Path, TimeProvider.System)]))
            new WindowManager(log.CreateLogger<WindowManager>()).Place(0, new(0, 0, 300, 200));
        Assert.EndsWith("WindowManager: Windows did not place a window (error 1400)", Assert.Single(File.ReadAllLines(folder.File(FileLoggerProvider.FileName))));
    }

    [Fact]
    public void The_icon_of_the_taskbar_answers_and_comes_back_with_Explorer()
    {
        using var window = new MessageWindow(_ui);
        using var tray = new TrayIcon(window, new FakeTimeProvider(), _ui);
        var calls = new List<string>();
        tray.Activated += () => calls.Add("open");
        tray.MenuRequested += () => calls.Add("menu");
        tray.Show("PetNotch tests");
        foreach (var message in new[] { PInvoke.NIN_SELECT, PInvoke.NIN_SELECT + 1, 0u, PInvoke.WM_CONTEXTMENU })
            Native.SendMessage(window.Window, PInvoke.WM_APP + 1, 0, (nint)message);
        Assert.Equal(["open", "open", "menu"], calls);

        Assert.SkipUnless(Native.HasTrayIcon(window.Window), "There is no taskbar");
        tray.Hide();
        Assert.False(Native.HasTrayIcon(window.Window));
        Native.SendMessage(window.Window, PInvoke.RegisterWindowMessage("TaskbarCreated"), 0, 0);
        Assert.False(Native.HasTrayIcon(window.Window));

        tray.Show("PetNotch tests");
        Native.SendMessage(window.Window, PInvoke.RegisterWindowMessage("TaskbarCreated"), 0, 0);
        Assert.True(Native.HasTrayIcon(window.Window));
    }

    [Fact]
    public void The_icon_of_the_taskbar_is_added_again_if_it_got_lost()
    {
        using var window = new MessageWindow(_ui);
        using var tray = new TrayIcon(window, new FakeTimeProvider(), _ui);
        tray.Show("PetNotch tests");
        Assert.SkipUnless(Native.HasTrayIcon(window.Window), "There is no taskbar");

        PInvoke.Shell_NotifyIcon(NOTIFY_ICON_MESSAGE.NIM_DELETE, new NOTIFYICONDATAW { cbSize = (uint)Marshal.SizeOf<NOTIFYICONDATAW>(), hWnd = window.Window, uID = 1 });
        Assert.False(Native.HasTrayIcon(window.Window));
        tray.Show("PetNotch tests");
        Assert.True(Native.HasTrayIcon(window.Window));
    }

    [Fact]
    public void A_message_brings_the_icon_for_a_moment_when_it_is_hidden()
    {
        using var window = new MessageWindow(_ui);
        var time = new FakeTimeProvider();
        using var tray = new TrayIcon(window, time, _ui);
        tray.Notify("PetNotch tests", "This message goes away by itself");
        Assert.SkipUnless(Native.HasTrayIcon(window.Window), "There is no taskbar");
        time.Advance(TimeSpan.FromMinutes(1));
        Assert.False(Native.HasTrayIcon(window.Window));

        // Unless it was wanted in the meantime.
        tray.Notify("PetNotch tests", "This message goes away by itself");
        tray.Show("PetNotch tests");
        time.Advance(TimeSpan.FromMinutes(1));
        Assert.True(Native.HasTrayIcon(window.Window));
    }

    [Fact]
    public void Starting_with_Windows_is_written_in_the_list_of_the_user()
    {
        const string Root = @"Software\PetNotch.Tests", Command = "\"C:\\PetNotch.exe\" --background";
        var startup = new StartupService(Command, Root);
        try
        {
            Assert.False(startup.IsEnabled);
            startup.IsEnabled = true;
            Assert.True(startup.IsEnabled);
            using (var list = Registry.CurrentUser.OpenSubKey($@"{Root}\Run")) Assert.Equal(Command, list!.GetValue("PetNotch"));

            // Task Manager keeps the command and writes down whether it may run.
            using (var decisions = Registry.CurrentUser.CreateSubKey($@"{Root}\Explorer\StartupApproved\Run"))
            {
                decisions.SetValue("PetNotch", new byte[] { 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 });
                Assert.True(startup.IsEnabled);
                decisions.SetValue("PetNotch", new byte[] { 3, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8 });
                Assert.False(startup.IsEnabled);
                startup.IsEnabled = true;
                Assert.True(startup.IsEnabled);
            }
            startup.IsEnabled = false;
            Assert.False(startup.IsEnabled);
        }
        finally
        {
            Registry.CurrentUser.DeleteSubKeyTree(Root);
        }
    }
}
