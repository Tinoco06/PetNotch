using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Media;
using PetNotch.Core.Animation;
using PetNotch.Core.Display;
using PetNotch.Core.Island;
using PetNotch.Core.Settings;
using PetNotch.Pets;
using PetNotch.UI.Controls;
using PetNotch.UI.Theming;

namespace PetNotch.UI.Island;

/// <summary>The outline of the island at one moment, in units of its window.</summary>
public readonly record struct IslandOutline(Rect Bounds, double Radius, double Opacity)
{
    /// <summary>Corners are a little longer than tall, like those of a pebble.</summary>
    private const double PebbleRatio = 1.2;

    public double RadiusX => Math.Min(Radius * PebbleRatio, Bounds.Width / 2);
}

/// <summary>
/// Draws the island. It lays out whatever the coordinator wants to show, and moves the outline, the
/// tide line, and the pet together from one shape to the next.
/// </summary>
public sealed class IslandStage : Canvas
{
    private const string ShapeKey = "island.shape", EnterKey = "island.enter", LeaveKey = "island.leave", RiseKey = "island.rise";

    /// <summary>How much smaller and lower new content begins.</summary>
    private const double RiseScale = 0.04, RiseHeight = 5;

    private static readonly ViewSelector Compact = new() { View = "Compact" }, Panel = new() { View = "Panel" };

    private readonly IIslandCoordinator _island;
    private readonly IAnimationService _animations;
    private readonly IPetEngine _pet;
    private readonly IslandContent _source;
    private readonly ISettingsService _settings;
    private readonly Sketch _body = new();
    private readonly RectangleGeometry _clip = new();
    private readonly TideLine _tide;
    private readonly PetView _petView;
    private ContentControl _front, _back;
    private (IslandState State, string? ActivityId, Type? Type) _shown;
    private Size _measured;
    private IslandPosition _position;
    private IslandMetrics _metrics;
    private IslandGeometry _shape = IslandLayout.For(IslandState.Hidden, 0, 0, default);

    public IslandStage(
        IIslandCoordinator island, IAnimationService animations, IPetEngine pet, IslandContent source, ISettingsService settings, IThemeService theme)
    {
        (_island, _animations, _pet, _source, _settings) = (island, animations, pet, source, settings);
        (_tide, _petView) = (new TideLine(animations), new PetView(pet));
        (_front, _back) = (CreateLayer(), CreateLayer());
        var content = new Canvas { Clip = _clip, Children = { _back, _front } };
        foreach (var element in new UIElement[] { _body, content, _tide, _petView }) Children.Add(element);
        // Larger text comes from the zoom, which makes room for it as well.
        Resources = ThemeService.Sizes(textScale: 1);
        SetResourceReference(TextElement.FontSizeProperty, "Size.Body");
        theme.Changed += () => Draw(_shape);
    }

    /// <summary>Raised in every frame in which it moves.</summary>
    public event Action<IslandOutline>? OutlineChanged;

    /// <summary>What decides where the window goes.</summary>
    /// <param name="scale">Physical pixels per unit.</param>
    public IslandMetrics Measure(double scale)
    {
        var settings = _settings.Current;
        _petView.Resize(settings.Pet.Size, scale);
        return _metrics = new(settings.Appearance.Width, settings.Appearance.Height, _petView.Width, _petView.Height);
    }

    /// <summary>Adapts to a window that is new, that moved, or that is on another monitor.</summary>
    public void Place(IslandPosition position)
    {
        var isFirst = _position == default;
        (_position, _metrics) = (position, _metrics with { MaximumHeight = position.MaximumIslandHeight });
        LayoutTransform = new ScaleTransform(position.Zoom, position.Zoom);
        // The letters for small text are made for whole pixels, and look wrong at any other size.
        TextOptions.SetTextFormattingMode(this, position.Zoom > 1 ? TextFormattingMode.Ideal : TextFormattingMode.Display);
        if (isFirst)
        {
            _island.Changed += Show;
            _source.Changed += () => Show(_island.Snapshot);
        }
        Show(_island.Snapshot);
    }

    protected override void OnMouseEnter(MouseEventArgs e) => _island.PointerMoved(true);
    protected override void OnMouseLeave(MouseEventArgs e) => _island.PointerMoved(false);

    protected override void OnMouseMove(MouseEventArgs e)
    {
        if (_petView.ColumnAt(e.GetPosition(_petView)) is { } column) _pet.PointerMoved(column);
    }

    /// <summary>Only what no control has used arrives here.</summary>
    protected override void OnMouseLeftButtonUp(MouseButtonEventArgs e)
    {
        if (_petView.ColumnAt(e.GetPosition(_petView)) is not null) _pet.Click();
        else if (_shown.State != IslandState.Expanded) _island.Open();
    }

    private ContentControl CreateLayer()
    {
        var layer = new ContentControl { Focusable = false, Opacity = 0, RenderTransform = new MatrixTransform(), RenderTransformOrigin = new(0.5, 0.5) };
        layer.SizeChanged += (_, e) =>
        {
            if (layer == _front && e.NewSize != _measured) Move(MotionTokens.Morph);
        };
        return layer;
    }

    private void Show(IslandSnapshot snapshot)
    {
        var content = _source.For(snapshot);
        var isActivity = snapshot.Target is IslandState.TemporaryEvent or IslandState.PersistentActivity;
        var next = (State: snapshot.Target, isActivity ? snapshot.Activity?.Id : null, content?.GetType());
        var motion = next.State == IslandState.Expanded ? MotionTokens.Expand
            : _shown.State == IslandState.Expanded || !next.State.IsVisible() ? MotionTokens.Collapse
            : MotionTokens.Morph;

        if (next == _shown) _front.Content = content;
        else Replace(content, next.State == IslandState.Expanded ? Panel : Compact);
        _shown = next;
        _tide.Follow(snapshot.Activity?.Content);
        Move(motion);
    }

    /// <summary>Fades the old content out while the new one rises to its own place.</summary>
    private void Replace(object? content, ViewSelector view)
    {
        foreach (var key in new[] { EnterKey, LeaveKey, RiseKey }) _animations.Cancel(key);
        var (entering, leaving) = (_back, _front);
        (_front, _back) = (entering, leaving);
        (entering.IsHitTestVisible, leaving.IsHitTestVisible) = (true, false);
        entering.ContentTemplateSelector = view;
        entering.Content = content;
        _animations.Animate(EnterKey, 0, 1, MotionTokens.FadeIn, value => entering.Opacity = value);
        _animations.Animate(RiseKey, 1, 0, MotionTokens.Rise, distance => Lower((MatrixTransform)entering.RenderTransform, distance));
        _animations.Animate(LeaveKey, leaving.Opacity, 0, MotionTokens.FadeOut, value => leaving.Opacity = value, () => leaving.Content = null);
    }

    private static void Lower(MatrixTransform layer, double distance)
    {
        var scale = 1 - RiseScale * distance;
        layer.Matrix = new(scale, 0, 0, scale, 0, RiseHeight * distance);
    }

    /// <summary>Goes to the shape that fits what is shown now.</summary>
    private void Move(Motion motion)
    {
        var target = LayOut();
        var transition = _island.Snapshot.TransitionId;
        _animations.Animate(ShapeKey, _shape.ToArray(), target.ToArray(), motion, values => Draw(IslandGeometry.FromArray(values)), () =>
        {
            // It may have left a pointer that has not moved.
            if (IsMouseOver) Mouse.Synchronize();
            _island.CompleteTransition(transition);
        });
    }

    private IslandGeometry LayOut()
    {
        var state = _shown.State;
        var isExpanded = state == IslandState.Expanded;
        _front.Width = isExpanded ? IslandLayout.ExpandedWidth : double.NaN;
        _front.MaxWidth = isExpanded ? double.PositiveInfinity : IslandLayout.MaximumContentWidth(_metrics);
        _front.MaxHeight = _metrics.MaximumHeight;
        _front.Measure(new(double.PositiveInfinity, double.PositiveInfinity));
        _measured = _front.DesiredSize;

        var shape = IslandLayout.For(state, _measured.Width, _measured.Height, _metrics);
        SetLeft(_front, _position.LeftOf(shape.Width) + IslandLayout.ContentLeft(state, shape.Width, _measured.Width, _metrics));
        SetTop(_front, _position.TopOf(shape.Height) + (shape.Height - _measured.Height) / 2);
        _pet.SetStage(_petView.Scale.ToSpritePixels(shape.StageWidth), shape is { Opacity: > 0, StageWidth: > 0 });
        return shape;
    }

    private void Draw(IslandGeometry shape)
    {
        _shape = shape;
        var bounds = new Rect(_position.LeftOf(shape.Width), _position.TopOf(shape.Height), Math.Max(0, shape.Width), Math.Max(0, shape.Height));
        var outline = new IslandOutline(bounds, Math.Max(0, shape.Radius), shape.Opacity);
        Opacity = shape.Opacity;
        DrawBody(outline);
        (_clip.Rect, _clip.RadiusX, _clip.RadiusY) = (bounds, outline.RadiusX, outline.Radius);
        // The minimized island is only a line itself.
        _tide.Stretch(shape.Ground + TideLine.Thickness < shape.Height
            ? new(bounds.X + IslandLayout.EdgePadding, bounds.Y + shape.Ground, Math.Max(0, bounds.Width - 2 * IslandLayout.EdgePadding), TideLine.Thickness)
            : Rect.Empty);
        _petView.StandOn(new(bounds.X + shape.StageLeft, bounds.Y + shape.Ground));
        OutlineChanged?.Invoke(outline);
    }

    private void DrawBody(IslandOutline outline)
    {
        var line = 1 / _position.Scale;
        var inner = outline.Bounds;
        inner.Inflate(-Math.Min(line, inner.Width) / 2, -Math.Min(line, inner.Height) / 2);
        using var context = _body.Redraw();
        context.DrawRoundedRectangle(
            (Brush)FindResource("Brush.Island"), new Pen((Brush)FindResource("Brush.Line"), line), inner, outline.RadiusX, outline.Radius);
    }
}
