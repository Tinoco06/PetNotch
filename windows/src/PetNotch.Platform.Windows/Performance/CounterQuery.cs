using Windows.Win32;
using Windows.Win32.System.Performance;

namespace PetNotch.Platform.Windows.Performance;

/// <summary>A set of performance counters read together. The ones a computer lacks just return nothing.</summary>
internal sealed unsafe class CounterQuery : IDisposable
{
    private const uint Success = 0;

    private readonly PDH_HQUERY _query;
    private byte[] _buffer = new byte[16 * 1024];

    public CounterQuery()
    {
        PDH_HQUERY query;
        _ = PInvoke.PdhOpenQuery(null, 0, &query);
        _query = query;
    }

    /// <param name="path">English path, valid in every language of Windows.</param>
    public nint Add(string path)
    {
        fixed (char* text = path)
        {
            PDH_HCOUNTER counter;
            return PInvoke.PdhAddEnglishCounter(_query, text, 0, &counter) == Success ? (nint)counter.Value : 0;
        }
    }

    public void Collect() => _ = PInvoke.PdhCollectQueryData(_query);

    /// <summary>The value of every instance of a counter.</summary>
    public IReadOnlyList<(string Name, double Value)> Read(nint counter)
    {
        if (counter == 0) return [];
        while (true)
        {
            fixed (byte* buffer = _buffer)
            {
                var (size, count) = ((uint)_buffer.Length, 0u);
                var items = (PDH_FMT_COUNTERVALUE_ITEM_W*)buffer;
                var result = PInvoke.PdhGetFormattedCounterArray((PDH_HCOUNTER)counter, PDH_FMT.PDH_FMT_DOUBLE, &size, &count, items);
                if (result == Success) return Copy(items, (int)count);
                if (result != PInvoke.PDH_MORE_DATA) return [];
                // Processes come and go, so it leaves room for a few more than there are now.
                _buffer = new byte[size * 3 / 2];
            }
        }
    }

    public void Dispose() => _ = PInvoke.PdhCloseQuery(_query);

    private static List<(string, double)> Copy(PDH_FMT_COUNTERVALUE_ITEM_W* items, int count)
    {
        var values = new List<(string, double)>(count);
        for (var i = 0; i < count; i++)
        {
            if (items[i].FmtValue.CStatus is Success or 1) values.Add((items[i].szName.ToString(), items[i].FmtValue.doubleValue));
        }
        return values;
    }
}
