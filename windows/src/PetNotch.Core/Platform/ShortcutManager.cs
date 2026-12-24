using PetNotch.Core.Settings;
using PetNotch.Core.Threading;

namespace PetNotch.Core.Platform;

/// <summary>Keeps the key combinations of the user registered in Windows, and knows which ones it could not get.</summary>
public sealed class ShortcutManager : IDisposable
{
    /// <summary>What to offer when a combination belongs to someone else, from the easiest to press.</summary>
    private static readonly HotkeyModifiers[] Alternatives =
    [
        HotkeyModifiers.Control | HotkeyModifiers.Alt,
        HotkeyModifiers.Alt | HotkeyModifiers.Shift,
        HotkeyModifiers.Control | HotkeyModifiers.Shift,
        HotkeyModifiers.Control | HotkeyModifiers.Alt | HotkeyModifiers.Shift,
        HotkeyModifiers.Windows | HotkeyModifiers.Alt,
    ];

    private readonly Dictionary<ShortcutAction, (Hotkey Hotkey, IDisposable? Registration)> _active = [];
    private readonly IHotkeyService _hotkeys;
    private readonly ISettingsService _settings;
    private readonly IDisposable _subscription;
    private bool _isPaused;

    public ShortcutManager(IHotkeyService hotkeys, ISettingsService settings)
    {
        (_hotkeys, _settings) = (hotkeys, settings);
        _subscription = settings.Watch(_ => Apply());
    }

    public event Action<ShortcutAction>? Pressed;

    /// <summary>Whether another application owns the combination chosen for an action.</summary>
    public bool IsTaken(ShortcutAction action) => _active.TryGetValue(action, out var entry) && entry.Registration is null;

    /// <summary>Whether nobody is using a combination, not even this application.</summary>
    public bool IsFree(Hotkey hotkey)
    {
        using var attempt = _hotkeys.Register(hotkey, () => { });
        return attempt is not null;
    }

    /// <summary>The same key with other modifiers.</summary>
    public Hotkey? FindAlternative(Hotkey hotkey) =>
        Alternatives.Select(modifiers => hotkey with { Modifiers = modifiers }).Where(IsFree).Select(free => (Hotkey?)free).FirstOrDefault();

    /// <summary>Releases everything until disposed, so the user can press any combination to choose it.</summary>
    public IDisposable Pause()
    {
        _isPaused = true;
        Apply();
        return new Disposable(() =>
        {
            _isPaused = false;
            Apply();
        });
    }

    public void Dispose()
    {
        _subscription.Dispose();
        _isPaused = true;
        Apply();
    }

    private void Apply()
    {
        var wanted = new Dictionary<ShortcutAction, Hotkey>();
        foreach (var action in _isPaused ? [] : Enum.GetValues<ShortcutAction>())
        {
            if (Hotkey.TryParse(_settings.Current.Shortcuts[action], out var hotkey)) wanted[action] = hotkey;
        }

        // Releases first, because two actions may have exchanged their combinations.
        foreach (var (action, entry) in _active.Where(pair => !wanted.TryGetValue(pair.Key, out var hotkey) || hotkey != pair.Value.Hotkey).ToArray())
        {
            entry.Registration?.Dispose();
            _active.Remove(action);
        }
        foreach (var (action, hotkey) in wanted)
        {
            if (!_active.ContainsKey(action)) _active[action] = (hotkey, _hotkeys.Register(hotkey, () => Pressed?.Invoke(action)));
        }
    }
}
