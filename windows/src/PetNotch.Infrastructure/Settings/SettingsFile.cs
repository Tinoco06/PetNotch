using System.Text.Json;
using System.Text.Json.Nodes;
using Microsoft.Extensions.Logging;
using PetNotch.Core.Settings;
using PetNotch.Infrastructure.Storage;

namespace PetNotch.Infrastructure.Settings;

/// <summary>
/// Reads as much as possible from the file and never throws its contents away: whatever cannot be
/// understood stays in a copy next to it.
/// </summary>
public sealed partial class SettingsFile(string path, SettingsMigrator migrator, TimeProvider time, ILogger<SettingsFile> logger)
{
    /// <summary>A name that appears twice does not say which value is the good one.</summary>
    private static readonly JsonDocumentOptions Tolerant =
        new() { CommentHandling = JsonCommentHandling.Skip, AllowTrailingCommas = true, AllowDuplicateProperties = false };

    /// <summary>There is a file, but it could not be opened.</summary>
    private bool _isUnread;

    /// <summary>The copy that was made because something was wrong with the file.</summary>
    public string? RescuedCopy { get; private set; }

    public PetNotchSettings Load()
    {
        (RescuedCopy, _isUnread) = (null, false);
        try
        {
            if (!File.Exists(path)) return new();
            var (settings, isComplete) = Read(File.ReadAllBytes(path));
            if (isComplete) return settings;

            Rescue();
            Save(settings);
            return settings;
        }
        catch (Exception error) when (AtomicFile.IsStorageError(error))
        {
            _isUnread = true;
            LogUnreadable(logger, error);
            return new();
        }
    }

    public void Save(PetNotchSettings settings)
    {
        try
        {
            if (_isUnread && File.Exists(path)) Rescue();
            _isUnread = false;
            AtomicFile.Write(path, JsonSerializer.SerializeToUtf8Bytes(settings, JsonFormat.Options));
        }
        catch (Exception error) when (AtomicFile.IsStorageError(error))
        {
            LogNotSaved(logger, error);
        }
    }

    private void Rescue()
    {
        RescuedCopy = AtomicFile.KeepAside(path, time.GetLocalNow());
        LogRescued(logger, Path.GetFileName(RescuedCopy));
    }

    /// <returns>The settings, and whether everything in the file was understood.</returns>
    private (PetNotchSettings Settings, bool IsComplete) Read(byte[] contents)
    {
        try
        {
            if (JsonNode.Parse(contents, documentOptions: Tolerant) is not JsonObject document) return (new(), false);
            var isNewer = migrator.Upgrade(document);
            var hasDamage = RemoveDamagedSections(document);
            return (SettingsNormalizer.Normalize(document.Deserialize<PetNotchSettings>(JsonFormat.Options)!), !isNewer && !hasDamage);
        }
        catch (JsonException)
        {
            return (new(), false);
        }
    }

    /// <summary>One wrong value costs its section, not the whole file.</summary>
    private static bool RemoveDamagedSections(JsonObject document)
    {
        var damaged = document.Where(section => !CanRead(section.Key, section.Value)).Select(section => section.Key).ToArray();
        foreach (var section in damaged) document.Remove(section);
        return damaged.Length > 0;
    }

    private static bool CanRead(string name, JsonNode? value)
    {
        try
        {
            new JsonObject { [name] = value?.DeepClone() }.Deserialize<PetNotchSettings>(JsonFormat.Options);
            return true;
        }
        catch (JsonException)
        {
            return false;
        }
    }

    [LoggerMessage(LogLevel.Warning, "Part of the settings could not be understood. The original file is now {Copy}")]
    private static partial void LogRescued(ILogger logger, string copy);

    [LoggerMessage(LogLevel.Error, "Settings cannot be read")]
    private static partial void LogUnreadable(ILogger logger, Exception error);

    [LoggerMessage(LogLevel.Error, "Settings were not saved")]
    private static partial void LogNotSaved(ILogger logger, Exception error);
}
