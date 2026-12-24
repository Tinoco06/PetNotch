using System.Globalization;
using System.IO;
using System.Security.Cryptography;
using System.Text;

namespace PetNotch.App;

/// <summary>What the command line asks for. Anything unknown is ignored.</summary>
public sealed record StartupOptions
{
    private const string Settings = "--settings", Background = "--background", Quit = "--quit", Restart = "--restart", Data = "--data";

    /// <summary>What Windows runs when the user signs in.</summary>
    public static string BackgroundCommand => $"\"{Environment.ProcessPath}\" {Background}";

    public bool OpensSettings { get; init; }

    /// <summary>Nobody is waiting for it, so it must not call anyone's attention.</summary>
    public bool IsBackground { get; init; }

    /// <summary>Closes the copy that is running, instead of starting one.</summary>
    public bool ClosesOther { get; init; }

    /// <summary>The copy that asked for this one, which is still closing.</summary>
    public int? PreviousProcess { get; init; }

    /// <summary>Another place for the files. A copy with its own place does not know about the others.</summary>
    public string? DataFolder { get; init; }

    public string InstanceName => DataFolder is null ? nameof(PetNotch)
        : $"{nameof(PetNotch)}.{Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(Path.GetFullPath(DataFolder).ToUpperInvariant())).AsSpan(0, 8))}";

    public static StartupOptions Parse(IReadOnlyList<string> arguments)
    {
        string? ValueOf(string name) => arguments.SkipWhile(argument => argument != name).Skip(1).FirstOrDefault();
        return new()
        {
            OpensSettings = arguments.Contains(Settings),
            IsBackground = arguments.Contains(Background),
            ClosesOther = arguments.Contains(Quit),
            PreviousProcess = int.TryParse(ValueOf(Restart), CultureInfo.InvariantCulture, out var process) ? process : null,
            DataFolder = ValueOf(Data),
        };
    }

    /// <summary>The command line for a copy that takes the place of this one.</summary>
    public IReadOnlyList<string> ForNextCopy() =>
        [Restart, Environment.ProcessId.ToString(CultureInfo.InvariantCulture), .. DataFolder is null ? [] : new[] { Data, DataFolder }];
}
