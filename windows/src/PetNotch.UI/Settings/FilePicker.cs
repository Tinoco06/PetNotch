using Microsoft.Win32;

namespace PetNotch.UI.Settings;

/// <summary>Lets the user choose a file with the dialog of Windows.</summary>
public interface IFilePicker
{
    /// <param name="kind">What the dialog calls these files.</param>
    /// <param name="pattern">Such as <c>*.exe;*.lnk</c>.</param>
    /// <returns>Null when the user changes their mind.</returns>
    string? Pick(string kind, string pattern);
}

public sealed class FilePicker : IFilePicker
{
    public string? Pick(string kind, string pattern)
    {
        // Shortcuts are wanted as they are, because they know more than the program they point to.
        var dialog = new OpenFileDialog { Filter = $"{kind}|{pattern}", DereferenceLinks = false };
        return dialog.ShowDialog() == true ? dialog.FileName : null;
    }
}
