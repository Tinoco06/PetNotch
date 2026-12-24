using Microsoft.Extensions.Logging.Abstractions;
using PetNotch.Core.Display;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using PetNotch.Core.Updates;
using PetNotch.Platform.Windows.Display;
using PetNotch.UI.Settings;

namespace PetNotch.Tests;

internal sealed class FakePreferences() : FakeSource<VisualPreferences>(VisualPreferences.Default), IVisualPreferences;

internal sealed class FakeDisplays() : FakeSource<EquatableList<DisplayInfo>>([Main]), IDisplayService
{
    /// <summary>So far from the real monitors that nobody sees what is on it.</summary>
    public static readonly DisplayInfo Main = new("main", "1: Test", new(-20000, -20000, 1920, 1080), new(-20000, -20000, 1920, 1040), 1, true);

    public void Refresh() { }
}

/// <summary>Places the windows for real, but never takes the focus from whoever is using the computer.</summary>
internal sealed class FakeWindows : IWindowManager
{
    private readonly WindowManager _windows = new(NullLogger<WindowManager>.Instance);

    public bool HasKeyboard { get; private set; }
    public PixelRect? LastPlace { get; private set; }
    public List<nint> Activated { get; } = [];

    public void AttachOverlay(nint window, bool isClickThrough) => _windows.AttachOverlay(window, isClickThrough);
    public nint OnOverlayMessage(nint window, int message, nint wParam, nint lParam, ref bool isHandled) =>
        _windows.OnOverlayMessage(window, message, wParam, lParam, ref isHandled);

    public void Place(nint window, PixelRect bounds)
    {
        _windows.Place(window, bounds);
        LastPlace = bounds;
    }

    public void SetKeyboardAccess(nint window, bool allowed) => HasKeyboard = allowed;
    public void Activate(nint window) => Activated.Add(window);
    public void SetTitleBar(nint window, bool isDark, RgbColor? background) => _windows.SetTitleBar(window, isDark, background);
}

internal sealed class FakeTray : ITrayIcon
{
    public string? Tooltip { get; private set; }
    public List<string> Notifications { get; } = [];

    public event Action? Activated;

    /// <summary>Never happens, because the menu would open wherever the mouse of the user is.</summary>
    public event Action? MenuRequested { add { } remove { } }

    public void Click() => Activated?.Invoke();
    public void Show(string tooltip) => Tooltip = tooltip;
    public void Hide() => Tooltip = null;
    public void Notify(string title, string message) => Notifications.Add($"{title}|{message}");
    public void Dispose() { }
}

internal sealed class FakeSounds : ISystemSounds
{
    public int Alerts { get; private set; }
    public void PlayAlert() => Alerts++;
}

internal sealed class FakeStartup : IStartupService
{
    public bool IsEnabled { get; set; }
}

internal sealed class FakeFiles : IFilePicker
{
    /// <summary>What the user chooses the next time. Null is changing their mind.</summary>
    public string? Choice { get; set; }
    public string? Pick(string kind, string pattern) => Choice;
}

internal sealed class FakeUpdates : IUpdateService
{
    public UpdateResult Result { get; set; } = new UpdateResult.UpToDate();
    public Task<UpdateResult> CheckAsync(bool includePrereleases, CancellationToken cancellation = default) => Task.FromResult(Result);
}

/// <summary>A process that uses 1 % of one processor.</summary>
internal sealed class FakeProcess(TimeProvider time) : IProcessMonitor
{
    private readonly long _start = time.GetTimestamp();

    public int Readings { get; private set; }

    public ProcessUsage Read()
    {
        Readings++;
        var uptime = time.GetElapsedTime(_start);
        return new(48 * 1024 * 1024, uptime / 100, uptime);
    }
}
