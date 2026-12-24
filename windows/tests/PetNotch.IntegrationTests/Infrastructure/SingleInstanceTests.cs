using System.Diagnostics;
using System.IO.Pipes;
using System.Threading.Channels;
using PetNotch.Infrastructure.Instances;

namespace PetNotch.Tests;

public sealed class SingleInstanceTests
{
    private readonly string _name = $"PetNotch.Test.{Guid.NewGuid():N}";

    [Fact]
    public async Task Second_copy_is_refused_and_can_leave_requests()
    {
        var received = Channel.CreateUnbounded<InstanceCommand>();
        var first = SingleInstance.TryAcquire(_name);
        Assert.NotNull(first);
        Assert.Null(SingleInstance.TryAcquire(_name));

        var listening = first.ListenAsync(command => received.Writer.TryWrite(command));
        Assert.True(await SingleInstance.SendAsync(_name, InstanceCommand.OpenSettings));
        Assert.True(await SingleInstance.SendAsync(_name, InstanceCommand.Exit));
        var stop = TestContext.Current.CancellationToken;
        Assert.Equal(InstanceCommand.OpenSettings, await received.Reader.ReadAsync(stop));
        Assert.Equal(InstanceCommand.Exit, await received.Reader.ReadAsync(stop));

        first.Dispose();
        await listening.WaitAsync(TimeSpan.FromSeconds(5), stop);
        using var next = SingleInstance.TryAcquire(_name);
        Assert.NotNull(next);
    }

    [Fact]
    public async Task Unknown_requests_are_ignored()
    {
        var received = Channel.CreateUnbounded<InstanceCommand>();
        using var instance = SingleInstance.TryAcquire(_name);
        _ = instance!.ListenAsync(command => received.Writer.TryWrite(command));

        await SendRawAsync([200]);
        await SendRawAsync([]);
        await SingleInstance.SendAsync(_name, InstanceCommand.OpenSettings);
        Assert.Equal(InstanceCommand.OpenSettings, await received.Reader.ReadAsync(TestContext.Current.CancellationToken));
        Assert.Equal(0, received.Reader.Count);
    }

    [Fact]
    public async Task Listening_starts_as_soon_as_it_can()
    {
        var received = Channel.CreateUnbounded<InstanceCommand>();
        using var instance = SingleInstance.TryAcquire(_name);
        Task listening;
        await using (new NamedPipeServerStream(PipeName, PipeDirection.In, 1))
        {
            listening = instance!.ListenAsync(command => received.Writer.TryWrite(command));
            Assert.False(listening.IsCompleted);
        }
        Assert.True(await SingleInstance.SendAsync(_name, InstanceCommand.OpenSettings));
        Assert.Equal(InstanceCommand.OpenSettings, await received.Reader.ReadAsync(TestContext.Current.CancellationToken));
        Assert.False(listening.IsCompleted);
    }

    [Fact]
    public async Task Nobody_listening_is_reported() => Assert.False(await SingleInstance.SendAsync(_name, InstanceCommand.Exit));

    private string PipeName => $"{_name}.{Process.GetCurrentProcess().SessionId}";

    private async Task SendRawAsync(byte[] request)
    {
        await using var pipe = new NamedPipeClientStream(".", PipeName, PipeDirection.Out);
        await pipe.ConnectAsync(5000, TestContext.Current.CancellationToken);
        await pipe.WriteAsync(request, TestContext.Current.CancellationToken);
    }
}
