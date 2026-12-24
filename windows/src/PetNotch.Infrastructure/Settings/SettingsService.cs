using PetNotch.Core.Settings;
using PetNotch.Core.Threading;

namespace PetNotch.Infrastructure.Settings;

/// <summary>Applies changes at once and writes them a moment later, so dragging a slider is one write.</summary>
public sealed class SettingsService : StateSource<PetNotchSettings>, ISettingsService
{
    public static readonly TimeSpan SaveDelay = TimeSpan.FromMilliseconds(400);

    private readonly SettingsFile _file;
    private readonly Alarm _alarm;
    private bool _isPending;

    public SettingsService(SettingsFile file, TimeProvider time, IUiDispatcher ui) : base(ui, file.Load())
    {
        _file = file;
        _alarm = new Alarm(time, ui, Flush);
    }

    public void Update(Func<PetNotchSettings, PetNotchSettings> change)
    {
        var next = SettingsNormalizer.Normalize(change(Current));
        if (next == Current) return;
        _isPending = true;
        _alarm.Set(SaveDelay);
        Publish(next);
    }

    public void Reset() => Update(_ => new());

    /// <summary>Writes what is pending.</summary>
    public void Flush()
    {
        if (!_isPending) return;
        _isPending = false;
        _file.Save(Current);
    }

    protected override PetNotchSettings Start() => Current;
    protected override void Stop() { }

    protected override void Dispose(bool disposing)
    {
        _alarm.Dispose();
        Flush();
        base.Dispose(disposing);
    }
}
