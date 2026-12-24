using PetNotch.Core.Settings;
using PetNotch.Core.Threading;

namespace PetNotch.Core.Platform;

/// <summary>Whether the application should spend as little as possible, by choice of the user or of Windows.</summary>
public sealed class EnergySaver(IUiDispatcher ui, ISettingsService settings, IPowerService power) : StateSource<bool>(ui, false)
{
    private readonly DisposableBag _subscriptions = new();

    protected override bool Start()
    {
        _subscriptions.Add(settings.Subscribe(_ => Publish(Evaluate())));
        _subscriptions.Add(power.Subscribe(_ => Publish(Evaluate())));
        return Evaluate();
    }

    protected override void Stop() => _subscriptions.Dispose();

    private bool Evaluate() => settings.Current.Performance.BatterySaver switch
    {
        BatterySaverBehavior.AlwaysSave => true,
        BatterySaverBehavior.NeverSave => false,
        _ => power.Current.IsBatterySaverOn,
    };
}
