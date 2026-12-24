using System.Windows.Input;
using CommunityToolkit.Mvvm.Input;
using PetNotch.Core.Localization;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;

namespace PetNotch.UI.Settings.Rows;

/// <summary>Waits for the user to press a combination, and explains what is wrong with it.</summary>
public sealed partial class ShortcutRow(ShortcutAction action, ISettingsService settings, ShortcutManager shortcuts, ILocalizationService text)
    : SettingsRow(text[$"ShortcutAction.{action}"])
{
    private IDisposable? _pause;
    private string? _rejection;
    private Hotkey? _alternative;

    public bool IsRecording => _pause is not null;
    public bool HasKeys => Keys is not null;
    public string Label => IsRecording ? text["Shortcuts.Press"] : Keys ?? text["Shortcuts.None"];
    public string? Alternative => _alternative is { } hotkey ? text.Format("Shortcuts.Use", hotkey) : null;

    private string? Keys => settings.Current.Shortcuts[action];

    public override void Refresh()
    {
        Problem = _rejection ?? (shortcuts.IsTaken(action) ? text["Shortcuts.Taken"] : null);
        base.Refresh();
    }

    /// <summary>Takes a key pressed while recording.</summary>
    public void Press(Key key, ModifierKeys modifiers)
    {
        if (!IsRecording || key is Key.LeftCtrl or Key.RightCtrl or Key.LeftAlt or Key.RightAlt or Key.LeftShift or Key.RightShift or Key.LWin or Key.RWin) return;
        if (key == Key.Escape)
        {
            Stop();
            return;
        }

        var hotkey = new Hotkey(ToHotkey(modifiers), KeyInterop.VirtualKeyFromKey(key));
        if (!hotkey.IsValid) Reject("Shortcuts.Invalid");
        else if (OwnerOf(hotkey) is { } owner) Reject("Shortcuts.Repeated", text[$"ShortcutAction.{owner}"]);
        else if (!shortcuts.IsFree(hotkey))
        {
            _alternative = shortcuts.FindAlternative(hotkey);
            Reject("Shortcuts.Taken");
        }
        else Assign(hotkey.ToString());
    }

    /// <summary>Stops waiting for keys and leaves things as they were.</summary>
    public void Stop()
    {
        _pause?.Dispose();
        _pause = null;
        Refresh();
    }

    [RelayCommand]
    private void Record()
    {
        (_rejection, _alternative) = (null, null);
        _pause ??= shortcuts.Pause();
        Refresh();
    }

    [RelayCommand]
    private void UseAlternative() => Assign(_alternative?.ToString());

    [RelayCommand]
    private void Clear() => Assign(null);

    private void Assign(string? keys)
    {
        (_rejection, _alternative) = (null, null);
        settings.Update(current => current with { Shortcuts = current.Shortcuts.With(action, keys) });
        Stop();
    }

    private void Reject(string problem, params object[] values)
    {
        _rejection = text.Format(problem, values);
        Stop();
    }

    private ShortcutAction? OwnerOf(Hotkey hotkey) => Enum.GetValues<ShortcutAction>()
        .Where(other => other != action && settings.Current.Shortcuts[other] == hotkey.ToString())
        .Select(other => (ShortcutAction?)other).FirstOrDefault();

    private static HotkeyModifiers ToHotkey(ModifierKeys keys) =>
        (keys.HasFlag(ModifierKeys.Control) ? HotkeyModifiers.Control : 0) | (keys.HasFlag(ModifierKeys.Alt) ? HotkeyModifiers.Alt : 0) |
        (keys.HasFlag(ModifierKeys.Shift) ? HotkeyModifiers.Shift : 0) | (keys.HasFlag(ModifierKeys.Windows) ? HotkeyModifiers.Windows : 0);
}
