using System.Windows;
using System.Windows.Media;

namespace PetNotch.UI.Controls;

/// <summary>A drawing that can change in every frame, because replacing it never causes a layout pass.</summary>
public class Sketch : FrameworkElement
{
    private readonly DrawingVisual _drawing = new();

    public Sketch() => AddVisualChild(_drawing);

    protected override int VisualChildrenCount => 1;
    protected override Visual GetVisualChild(int index) => _drawing;

    /// <summary>Close the context to show what was drawn.</summary>
    public DrawingContext Redraw() => _drawing.RenderOpen();
}
