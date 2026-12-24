using System.Diagnostics;
using System.IO.Pipes;

namespace PetNotch.Infrastructure.Instances;

/// <summary>Everything one copy can ask of another. Nothing else is accepted, and it carries no data.</summary>
public enum InstanceCommand : byte { OpenSettings = 1, Exit = 2 }

/// <summary>Allows one copy per user session, and lets the next ones leave a request before they close.</summary>
public sealed class SingleInstance : IDisposable
{
    private const PipeOptions Options = PipeOptions.CurrentUserOnly | PipeOptions.Asynchronous;
    private static readonly TimeSpan Patience = TimeSpan.FromSeconds(2), Pause = TimeSpan.FromMilliseconds(500);

    private readonly Mutex _mutex;
    private readonly string _name;
    private readonly CancellationTokenSource _stop = new();
    private readonly CancellationToken _stopping;

    private SingleInstance(Mutex mutex, string name) => (_mutex, _name, _stopping) = (mutex, name, _stop.Token);

    /// <returns>Null when another copy is already running.</returns>
    public static SingleInstance? TryAcquire(string name)
    {
        try
        {
            var mutex = new Mutex(false, $@"Local\{name}", out var isFirst);
            if (isFirst) return new(mutex, name);
            mutex.Dispose();
        }
        catch (UnauthorizedAccessException)
        {
            // It exists and belongs to a copy with more privileges.
        }
        return null;
    }

    /// <returns>Whether the running copy received the request.</returns>
    public static async Task<bool> SendAsync(string name, InstanceCommand command)
    {
        await using var pipe = new NamedPipeClientStream(".", PipeName(name), PipeDirection.Out, Options);
        try
        {
            await pipe.ConnectAsync(Patience, CancellationToken.None);
            await pipe.WriteAsync(new[] { (byte)command });
            return true;
        }
        catch (Exception error) when (error is TimeoutException or IOException or UnauthorizedAccessException)
        {
            return false;
        }
    }

    /// <summary>Attends requests until disposed. The handler runs on a background thread.</summary>
    public async Task ListenAsync(Action<InstanceCommand> received)
    {
        while (!_stopping.IsCancellationRequested)
        {
            await using var pipe = TryCreatePipe();
            if (pipe is null) await Task.Delay(Pause, _stopping).ConfigureAwait(ConfigureAwaitOptions.SuppressThrowing);
            else if (await ReceiveAsync(pipe).ConfigureAwait(false) is { } command) received(command);
        }
    }

    public void Dispose()
    {
        _stop.Cancel();
        _stop.Dispose();
        _mutex.Dispose();
    }

    /// <returns>Null while something else has the name, like the previous copy that has not closed yet.</returns>
    private NamedPipeServerStream? TryCreatePipe()
    {
        try
        {
            return new(PipeName(_name), PipeDirection.In, 1, PipeTransmissionMode.Byte, Options);
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    private async Task<InstanceCommand?> ReceiveAsync(NamedPipeServerStream pipe)
    {
        try
        {
            await pipe.WaitForConnectionAsync(_stopping);
            using var patience = CancellationTokenSource.CreateLinkedTokenSource(_stopping);
            patience.CancelAfter(Patience);
            var request = new byte[1];
            var length = await pipe.ReadAsync(request, patience.Token);
            return length == 1 && Enum.IsDefined((InstanceCommand)request[0]) ? (InstanceCommand)request[0] : null;
        }
        catch (Exception error) when (error is OperationCanceledException or IOException)
        {
            // Closing, or a client that left without asking for anything.
            return null;
        }
    }

    private static string PipeName(string name)
    {
        using var process = Process.GetCurrentProcess();
        return $"{name}.{process.SessionId}";
    }
}
