using CommunityToolkit.Mvvm.Input;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;

namespace PetNotch.Modules.Timers;

public sealed partial class CountdownTimer(TimeProvider time, ILocalizationService text) : TimerActivity(time, text)
{
    private const int DefaultMinutes = 10, MaximumMinutes = 600;

    private int _minutes = DefaultMinutes;

    public static IReadOnlyList<int> Presets { get; } = [1, 5, 10, 15, 30, 60];

    public override string Name => Text["Timer.Countdown"];
    public override IconKind Icon => IconKind.Timer;
    public override TimeSpan? Duration => TimeSpan.FromMinutes(Minutes);

    /// <summary>Changing it while it runs makes it longer or shorter, but never shorter than the time already spent.</summary>
    public int Minutes
    {
        get => _minutes;
        set
        {
            var minutes = Math.Clamp(value, (int)Time.Elapsed.TotalMinutes + 1, MaximumMinutes);
            if (minutes == _minutes) return;
            _minutes = minutes;
            NotifyChanged();
        }
    }

    internal override (string Title, string Detail) Finish()
    {
        base.Finish();
        return (Text["Timer.CountdownDone"], Text.Format("Timer.Minutes", Minutes));
    }

    internal void Restore(RunningTimeState time, int minutes)
    {
        _minutes = Math.Clamp(minutes, 1, MaximumMinutes);
        Time.Restore(time);
    }

    [RelayCommand]
    private void StartPreset(int minutes)
    {
        Time.Reset();
        _minutes = minutes;
        Time.Start();
        NotifyChanged();
    }

    [RelayCommand]
    private void AddMinute() => Minutes++;

    [RelayCommand]
    private void RemoveMinute() => Minutes--;
}
