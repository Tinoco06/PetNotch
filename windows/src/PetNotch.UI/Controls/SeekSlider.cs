using System.Windows;
using System.Windows.Automation;
using System.Windows.Automation.Peers;
using System.Windows.Automation.Provider;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;

namespace PetNotch.UI.Controls;

/// <summary>
/// A slider that follows a position that moves by itself, and changes it only when the user lets go.
/// Doing it at every step would make players stutter.
/// </summary>
public sealed class SeekSlider : Slider
{
    public static readonly DependencyProperty PositionProperty = DependencyProperty.Register(
        nameof(Position), typeof(double), typeof(SeekSlider),
        new FrameworkPropertyMetadata(0.0, FrameworkPropertyMetadataOptions.BindsTwoWayByDefault, (target, e) => ((SeekSlider)target).Follow((double)e.NewValue)));

    private bool _isDragging;

    public SeekSlider() => SetResourceReference(StyleProperty, typeof(Slider));

    public double Position
    {
        get => (double)GetValue(PositionProperty);
        set => SetValue(PositionProperty, value);
    }

    protected override void OnThumbDragStarted(DragStartedEventArgs e)
    {
        base.OnThumbDragStarted(e);
        _isDragging = true;
    }

    protected override void OnThumbDragCompleted(DragCompletedEventArgs e)
    {
        base.OnThumbDragCompleted(e);
        _isDragging = false;
        Commit();
    }

    protected override void OnPreviewMouseLeftButtonDown(MouseButtonEventArgs e)
    {
        base.OnPreviewMouseLeftButtonDown(e);
        // Handled means that it has jumped to the point of the click.
        if (e.Handled) Commit();
    }

    protected override void OnKeyUp(KeyEventArgs e)
    {
        base.OnKeyUp(e);
        Commit();
    }

    protected override AutomationPeer OnCreateAutomationPeer() => new Peer(this);

    private void Follow(double position)
    {
        if (!_isDragging) SetCurrentValue(ValueProperty, position);
    }

    private void Commit() => SetCurrentValue(PositionProperty, Value);

    /// <summary>Those who do not use the mouse or the keyboard say where to go at once.</summary>
    private sealed class Peer(SeekSlider slider) : SliderAutomationPeer(slider), IRangeValueProvider
    {
        void IRangeValueProvider.SetValue(double value)
        {
            if (!IsEnabled()) throw new ElementNotEnabledException();
            slider.SetCurrentValue(ValueProperty, value);
            slider.Commit();
        }
    }
}
