using System.ComponentModel;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Automation.Peers;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Threading;
using PetNotch.Core.Display;
using PetNotch.Core.Island;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.Pets;
using PetNotch.UI.Theming;

namespace PetNotch.UI.Island;

/// <summary>
/// The window of the island. It stays above the others without ever taking the focus, except when the
/// user opens it with the keyboard. It is always as large as the panel; the island moves inside.
/// </summary>
public sealed class IslandWindow : Window, IDisposable
{
    /// <summary>The longest a click usually takes.</summary>
    private static readonly TimeSpan Click = TimeSpan.FromMilliseconds(500);

    private readonly IIslandCoordinator _island;
    private readonly IWindowManager _windows;
    private readonly IDisplayService _displays;
    private readonly IFullscreenDetector _fullscreen;
    private readonly ISettingsService _settings;
    private readonly IThemeService _theme;
    private readonly IslandStage _stage;
    private readonly TimeProvider _time;
    private readonly ShadowWindow _shadow;
    private readonly DisposableBag _subscriptions = new();
    private readonly nint _handle;
    private IslandEvent? _announced;
    private bool _hasKeyboard;
    private long _leftAt;

    public IslandWindow(
        IIslandCoordinator island, IWindowManager windows, IDisplayService displays, IFullscreenDetector fullscreen,
        ISettingsService settings, IThemeService theme, IPetEngine pet, IslandStage stage, TimeProvider time)
    {
        (_island, _windows, _displays, _fullscreen) = (island, windows, displays, fullscreen);
        (_settings, _theme, _stage, _time) = (settings, theme, stage, time);
        (WindowStyle, AllowsTransparency, Background, ResizeMode) = (WindowStyle.None, true, null, ResizeMode.NoResize);
        (Title, ShowInTaskbar, ShowActivated, Topmost) = (nameof(PetNotch), false, false, true);
        SetResourceReference(StyleProperty, "Window.Base");
        Content = stage;

        _shadow = new ShadowWindow(windows);
        stage.OutlineChanged += _shadow.Draw;
        // The owner of a window is always under it.
        _handle = new WindowInteropHelper(this) { Owner = _shadow.Handle }.EnsureHandle();
        windows.AttachOverlay(_handle, isClickThrough: false);
        HwndSource.FromHwnd(_handle)!.AddHook(windows.OnOverlayMessage);

        _subscriptions.Add(displays.Subscribe(_ => Arrange()));
        _subscriptions.Add(settings.Subscribe(_ => Arrange()));
        theme.Changed += Arrange;
        pet.PackChanged += Arrange;
        island.Changed += OnIslandChanged;
        _subscriptions.Add(new Disposable(() =>
        {
            theme.Changed -= Arrange;
            pet.PackChanged -= Arrange;
            island.Changed -= OnIslandChanged;
        }));
        Arrange();
        OnIslandChanged(island.Snapshot);
    }

    /// <summary>The user pressed the secondary button on the island.</summary>
    public event Action? MenuRequested;

    /// <summary>Opens the panel ready to be used with the keyboard, or closes it.</summary>
    public void ToggleWithKeyboard()
    {
        if (_island.Snapshot.Target == IslandState.Expanded) _island.Close();
        else OpenWithKeyboard();
    }

    /// <summary>
    /// The same for the icon in the taskbar. Pressing it takes the focus from the panel, which closes, and
    /// the click that comes right after must not open it again.
    /// </summary>
    public void ToggleFromTray()
    {
        if (_time.GetElapsedTime(_leftAt) > Click) ToggleWithKeyboard();
    }

    public void OpenWithKeyboard()
    {
        _island.Open();
        if (_island.Snapshot.Target != IslandState.Expanded) return;
        _hasKeyboard = true;
        _windows.SetKeyboardAccess(_handle, true);
        Dispatcher.BeginInvoke(DispatcherPriority.Input, () => _stage.MoveFocus(new(FocusNavigationDirection.First)));
    }

    public void Dispose()
    {
        Close();
        _shadow.Close();
    }

    protected override AutomationPeer OnCreateAutomationPeer() => new IslandPeer(this, _island);

    protected override void OnDpiChanged(DpiScale oldDpi, DpiScale newDpi)
    {
        base.OnDpiChanged(oldDpi, newDpi);
        // WPF has just resized the window for the new monitor, but the size is ours to decide.
        _displays.Refresh();
        Arrange();
    }

    protected override void OnPreviewKeyDown(KeyEventArgs e)
    {
        // Alt+F4 is for the panel, not for the whole application.
        if (e.Key != Key.Escape && e is not { Key: Key.System, SystemKey: Key.F4 }) return;
        _island.Dismiss();
        e.Handled = true;
    }

    protected override void OnMouseRightButtonUp(MouseButtonEventArgs e) => MenuRequested?.Invoke();

    /// <summary>The user went on to something else.</summary>
    protected override void OnDeactivated(EventArgs e)
    {
        base.OnDeactivated(e);
        if (!_hasKeyboard) return;
        _leftAt = _time.GetTimestamp();
        _island.Close();
    }

    protected override void OnClosing(CancelEventArgs e)
    {
        base.OnClosing(e);
        _subscriptions.Dispose();
    }

    private void Arrange()
    {
        var appearance = _settings.Current.Appearance;
        if (IslandPlacement.Select(_displays.Current, appearance.MonitorId) is not { } display) return;
        var zoom = IslandPlacement.ZoomFor(display, _theme.TextScale);
        var position = IslandPlacement.Compute(display, _stage.Measure(display.Scale * zoom), appearance.OffsetX, appearance.OffsetY, zoom);
        _shadow.Place(position);
        _windows.Place(_handle, position.Window);
        _stage.Place(position);
        // It may be on another monitor now.
        _fullscreen.Observe(_handle);
    }

    private void OnIslandChanged(IslandSnapshot snapshot)
    {
        (UIElementAutomationPeer.FromElement(this) as IslandPeer)?.Report(snapshot);
        if (snapshot is { Target: IslandState.TemporaryEvent, Activity: { } activity }) Announce(activity);
        if (_hasKeyboard && snapshot.Target != IslandState.Expanded)
        {
            _hasKeyboard = false;
            _windows.SetKeyboardAccess(_handle, false);
        }

        if (snapshot.Target.IsVisible() == IsVisible) return;
        if (snapshot.Target.IsVisible())
        {
            _shadow.Show();
            Show();
        }
        else if (snapshot.State == snapshot.Target)
        {
            Hide();
            _shadow.Hide();
        }
    }

    /// <summary>Tells screen readers what has appeared by itself, because it does not get the focus.</summary>
    private void Announce(IslandEvent activity)
    {
        if (activity == _announced || activity.Content is not CompactPresentation content) return;
        _announced = activity;
        if (!AutomationPeer.ListenerExists(AutomationEvents.Notification)) return;
        UIElementAutomationPeer.CreatePeerForElement(this).RaiseNotificationEvent(
            AutomationNotificationKind.Other, AutomationNotificationProcessing.MostRecent, $"{content.Title} {content.Detail}", activity.Id);
    }
}
