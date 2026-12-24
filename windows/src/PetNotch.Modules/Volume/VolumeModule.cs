using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;

namespace PetNotch.Modules.Volume;

public sealed class VolumeModule(IAudioService audio, ILocalizationService text) : ModuleBase(new(
    ModuleIds.Volume, IconKind.VolumeHigh, new(1, 0), IslandPriority.Medium, TimeSpan.FromSeconds(1.8), PanelPage.Now, 10))
{
    private readonly VolumePanel _panel = new(audio, text);
    private bool _isPanelVisible;

    public override object? Panel => audio.Current is null ? null : _panel;

    public override Glance? Glance => audio.Current is { } state
        ? new(IconFor(state), TextFormats.Percent(state.Level, text.Culture))
        : null;

    public override void SetPanelVisible(bool isVisible) => _isPanelVisible = isVisible;

    internal static IconKind IconFor(AudioState state) => state switch
    {
        { IsMuted: true } or { Level: <= 0 } => IconKind.VolumeMute,
        { Level: < 0.34 } => IconKind.VolumeLow,
        { Level: < 0.67 } => IconKind.VolumeMedium,
        _ => IconKind.VolumeHigh,
    };

    protected override void OnStart()
    {
        WatchChanges(audio, OnChanged);
        _panel.Update(audio.Current);
    }

    private void OnChanged(AudioState? previous, AudioState? current)
    {
        _panel.Update(current);
        // The card already shows it, and it is probably where the change comes from.
        if (current is null || _isPanelVisible) return;

        if (previous?.DeviceId != current.DeviceId)
            Context.Show("device", new CompactPresentation(IconKind.Speaker, current.DeviceName, text["Volume.Output"]));
        else
            Context.Show("level", new CompactPresentation(
                IconFor(current), text[current.IsMuted ? "Volume.Muted" : "Module.Volume"],
                TextFormats.Percent(current.Level, text.Culture), current.IsMuted ? 0 : current.Level, Tone.Accent));
    }
}
