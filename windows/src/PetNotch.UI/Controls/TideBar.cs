using System.Windows;
using System.Windows.Media;
using PetNotch.Core.Modules;
using PetNotch.UI.Theming;

namespace PetNotch.UI.Controls;

/// <summary>The tide line as a control: how much of something there is.</summary>
public sealed class TideBar : FrameworkElement
{
    public static readonly DependencyProperty ValueProperty = DependencyProperty.Register(
        nameof(Value), typeof(double), typeof(TideBar), new FrameworkPropertyMetadata(0.0, FrameworkPropertyMetadataOptions.AffectsRender));

    public static readonly DependencyProperty ToneProperty = DependencyProperty.Register(
        nameof(Tone), typeof(Tone), typeof(TideBar),
        new(Tone.Neutral, (target, e) => ((TideBar)target).SetResourceReference(FillProperty, ToneResources.For((Tone)e.NewValue))));

    private static readonly DependencyProperty TrackProperty = DependencyProperty.Register(
        "Track", typeof(Brush), typeof(TideBar), new FrameworkPropertyMetadata(null, FrameworkPropertyMetadataOptions.AffectsRender));

    private static readonly DependencyProperty FillProperty = DependencyProperty.Register(
        "Fill", typeof(Brush), typeof(TideBar), new FrameworkPropertyMetadata(null, FrameworkPropertyMetadataOptions.AffectsRender));

    public TideBar()
    {
        Height = 4;
        SetResourceReference(TrackProperty, "Brush.Track");
        SetResourceReference(FillProperty, "Brush.Accent");
    }

    /// <summary>From 0 to 1.</summary>
    public double Value
    {
        get => (double)GetValue(ValueProperty);
        set => SetValue(ValueProperty, value);
    }

    public Tone Tone
    {
        get => (Tone)GetValue(ToneProperty);
        set => SetValue(ToneProperty, value);
    }

    protected override void OnRender(DrawingContext drawingContext) =>
        Draw(drawingContext, new(RenderSize), Value, (Brush)GetValue(TrackProperty), (Brush)GetValue(FillProperty));

    internal static void Draw(DrawingContext context, Rect line, double value, Brush track, Brush fill)
    {
        var radius = line.Height / 2;
        context.DrawRoundedRectangle(track, null, line, radius, radius);
        if (value > 0) context.DrawRoundedRectangle(fill, null, new(line.X, line.Y, Math.Max(line.Height, line.Width * Math.Min(value, 1)), line.Height), radius, radius);
    }
}
