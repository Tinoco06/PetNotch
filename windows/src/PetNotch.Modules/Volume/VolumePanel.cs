using CommunityToolkit.Mvvm.ComponentModel;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;

namespace PetNotch.Modules.Volume;

public sealed class VolumePanel(IAudioService audio, ILocalizationService text) : ObservableObject
{
    private AudioState? _state;

    public string DeviceName => _state?.DeviceName ?? "";
    public IconKind Icon => _state is null ? IconKind.VolumeMute : VolumeModule.IconFor(_state);
    public string LevelText => TextFormats.Percent(Level, text.Culture);

    public double Level
    {
        get => _state?.Level ?? 0;
        set
        {
            var level = Math.Round(value, 2);
            if (_state is null || level == _state.Level) return;
            Update(_state with { Level = level, IsMuted = _state.IsMuted && level == 0 });
            audio.SetLevel(level);
            if (audio.Current?.IsMuted == true && level > 0) audio.SetMuted(false);
        }
    }

    public bool IsMuted
    {
        get => _state?.IsMuted ?? false;
        set
        {
            if (_state is null || value == _state.IsMuted) return;
            Update(_state with { IsMuted = value });
            audio.SetMuted(value);
        }
    }

    internal void Update(AudioState? state)
    {
        if (state == _state) return;
        _state = state;
        OnPropertyChanged(string.Empty);
    }
}
