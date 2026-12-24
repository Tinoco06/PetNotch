using System.Globalization;
using PetNotch.Core.Localization;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;

namespace PetNotch.Tests;

/// <summary>Treats the test thread as the UI thread and runs everything at once.</summary>
internal sealed class ImmediateDispatcher : IUiDispatcher
{
    public bool CheckAccess() => true;
    public void Post(Action action) => action();
}

/// <summary>State controlled by the test. Counts how often it is started and stopped.</summary>
internal class FakeSource<T>(T initial) : StateSource<T>(new ImmediateDispatcher(), initial)
{
    private T _value = initial;

    public int Starts { get; private set; }
    public int Stops { get; private set; }

    public void Set(T value)
    {
        _value = value;
        Publish(value);
    }

    protected override T Start()
    {
        Starts++;
        return _value;
    }

    protected override void Stop() => Stops++;
}

internal sealed class FakeSettings(PetNotchSettings? initial = null) : FakeSource<PetNotchSettings>(initial ?? new()), ISettingsService
{
    public void Update(Func<PetNotchSettings, PetNotchSettings> change) => Set(change(Current));
    public void Reset() => Set(new());
}

/// <summary>Returns the keys, so tests do not depend on wording.</summary>
internal sealed class KeyText : ILocalizationService
{
    public CultureInfo Culture { get; private set; } = CultureInfo.GetCultureInfo("en-US");
    public string this[string key] => key;
    public event Action? Changed;

    public void Use(string? language)
    {
        Culture = CultureInfo.GetCultureInfo(language!);
        Changed?.Invoke();
    }
}
