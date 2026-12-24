using System.ComponentModel;
using System.Windows;
using System.Windows.Media;
using PetNotch.Core.Animation;
using PetNotch.Core.Modules;
using PetNotch.UI.Controls;
using PetNotch.UI.Theming;

namespace PetNotch.UI.Island;

/// <summary>
/// The line the pet stands on. It rises with the progress of whatever is going on, and it is the same
/// line in every state of the island.
/// </summary>
public sealed class TideLine(IAnimationService animations) : Sketch
{
    public const double Thickness = 2;

    private const string LevelKey = "island.tide";

    /// <summary>A smaller change is made at once, so a running timer does not keep the animations awake.</summary>
    private const double SmallestWave = 0.02;

    private object? _activity;
    private Rect _bounds = Rect.Empty;
    private double _level;

    /// <param name="bounds">Where it goes from side to side, or empty to hide it.</param>
    public void Stretch(Rect bounds)
    {
        _bounds = bounds;
        Draw();
    }

    /// <param name="activity">Presentation model of what is going on, or null when nothing is.</param>
    public void Follow(object? activity)
    {
        if (ReferenceEquals(activity, _activity)) return;
        if (_activity is INotifyPropertyChanged previous) previous.PropertyChanged -= OnActivityChanged;
        if (activity is INotifyPropertyChanged next) next.PropertyChanged += OnActivityChanged;
        _activity = activity;
        Rise();
    }

    private void OnActivityChanged(object? sender, PropertyChangedEventArgs e)
    {
        if (string.IsNullOrEmpty(e.PropertyName) || e.PropertyName == nameof(IHasProgress.Progress)) Rise();
    }

    private void Rise()
    {
        var level = _activity switch
        {
            CompactPresentation presentation => presentation.Progress,
            IHasProgress activity => activity.Progress,
            _ => null,
        } ?? 0;
        if (Math.Abs(level - _level) >= SmallestWave)
        {
            animations.Animate(LevelKey, _level, level, MotionTokens.Tide, SetLevel);
            return;
        }
        animations.Cancel(LevelKey);
        SetLevel(level);
    }

    private void SetLevel(double level)
    {
        _level = level;
        Draw();
    }

    private void Draw()
    {
        using var context = Redraw();
        if (_bounds.IsEmpty) return;
        var tone = (_activity as CompactPresentation)?.Tone ?? Tone.Accent;
        TideBar.Draw(context, _bounds, _level, (Brush)FindResource("Brush.Track"), (Brush)FindResource(ToneResources.For(tone)));
    }
}
