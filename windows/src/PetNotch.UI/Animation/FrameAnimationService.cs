using System.Windows.Media;
using PetNotch.Core.Animation;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;

namespace PetNotch.UI.Animation;

/// <summary>Moves animations with the frames of the monitor, and lets it rest when there are none.</summary>
public sealed class FrameAnimationService : IAnimationService, IDisposable
{
    private const int SavingFrameRate = 30;

    private readonly Animator _animator = new();
    private readonly FramePacer _pacer = new();
    private readonly DisposableBag _subscriptions = new();
    private readonly ISettingsService _settings;
    private readonly IVisualPreferences _preferences;
    private readonly EnergySaver _energySaver;

    public FrameAnimationService(ISettingsService settings, IVisualPreferences preferences, EnergySaver energySaver)
    {
        (_settings, _preferences, _energySaver) = (settings, preferences, energySaver);
        _animator.Started += () =>
        {
            _pacer.Restart();
            CompositionTarget.Rendering += OnFrame;
        };
        _subscriptions.Add(settings.Subscribe(_ => Configure()));
        _subscriptions.Add(preferences.Subscribe(_ => Configure()));
        _subscriptions.Add(energySaver.Subscribe(_ => Configure()));
        Configure();
    }

    public void Animate(string key, double[] from, double[] to, Motion motion, Action<double[]> apply, Action? completed = null) =>
        _animator.Animate(key, from, to, motion, apply, completed);

    public void Cancel(string key) => _animator.Cancel(key);

    public void Dispose()
    {
        CompositionTarget.Rendering -= OnFrame;
        _subscriptions.Dispose();
    }

    private void Configure()
    {
        var settings = _settings.Current;
        _animator.Speed = settings.Appearance.AnimationSpeed;
        _animator.ReducedMotion = settings.Appearance.ReducedMotion switch
        {
            ReducedMotion.On => true,
            ReducedMotion.Off => false,
            _ => !_preferences.Current.AreAnimationsEnabled,
        };
        var limit = settings.Performance.FrameRateLimit;
        _pacer.Interval = TimeSpan.FromSeconds(1.0 / (_energySaver.Current ? Math.Min(limit, SavingFrameRate) : limit));
    }

    private void OnFrame(object? sender, EventArgs e)
    {
        if (_pacer.Take(((RenderingEventArgs)e).RenderingTime) is not { } elapsed) return;
        _animator.Step(elapsed);
        if (!_animator.IsActive) CompositionTarget.Rendering -= OnFrame;
    }
}
