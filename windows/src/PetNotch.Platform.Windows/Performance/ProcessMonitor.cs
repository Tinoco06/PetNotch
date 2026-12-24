using System.Diagnostics;
using PetNotch.Core.Platform;
using Windows.Win32;
using Windows.Win32.System.ProcessStatus;

namespace PetNotch.Platform.Windows.Performance;

public sealed class ProcessMonitor : IProcessMonitor
{
    private readonly DateTime _start;

    public ProcessMonitor()
    {
        using var process = Process.GetCurrentProcess();
        _start = process.StartTime.ToUniversalTime();
    }

    public ProcessUsage Read() => new(ReadMemory(), Environment.CpuUsage.TotalTime, DateTime.UtcNow - _start);

    private static unsafe long ReadMemory()
    {
        var counters = new PROCESS_MEMORY_COUNTERS_EX2 { cb = (uint)sizeof(PROCESS_MEMORY_COUNTERS_EX2) };
        if (PInvoke.K32GetProcessMemoryInfo(PInvoke.GetCurrentProcess(), (PROCESS_MEMORY_COUNTERS*)&counters, counters.cb))
            return (long)counters.PrivateWorkingSetSize;

        // Windows versions before 22H2 do not separate it, and the whole working set also counts what is shared.
        return Environment.WorkingSet;
    }
}
