using System.Windows.Controls;
using System.Windows.Input;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.UI.Settings;

/// <summary>The button of a <see cref="ShortcutRow"/>. While it waits for a combination, every key is for it.</summary>
public sealed class ShortcutButton : Button
{
    public ShortcutButton() => SetResourceReference(StyleProperty, typeof(Button));

    private ShortcutRow? Row => DataContext as ShortcutRow;

    protected override void OnPreviewKeyDown(KeyEventArgs e)
    {
        if (Row is not { IsRecording: true } row) return;
        row.Press(e.Key == Key.System ? e.SystemKey : e.Key, Keyboard.Modifiers);
        e.Handled = true;
    }

    protected override void OnLostKeyboardFocus(KeyboardFocusChangedEventArgs e)
    {
        base.OnLostKeyboardFocus(e);
        if (Row is { IsRecording: true } row) row.Stop();
    }
}
