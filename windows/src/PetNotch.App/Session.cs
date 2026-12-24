using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.Core.Updates;
using PetNotch.Infrastructure.Instances;
using PetNotch.UI.Island;
using PetNotch.UI.Tray;

namespace PetNotch.App;

/// <summary>The application while it runs. It connects the island with the ways the user has to reach it.</summary>
public sealed class Session : IDisposable
{
    private static readonly TimeSpan MessageTime = TimeSpan.FromSeconds(10), FeedbackTime = TimeSpan.FromSeconds(2);

    private readonly IslandWindow _window;
    private readonly IIslandCoordinator _island;
    private readonly ModuleRegistry _modules;
    private readonly FocusMode _focus;
    private readonly ITrayIcon _tray;
    private readonly IApplicationCommands _commands;
    private readonly ISettingsService _settings;
    private readonly ILocalizationService _text;
    private readonly DisposableBag _subscriptions = new();

    public Session(
        IslandWindow window, IIslandCoordinator island, ModuleRegistry modules, FocusMode focus, ITrayIcon tray, TrayMenu menu,
        ShortcutManager shortcuts, UpdateMonitor updates, IApplicationCommands commands, ISettingsService settings, ILocalizationService text)
    {
        (_window, _island, _modules, _focus, _tray, _commands, _settings, _text) = (window, island, modules, focus, tray, commands, settings, text);
        // It works by itself, but only exists if someone asks for it.
        _ = updates;
        window.MenuRequested += menu.Open;
        tray.MenuRequested += menu.Open;
        tray.Activated += OnTrayActivated;
        shortcuts.Pressed += OnShortcut;
    }

    public void Start()
    {
        _modules.StartEnabled();
        _subscriptions.Add(_settings.Watch(settings => ShowTrayIcon(settings.General.IsTrayIconVisible)));
    }

    /// <summary>Says something about the application itself.</summary>
    public void Tell(IconKind icon, string key, IslandPriority priority) => _island.Post(new(
        key, nameof(App), priority, new CompactPresentation(icon, _text[key], _text[$"{key}.Description"], Tone: Tone.Accent), MessageTime));

    public void Obey(InstanceCommand command)
    {
        if (command == InstanceCommand.Exit) _commands.Exit();
        else _commands.OpenSettings();
    }

    public void Dispose()
    {
        _subscriptions.Dispose();
        _tray.Hide();
        _window.Dispose();
    }

    private void ShowTrayIcon(bool isVisible)
    {
        if (isVisible) _tray.Show(nameof(PetNotch));
        else _tray.Hide();
    }

    private void OnTrayActivated()
    {
        if (_settings.Current.General.IsIslandEnabled) _window.ToggleFromTray();
        else _commands.ToggleIsland();
    }

    private void OnShortcut(ShortcutAction action)
    {
        switch (action)
        {
            case ShortcutAction.ToggleIsland: _commands.ToggleIsland(); break;
            case ShortcutAction.ExpandIsland: _window.ToggleWithKeyboard(); break;
            case ShortcutAction.OpenSettings: _commands.OpenSettings(); break;
            case ShortcutAction.ToggleFocusMode: ToggleFocusMode(); break;
            case ShortcutAction.Dismiss: _island.Dismiss(); break;
        }
    }

    /// <summary>A key press has no other way to show what it did.</summary>
    private void ToggleFocusMode()
    {
        _focus.Toggle();
        var state = _text[_focus.Value ? "On" : "Off"];
        _island.Post(new("focus", nameof(App), IslandPriority.High, new CompactPresentation(IconKind.Focus, _text["FocusMode"], state), FeedbackTime)
        {
            ExpiresAfter = FeedbackTime,
        });
    }
}
