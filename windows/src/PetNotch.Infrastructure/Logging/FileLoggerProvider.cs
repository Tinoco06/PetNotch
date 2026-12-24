using System.Globalization;
using Microsoft.Extensions.Logging;
using PetNotch.Infrastructure.Storage;

namespace PetNotch.Infrastructure.Logging;

/// <summary>
/// Writes to a small file that never leaves the computer unless the user shares it, which is why it does
/// not say who they are. When it is full it becomes the previous one, so logs take at most twice the
/// maximum size.
/// </summary>
public sealed class FileLoggerProvider(string folder, TimeProvider time, long maximumSize = 512 * 1024) : ILoggerProvider
{
    public const string FileName = "petnotch.log", PreviousFileName = "petnotch.previous.log";

    private static readonly string Profile = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);

    private readonly Lock _gate = new();
    private readonly string _path = Path.Combine(folder, FileName);

    public ILogger CreateLogger(string categoryName) => new FileLogger(this, categoryName[(categoryName.LastIndexOf('.') + 1)..]);

    public void Dispose() { }

    private void Write(LogLevel level, string category, string message, Exception? error)
    {
        var line = string.Create(CultureInfo.InvariantCulture, $"{time.GetUtcNow():yyyy-MM-dd HH:mm:ss.fff}Z {level,-11} {category}: {message}{Environment.NewLine}");
        var entry = error is null ? line : line + error + Environment.NewLine;
        if (Profile.Length > 0) entry = entry.Replace(Profile, "%USERPROFILE%", StringComparison.OrdinalIgnoreCase);
        try
        {
            lock (_gate)
            {
                Directory.CreateDirectory(folder);
                if (new FileInfo(_path) is { Exists: true } file && file.Length >= maximumSize)
                    File.Move(_path, Path.Combine(folder, PreviousFileName), overwrite: true);
                File.AppendAllText(_path, entry);
            }
        }
        catch (Exception storageError) when (AtomicFile.IsStorageError(storageError))
        {
            // There is nowhere left to report it, and a full disk must not take the application down.
        }
    }

    private sealed class FileLogger(FileLoggerProvider provider, string category) : ILogger
    {
        public IDisposable? BeginScope<TState>(TState state) where TState : notnull => null;
        public bool IsEnabled(LogLevel level) => level != LogLevel.None;

        public void Log<TState>(LogLevel level, EventId eventId, TState state, Exception? error, Func<TState, Exception?, string> formatter) =>
            provider.Write(level, category, formatter(state, error), error);
    }
}
