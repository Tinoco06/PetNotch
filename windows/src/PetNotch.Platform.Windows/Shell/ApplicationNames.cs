using System.Runtime.InteropServices;
using Windows.Win32;
using Windows.Win32.UI.Shell;

namespace PetNotch.Platform.Windows.Shell;

/// <summary>Finds the name that the Start menu shows for an application.</summary>
internal static class ApplicationNames
{
    /// <param name="applicationId">An application user model id, or the file name of programs that have none.</param>
    public static unsafe string Find(string applicationId)
    {
        if (PInvoke.SHCreateItemFromParsingName<IShellItem>($@"shell:AppsFolder\{applicationId}", null, out var application).Succeeded)
        {
            application.GetDisplayName(SIGDN.SIGDN_NORMALDISPLAY, out var name);
            var text = name.ToString();
            Marshal.FreeCoTaskMem((nint)name.Value);
            if (text.Length > 0) return text;
        }
        return applicationId.EndsWith(".exe", StringComparison.OrdinalIgnoreCase) ? Path.GetFileNameWithoutExtension(applicationId) : applicationId;
    }
}
