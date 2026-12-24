using System.Runtime.InteropServices;
using PetNotch.Core.Platform;
using Windows.Win32;
using Windows.Win32.System.SystemInformation;
using FILETIME = System.Runtime.InteropServices.ComTypes.FILETIME;

namespace PetNotch.Platform.Windows.Performance;

/// <summary>Reads the counters of Windows. Rates are measured from one sample to the next.</summary>
internal sealed class SystemCounters : IDisposable
{
    private readonly CounterQuery _query = new();
    private readonly nint _gpu, _diskIdle, _received, _sent;
    private (ulong Idle, ulong Total) _processor = ReadProcessor();

    public SystemCounters()
    {
        _gpu = _query.Add(@"\GPU Engine(*)\Utilization Percentage");
        _diskIdle = _query.Add(@"\PhysicalDisk(*)\% Idle Time");
        _received = _query.Add(@"\Network Interface(*)\Bytes Received/sec");
        _sent = _query.Add(@"\Network Interface(*)\Bytes Sent/sec");
        _query.Collect();
    }

    public PerformanceSample Sample()
    {
        _query.Collect();
        var memory = new MEMORYSTATUSEX { dwLength = (uint)Marshal.SizeOf<MEMORYSTATUSEX>() };
        PInvoke.GlobalMemoryStatusEx(ref memory);
        var (total, used) = ((long)memory.ullTotalPhys, (long)(memory.ullTotalPhys - memory.ullAvailPhys));

        return new(
            MeasureProcessor(), total > 0 ? (double)used / total : 0, used, total,
            BusiestEngine(_query.Read(_gpu)), BusiestDisk(_query.Read(_diskIdle)),
            // Virtual adapters repeat the traffic of the real one, so the largest is closer to the truth than the sum.
            _query.Read(_received).Select(item => item.Value).DefaultIfEmpty().Max(),
            _query.Read(_sent).Select(item => item.Value).DefaultIfEmpty().Max());
    }

    public void Dispose() => _query.Dispose();

    /// <summary>
    /// There is one counter per process and engine, named <c>pid_4_luid_…_eng_0_engtype_3D</c>. As in
    /// Task Manager, the load of the GPU is that of its busiest engine.
    /// </summary>
    internal static double? BusiestEngine(IReadOnlyList<(string Name, double Value)> engines) => engines
        .GroupBy(engine => engine.Name[Math.Max(0, engine.Name.IndexOf("luid", StringComparison.Ordinal))..])
        .Select(engine => (double?)Math.Clamp(engine.Sum(process => process.Value) / 100, 0, 1)).Max();

    internal static double? BusiestDisk(IReadOnlyList<(string Name, double Value)> idle) => idle
        .Where(disk => disk.Name != "_Total").Select(disk => (double?)Math.Clamp(1 - disk.Value / 100, 0, 1)).Max();

    private double MeasureProcessor()
    {
        var (before, now) = (_processor, ReadProcessor());
        _processor = now;
        var elapsed = now.Total - before.Total;
        return elapsed == 0 ? 0 : Math.Clamp(1 - (double)(now.Idle - before.Idle) / elapsed, 0, 1);
    }

    /// <remarks>The time of the kernel already includes the idle time.</remarks>
    private static (ulong Idle, ulong Total) ReadProcessor()
    {
        static ulong Ticks(FILETIME time) => (ulong)(uint)time.dwHighDateTime << 32 | (uint)time.dwLowDateTime;
        PInvoke.GetSystemTimes(out var idle, out var kernel, out var user);
        return (Ticks(idle), Ticks(kernel) + Ticks(user));
    }
}
