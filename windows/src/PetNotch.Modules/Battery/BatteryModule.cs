using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;

namespace PetNotch.Modules.Battery;

/// <summary>Quiet on computers without a battery.</summary>
public sealed class BatteryModule(IPowerService power, ISettingsService settings, ILocalizationService text) : ModuleBase(new(
    ModuleIds.Battery, IconKind.Battery, new(1, 0), IslandPriority.Medium, TimeSpan.FromSeconds(3), PanelPage.Now, 20))
{
    private enum Charge { Normal, Low, Critical }

    public override object? Panel => power.Current is { HasBattery: true } state
        ? new StatusPanel(IconFor(state), PercentText(state), Describe(state), ToneFor(state))
        : null;

    public override Glance? Glance => power.Current is { HasBattery: true } state
        ? new(IconFor(state), PercentText(state), ToneFor(state))
        : null;

    protected override void OnStart()
    {
        WatchChanges(power, OnChanged);
        if (ChargeOf(power.Current) != Charge.Normal) WarnAbout(power.Current);
    }

    private void OnChanged(PowerState previous, PowerState current)
    {
        if (!current.HasBattery) return;

        if (current.IsPluggedIn != previous.IsPluggedIn)
        {
            Context.Remove("low");
            Show("charger", text[current.IsPluggedIn ? "Battery.PluggedIn" : "Battery.Unplugged"], current);
        }
        // Warns once per level, however much the reading wavers around it.
        if (ChargeOf(current) > ChargeOf(previous)) WarnAbout(current);
        else if (current.IsBatterySaverOn != previous.IsBatterySaverOn)
            Context.Show("saver", new CompactPresentation(
                IconKind.BatterySaver, text["Battery.Saver"], text[current.IsBatterySaverOn ? "On" : "Off"]));
    }

    private void WarnAbout(PowerState state)
    {
        var isCritical = ChargeOf(state) == Charge.Critical;
        Show("low", text[isCritical ? "Battery.Critical" : "Battery.Low"], state, isCritical ? IslandPriority.Critical : IslandPriority.High);
    }

    private void Show(string key, string title, PowerState state, IslandPriority? priority = null) => Context.Show(
        key, new CompactPresentation(IconFor(state), title, PercentText(state), state.Percent / 100.0, ToneFor(state)), priority);

    private Charge ChargeOf(PowerState state)
    {
        var limits = settings.Current.Battery;
        if (state is not { HasBattery: true, IsPluggedIn: false, Percent: { } percent }) return Charge.Normal;
        return percent <= limits.CriticalPercent ? Charge.Critical : percent <= limits.LowPercent ? Charge.Low : Charge.Normal;
    }

    private Tone ToneFor(PowerState state) => ChargeOf(state) switch
    {
        Charge.Critical => Tone.Critical,
        Charge.Low => Tone.Warning,
        _ => state.IsPluggedIn ? Tone.Positive : Tone.Neutral,
    };

    private IconKind IconFor(PowerState state) =>
        state.IsCharging ? IconKind.BatteryCharging
        : state.IsPluggedIn ? IconKind.Plug
        : ChargeOf(state) == Charge.Normal ? IconKind.Battery : IconKind.BatteryLow;

    private string PercentText(PowerState state) => TextFormats.Percent(state.Percent / 100.0, text.Culture);

    private string Describe(PowerState state) => state switch
    {
        { IsCharging: true } => text["Battery.Charging"],
        { IsPluggedIn: true } => text["Battery.PluggedIn"],
        { TimeRemaining: { } left } => text.Format("Battery.Remaining", (int)left.TotalHours, left.Minutes),
        _ => text["Battery.OnBattery"],
    };
}
