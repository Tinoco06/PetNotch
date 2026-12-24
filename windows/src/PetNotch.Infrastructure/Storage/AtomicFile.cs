using System.Globalization;

namespace PetNotch.Infrastructure.Storage;

internal static class AtomicFile
{
    /// <summary>A crash or a power loss leaves the old contents or the new ones, never half of them.</summary>
    public static void Write(string path, ReadOnlySpan<byte> contents)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        var temporary = path + ".tmp";
        using (var stream = new FileStream(temporary, FileMode.Create, FileAccess.Write, FileShare.None, 4096, FileOptions.WriteThrough))
            stream.Write(contents);
        File.Move(temporary, path, overwrite: true);
    }

    /// <summary>Copies a file next to itself, for those that are about to be replaced without knowing what was in them.</summary>
    /// <returns>The path of the copy.</returns>
    public static string KeepAside(string path, DateTimeOffset now)
    {
        var copy = Path.ChangeExtension(path, now.ToString("yyyyMMdd-HHmmss", CultureInfo.InvariantCulture) + Path.GetExtension(path));
        File.Copy(path, copy, overwrite: true);
        return copy;
    }

    /// <summary>What reading or writing a file may throw when the disk or its permissions are to blame.</summary>
    public static bool IsStorageError(Exception error) => error is IOException or UnauthorizedAccessException;
}
