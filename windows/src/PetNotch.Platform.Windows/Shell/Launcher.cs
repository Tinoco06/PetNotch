using System.ComponentModel;
using System.Diagnostics;
using Microsoft.Extensions.Logging;
using PetNotch.Core.Platform;

namespace PetNotch.Platform.Windows.Shell;

/// <summary>
/// Opens things, always as Windows would on a double click. It takes no arguments or command lines, so
/// a modified settings file cannot do more than open a program that is already on this computer.
/// </summary>
public sealed partial class Launcher(ILogger<Launcher> logger) : ILauncher
{
    private static readonly string[] AllowedExtensions = [".exe", ".lnk"];

    public void OpenWindowsSettings() => Open("ms-settings:");
    public void OpenTaskManager() => Open(Path.Combine(Environment.SystemDirectory, "Taskmgr.exe"));
    public void OpenFileExplorer() => Open(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "explorer.exe"));

    public void OpenFolder(string path)
    {
        if (Directory.Exists(path)) Open(path);
    }

    public void OpenLink(Uri link)
    {
        if (link is { IsAbsoluteUri: true, Scheme: "https" }) Open(link.AbsoluteUri);
    }

    public bool OpenApplication(string path) => CanOpen(path) && Open(path);

    public bool CanOpen(string path) =>
        path is [>= 'A' and <= 'Z' or >= 'a' and <= 'z', ':', '\\', ..]
        && AllowedExtensions.Contains(Path.GetExtension(path), StringComparer.OrdinalIgnoreCase)
        && new DriveInfo(path[..1]).DriveType is not (DriveType.Network or DriveType.NoRootDirectory)
        && File.Exists(path);

    private bool Open(string target)
    {
        try
        {
            // Programs expect to start in their folder. Shortcuts know where to start.
            var folder = Path.GetExtension(target).Equals(".exe", StringComparison.OrdinalIgnoreCase) ? Path.GetDirectoryName(target) : null;
            using var process = Process.Start(new ProcessStartInfo(target) { UseShellExecute = true, WorkingDirectory = folder ?? "" });
            return true;
        }
        catch (Exception error) when (error is Win32Exception or IOException)
        {
            // The user said no to the elevation prompt, or the program is broken.
            LogNotOpened(logger, error.HResult);
            return false;
        }
    }

    [LoggerMessage(LogLevel.Information, "Something could not be opened (0x{Code:X8})")]
    private static partial void LogNotOpened(ILogger logger, int code);
}
