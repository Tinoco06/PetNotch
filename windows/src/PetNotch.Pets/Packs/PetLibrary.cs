using System.IO.Compression;
using Microsoft.Extensions.Logging;
using PetNotch.Core.Settings;
using PetNotch.Core.Updates;

namespace PetNotch.Pets.Packs;

/// <summary>The pets that come with the application and those the user installed.</summary>
/// <param name="canDecode">Whether the interface will be able to show an image.</param>
public sealed partial class PetLibrary(
    string builtInFolder, string userFolder, SemanticVersion appVersion, Func<byte[], bool> canDecode, ILogger<PetLibrary> logger)
{
    public const int MaximumArchiveSize = 4 * 1024 * 1024, MaximumEntries = 40;

    private IReadOnlyList<PetPack>? _packs;

    public event Action? Changed;

    /// <summary>With the usual one first. Broken packs are skipped, so one bad folder never leaves the user without pets.</summary>
    public IReadOnlyList<PetPack> Packs => _packs ??=
    [
        .. Load(builtInFolder, true).Concat(Load(userFolder, false))
            .DistinctBy(pack => pack.Manifest.Id)
            .OrderByDescending(pack => pack.Manifest.Id == PetSettings.UsualPet),
    ];

    /// <summary>The chosen pet, or the first one when it is no longer available.</summary>
    public PetPack? Find(string id) => Packs.FirstOrDefault(pack => pack.Manifest.Id == id) ?? (Packs.Count > 0 ? Packs[0] : null);

    /// <summary>Validates an archive completely in memory, and only then writes it to disk.</summary>
    /// <exception cref="PetPackException">The pack breaks one of the rules.</exception>
    public PetPack Install(Stream archive)
    {
        var files = Unpack(archive);
        var pack = PetPackReader.Read(name => files.GetValueOrDefault(name), appVersion, canDecode, isBuiltIn: false);
        var id = pack.Manifest.Id;
        if (Packs.Any(other => other.IsBuiltIn && other.Manifest.Id == id))
            throw new PetPackException(PetPackProblem.IdentifierReserved, id);

        var staging = Path.Combine(userFolder, $".{id}-{Guid.NewGuid():N}");
        Directory.CreateDirectory(staging);
        try
        {
            File.WriteAllBytes(Path.Combine(staging, PetPackReader.ManifestFile), files[PetPackReader.ManifestFile]);
            foreach (var (name, image) in pack.Images) File.WriteAllBytes(Path.Combine(staging, name), image);
            Replace(Path.Combine(userFolder, id), staging);
        }
        finally
        {
            if (Directory.Exists(staging)) Directory.Delete(staging, recursive: true);
        }
        Refresh();
        return pack;
    }

    public void Uninstall(string id)
    {
        if (Packs.FirstOrDefault(pack => pack.Manifest.Id == id) is not { IsBuiltIn: false }) return;
        Directory.Delete(Path.Combine(userFolder, id), recursive: true);
        Refresh();
    }

    /// <summary>Puts a folder in the place of another, which comes back if that is not possible.</summary>
    private static void Replace(string target, string replacement)
    {
        var (previous, isUpdate) = (replacement + ".old", Directory.Exists(target));
        if (isUpdate) Directory.Move(target, previous);
        try
        {
            Directory.Move(replacement, target);
        }
        catch when (isUpdate)
        {
            Directory.Move(previous, target);
            throw;
        }
        if (isUpdate) Directory.Delete(previous, recursive: true);
    }

    private static Dictionary<string, byte[]> Unpack(Stream archive)
    {
        if (archive.Length > MaximumArchiveSize) throw new PetPackException(PetPackProblem.TooLarge);
        try
        {
            using var zip = new ZipArchive(archive, ZipArchiveMode.Read);
            if (zip.Entries.Count > MaximumEntries) throw new PetPackException(PetPackProblem.TooLarge);

            var files = new Dictionary<string, byte[]>();
            foreach (var entry in zip.Entries)
            {
                // Names are matched against a whitelist without separators, so no path can leave the folder.
                var isAllowed = entry.FullName == PetPackReader.ManifestFile || PetPackReader.IsImageName(entry.FullName);
                if (!isAllowed || !files.TryAdd(entry.FullName, ReadBounded(entry)))
                    throw new PetPackException(PetPackProblem.UnsafeFile, entry.FullName);
            }
            return files;
        }
        catch (InvalidDataException error)
        {
            throw new PetPackException(PetPackProblem.NotAnArchive, error.Message, error);
        }
    }

    /// <summary>Counts what is really decompressed: the size declared by the archive may be a lie.</summary>
    private static byte[] ReadBounded(ZipArchiveEntry entry)
    {
        using var source = entry.Open();
        var buffer = new byte[PetPackReader.MaximumFileSize + 1];
        var length = source.ReadAtLeast(buffer, buffer.Length, throwOnEndOfStream: false);
        return length < buffer.Length ? buffer[..length] : throw new PetPackException(PetPackProblem.TooLarge, entry.FullName);
    }

    private IEnumerable<PetPack> Load(string root, bool isBuiltIn)
    {
        if (!Directory.Exists(root)) yield break;
        foreach (var folder in Directory.EnumerateDirectories(root).Where(path => PetPackReader.IsSafeIdentifier(Path.GetFileName(path))).Order())
        {
            if (TryLoad(folder, isBuiltIn) is { } pack) yield return pack;
        }
    }

    private PetPack? TryLoad(string folder, bool isBuiltIn)
    {
        try
        {
            var pack = PetPackReader.Read(name => ReadFile(Path.Combine(folder, name)), appVersion, canDecode, isBuiltIn);
            var hasItsName = pack.Manifest.Id == Path.GetFileName(folder);
            return hasItsName ? pack : throw new PetPackException(PetPackProblem.IdentifierInvalid, $"The folder of {pack.Manifest.Id} must have its name");
        }
        catch (Exception error) when (error is PetPackException or IOException or UnauthorizedAccessException)
        {
            LogSkipped(logger, Path.GetFileName(folder), error.Message);
            return null;
        }
    }

    private static byte[]? ReadFile(string path)
    {
        var file = new FileInfo(path);
        return file.Exists && file.Length <= PetPackReader.MaximumFileSize ? File.ReadAllBytes(path) : null;
    }

    private void Refresh()
    {
        _packs = null;
        Changed?.Invoke();
    }

    [LoggerMessage(LogLevel.Warning, "Pet pack {Folder} was skipped: {Reason}")]
    private static partial void LogSkipped(ILogger logger, string folder, string reason);
}
