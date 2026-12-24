using System.Text.Json;
using Microsoft.Extensions.Logging;
using PetNotch.Core.Platform;

namespace PetNotch.Infrastructure.Storage;

public sealed partial class JsonStateStore(string folder, TimeProvider time, ILogger<JsonStateStore> logger) : IStateStore
{
    /// <summary>Paths of the files that exist but could not be understood. Nothing is written over them without a copy.</summary>
    private readonly HashSet<string> _unread = [];

    public T? Load<T>(string name) where T : class
    {
        var path = PathOf(name);
        try
        {
            return File.Exists(path) ? JsonSerializer.Deserialize<T>(File.ReadAllBytes(path), JsonFormat.Options) : null;
        }
        catch (Exception error) when (error is JsonException || AtomicFile.IsStorageError(error))
        {
            _unread.Add(path);
            LogUnreadable(logger, name, error);
            return null;
        }
    }

    public void Save<T>(string name, T state) where T : class
    {
        var path = PathOf(name);
        try
        {
            if (_unread.Contains(path) && File.Exists(path)) AtomicFile.KeepAside(path, time.GetLocalNow());
            _unread.Remove(path);
            AtomicFile.Write(path, JsonSerializer.SerializeToUtf8Bytes(state, JsonFormat.Options));
        }
        catch (Exception error) when (AtomicFile.IsStorageError(error))
        {
            LogNotSaved(logger, name, error);
        }
    }

    private string PathOf(string name) => Path.Combine(folder, name + ".json");

    [LoggerMessage(LogLevel.Warning, "State {Name} cannot be read and starts again")]
    private static partial void LogUnreadable(ILogger logger, string name, Exception error);

    [LoggerMessage(LogLevel.Error, "State {Name} was not saved")]
    private static partial void LogNotSaved(ILogger logger, string name, Exception error);
}
