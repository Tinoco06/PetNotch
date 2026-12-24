using System.Windows;
using System.Windows.Media;
using PetNotch.Core.Settings;
using PetNotch.Pets;
using PetNotch.Pets.Behavior;
using PetNotch.UI.Controls;

namespace PetNotch.UI.Island;

/// <summary>Draws the pet standing on the tide line. What is under the line cannot be seen.</summary>
public sealed class PetView : FrameworkElement
{
    private readonly IPetEngine _pet;
    private readonly TranslateTransform _position = new();
    private readonly Dictionary<(string File, int Index), ImageSource> _frames = [];
    private Point _ground;

    public PetView(IPetEngine pet)
    {
        _pet = pet;
        RenderTransform = _position;
        RenderOptions.SetBitmapScalingMode(this, BitmapScalingMode.NearestNeighbor);
        pet.PackChanged += _frames.Clear;
        pet.FrameChanged += () =>
        {
            Move();
            InvalidateVisual();
        };
    }

    public PetScale Scale { get; private set; } = new(1, 1);

    /// <summary>Adapts the size to the monitor and the preference of the user.</summary>
    public void Resize(PetSize size, double displayScale)
    {
        if (_pet.Pack?.Manifest is not { } pet)
        {
            (Width, Height) = (0, 0);
            return;
        }
        Scale = PetScale.For(size, pet.Height, displayScale);
        (Width, Height) = (Scale.ToUnits(pet.Width), Scale.ToUnits(pet.Height));
        InvalidateVisual();
    }

    /// <param name="ground">Where the stage begins, at the height of the tide line.</param>
    public void StandOn(Point ground)
    {
        _ground = ground;
        Move();
    }

    /// <summary>Column of the stage under the pointer, or null when it is not over the pet.</summary>
    public int? ColumnAt(Point point) =>
        _pet.Frame.Behavior != PetBehavior.Hidden && new Rect(RenderSize).Contains(point) ? _pet.Frame.X + Scale.ToSpritePixels(point.X) : null;

    protected override void OnRender(DrawingContext drawingContext)
    {
        var frame = _pet.Frame;
        if (_pet.Pack is null || frame.Behavior == PetBehavior.Hidden) return;
        drawingContext.PushClip(new RectangleGeometry(new(RenderSize)));
        if (frame.FacesLeft) drawingContext.PushTransform(new ScaleTransform(-1, 1, Width / 2, 0));
        drawingContext.DrawImage(ImageOf(frame), new(0, Scale.ToUnits(frame.Sink), Width, Height));
    }

    private void Move()
    {
        _position.X = Snap(_ground.X) + Scale.ToUnits(_pet.Frame.X);
        _position.Y = Snap(_ground.Y) - Height;
    }

    /// <summary>Between two physical pixels it would look blurred.</summary>
    private double Snap(double value) => Math.Round(value * Scale.DisplayScale) / Scale.DisplayScale;

    private ImageSource ImageOf(PetFrame frame) => _frames.TryGetValue((frame.File, frame.Index), out var known)
        ? known
        : _frames[(frame.File, frame.Index)] = SpriteSheet.Cut(_pet.Pack!, frame.File, frame.Index);
}
