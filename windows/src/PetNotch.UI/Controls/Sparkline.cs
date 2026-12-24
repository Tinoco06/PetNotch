using System.Windows;
using System.Windows.Media;

namespace PetNotch.UI.Controls;

/// <summary>Recent values as a line that enters from the right.</summary>
public sealed class Sparkline : FrameworkElement
{
    public static readonly DependencyProperty ValuesProperty = DependencyProperty.Register(
        nameof(Values), typeof(IReadOnlyList<double>), typeof(Sparkline), new FrameworkPropertyMetadata(null, FrameworkPropertyMetadataOptions.AffectsRender));

    public static readonly DependencyProperty StrokeProperty = DependencyProperty.Register(
        nameof(Stroke), typeof(Brush), typeof(Sparkline), new FrameworkPropertyMetadata(null, FrameworkPropertyMetadataOptions.AffectsRender));

    private const double Thickness = 1.5, FillOpacity = 0.14;

    /// <summary>From 0 to 1, oldest first.</summary>
    public IReadOnlyList<double>? Values
    {
        get => (IReadOnlyList<double>?)GetValue(ValuesProperty);
        set => SetValue(ValuesProperty, value);
    }

    public Brush? Stroke
    {
        get => (Brush?)GetValue(StrokeProperty);
        set => SetValue(StrokeProperty, value);
    }

    /// <summary>How many values fit from side to side.</summary>
    public int Capacity { get; set; } = 40;

    protected override void OnRender(DrawingContext drawingContext)
    {
        if (Values is not { Count: > 1 } values) return;
        var step = ActualWidth / (Capacity - 1);
        var start = ActualWidth - step * (values.Count - 1);
        var points = values.Select((value, index) => new Point(
            start + index * step, Thickness + (ActualHeight - 2 * Thickness) * (1 - Math.Clamp(value, 0, 1)))).ToArray();

        drawingContext.PushOpacity(FillOpacity);
        drawingContext.DrawGeometry(Stroke, null, Line([new(start, ActualHeight), .. points, new(ActualWidth, ActualHeight)], isClosed: true));
        drawingContext.Pop();
        drawingContext.DrawGeometry(null, new Pen(Stroke, Thickness) { LineJoin = PenLineJoin.Round }, Line(points, isClosed: false));
    }

    private static StreamGeometry Line(Point[] points, bool isClosed)
    {
        var line = new StreamGeometry();
        using (var context = line.Open())
        {
            context.BeginFigure(points[0], isClosed, isClosed);
            context.PolyLineTo(points[1..], !isClosed, false);
        }
        line.Freeze();
        return line;
    }
}
