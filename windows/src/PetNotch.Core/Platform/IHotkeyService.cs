namespace PetNotch.Core.Platform;

[Flags]
public enum HotkeyModifiers { None = 0, Alt = 1, Control = 2, Shift = 4, Windows = 8 }

/// <summary>A key combination, written as <c>Ctrl+Alt+N</c>.</summary>
/// <param name="VirtualKey">Windows virtual key code of a letter, a digit, or F1 to F24.</param>
public readonly record struct Hotkey(HotkeyModifiers Modifiers, int VirtualKey)
{
    private const int F1 = 0x70, F24 = 0x87;

    /// <summary>Plain keys and Shift alone would interfere with typing.</summary>
    public bool IsValid =>
        (Modifiers & ~HotkeyModifiers.Shift) != 0 && VirtualKey is >= '0' and <= '9' or >= 'A' and <= 'Z' or >= F1 and <= F24;

    public static bool TryParse(string? text, out Hotkey hotkey)
    {
        hotkey = default;
        var modifiers = HotkeyModifiers.None;
        var key = 0;
        foreach (var part in (text ?? "").Split('+', StringSplitOptions.TrimEntries))
        {
            switch (part.ToUpperInvariant())
            {
                case "CTRL": modifiers |= HotkeyModifiers.Control; break;
                case "ALT": modifiers |= HotkeyModifiers.Alt; break;
                case "SHIFT": modifiers |= HotkeyModifiers.Shift; break;
                case "WIN": modifiers |= HotkeyModifiers.Windows; break;
                case [var single] when key == 0: key = single; break;
                case ['F', .. var number] when key == 0 && int.TryParse(number, out var index): key = F1 + index - 1; break;
                default: return false;
            }
        }
        hotkey = new(modifiers, key);
        return hotkey.IsValid;
    }

    public override string ToString()
    {
        var key = VirtualKey >= F1 ? $"F{VirtualKey - F1 + 1}" : ((char)VirtualKey).ToString();
        return string.Join('+', Names().Append(key));
    }

    private IEnumerable<string> Names()
    {
        if (Modifiers.HasFlag(HotkeyModifiers.Control)) yield return "Ctrl";
        if (Modifiers.HasFlag(HotkeyModifiers.Alt)) yield return "Alt";
        if (Modifiers.HasFlag(HotkeyModifiers.Shift)) yield return "Shift";
        if (Modifiers.HasFlag(HotkeyModifiers.Windows)) yield return "Win";
    }
}

public interface IHotkeyService
{
    /// <returns>Dispose it to release the combination. Null when another application owns it.</returns>
    IDisposable? Register(Hotkey hotkey, Action pressed);
}
