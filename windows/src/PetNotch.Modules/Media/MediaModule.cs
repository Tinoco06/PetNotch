using PetNotch.Core.Island;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;

namespace PetNotch.Modules.Media;

public sealed class MediaModule : ModuleBase
{
    private static readonly TimeSpan WatchedInterval = TimeSpan.FromSeconds(1), AmbientInterval = TimeSpan.FromSeconds(5);

    private readonly IMediaService _media;
    private readonly MediaPanel _panel;
    private readonly Alarm _alarm;
    private bool _isPanelVisible;

    public MediaModule(IMediaService media, TimeProvider time, IUiDispatcher ui) : base(new(
        ModuleIds.Media, IconKind.Music, new(1, 0), IslandPriority.Low, TimeSpan.FromSeconds(3), PanelPage.Now, 0))
    {
        _media = media;
        _panel = new MediaPanel(media, time);
        _panel.SessionChosen += () => OnChanged(media.Current);
        _alarm = NewAlarm(time, ui, UpdateTimeline);
    }

    public override object? Panel => _panel.HasSession ? _panel : null;

    public override void SetPanelVisible(bool isVisible)
    {
        _isPanelVisible = isVisible;
        UpdateTimeline();
    }

    protected override void OnStart() => Watch(_media, OnChanged);

    protected override void OnStop() => _panel.Update(MediaState.Empty);

    private void OnChanged(MediaState state)
    {
        _panel.Update(state);
        if (_panel.IsPlaying) Context.Pin("playing", _panel);
        else Context.Remove("playing");
        UpdateTimeline();
    }

    /// <summary>The position moves by itself while playing, so it is only worked out as often as it is noticed.</summary>
    private void UpdateTimeline()
    {
        _panel.UpdatePosition();
        _alarm.Set(_panel is { IsPlaying: true, HasTimeline: true } ? _isPanelVisible ? WatchedInterval : AmbientInterval : null);
    }
}
