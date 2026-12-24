using System.Text.RegularExpressions;
using System.Windows;
using System.Windows.Automation.Peers;
using System.Windows.Automation.Provider;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Media;
using PetNotch.UI.Controls;
using TextBlock = System.Windows.Controls.TextBlock;

namespace PetNotch.Tests;

/// <summary>Reads and uses windows as people do: with their eyes, or with a screen reader.</summary>
internal static partial class Reading
{
    private static readonly HashSet<AutomationControlType> Interactive =
    [
        AutomationControlType.Button, AutomationControlType.CheckBox, AutomationControlType.ComboBox, AutomationControlType.Edit,
        AutomationControlType.List, AutomationControlType.ListItem, AutomationControlType.Slider, AutomationControlType.Tab, AutomationControlType.TabItem,
    ];

    public static IEnumerable<T> Find<T>(this DependencyObject root) where T : DependencyObject
    {
        for (var index = 0; index < VisualTreeHelper.GetChildrenCount(root); index++)
        {
            var child = VisualTreeHelper.GetChild(root, index);
            if (child is T found) yield return found;
            foreach (var deeper in child.Find<T>()) yield return deeper;
        }
    }

    /// <summary>The words on screen, without the icons.</summary>
    public static IReadOnlyList<TextBlock> Words(this DependencyObject root) =>
        [.. root.Find<TextBlock>().Where(text => text is not Icon && text.IsVisible && !string.IsNullOrWhiteSpace(text.Text))];

    public static IReadOnlyList<string> Texts(this DependencyObject root) => [.. root.Words().Select(text => text.Text)];

    public static Rect BoundsIn(this FrameworkElement element, Visual ancestor) =>
        element.TransformToAncestor(ancestor).TransformBounds(new(element.RenderSize));

    /// <summary>What a screen reader offers.</summary>
    public static IEnumerable<AutomationPeer> Peers(this UIElement root) =>
        Descend(UIElementAutomationPeer.CreatePeerForElement(root)).Where(peer => peer.IsControlElement() && !peer.IsOffscreen());

    /// <summary>
    /// Nobody should see the name of a class, or the key of a text that is missing. And everything that
    /// can be used needs a name that tells it apart, for those who only hear it.
    /// </summary>
    public static void AssertIsReadable(this UIElement root)
    {
        Assert.DoesNotContain(root.Texts(), LooksInternal);
        var usable = root.Peers().Select(peer => new Control(peer.GetAutomationControlType(), peer.GetName(), peer.GetHelpText(), GroupOf(peer)))
            .Where(control => Interactive.Contains(control.Type)).ToArray();
        Assert.DoesNotContain(usable, control => string.IsNullOrWhiteSpace(control.Name) || LooksInternal(control.Name));
        Assert.Equal(usable.Distinct(), usable);
    }

    /// <summary>
    /// A long text may end with an ellipsis, but none is cut because its place, or that of something
    /// around it, is too small. What can be scrolled to is not cut.
    /// </summary>
    public static void AssertIsWhole(this UIElement root) =>
        Assert.Empty(root.Find<TextBlock>().Where(text => text.IsVisible && Around(text).Any(place => Cuts(place, text))).Select(text => text.Text));

    /// <summary>Uses the control with some name, as a screen reader would.</summary>
    public static void Use(this UIElement root, string name)
    {
        var control = root.Peers().First(peer => peer.GetName() == name && peer is IInvokeProvider or IToggleProvider or ISelectionItemProvider);
        switch (control)
        {
            case IInvokeProvider button: button.Invoke(); break;
            case IToggleProvider toggle: toggle.Toggle(); break;
            case ISelectionItemProvider item: item.Select(); break;
        }
    }

    public static void Press(this UIElement element, Key key, RoutedEvent moment) => element.RaiseEvent(
        new KeyEventArgs(Keyboard.PrimaryDevice, PresentationSource.FromVisual(element)!, 0, key) { RoutedEvent = moment });

    private static bool LooksInternal(string text) => Internal().IsMatch(text);

    private static IEnumerable<FrameworkElement> Around(TextBlock text)
    {
        for (DependencyObject? place = text; place is FrameworkElement element and not ScrollContentPresenter; place = VisualTreeHelper.GetParent(place))
            yield return element;
    }

    private static bool Cuts(FrameworkElement place, TextBlock text) =>
        LayoutInformation.GetLayoutClip(place) is { } clip && !Rect.Inflate(clip.Bounds, 0.5, 0.5).Contains(text.BoundsIn(place));

    private static string? GroupOf(AutomationPeer peer)
    {
        for (var parent = peer.GetParent(); parent is not null; parent = parent.GetParent())
        {
            if (parent.GetAutomationControlType() == AutomationControlType.Group && parent.GetName() is { Length: > 0 } name) return name;
        }
        return null;
    }

    private static IEnumerable<AutomationPeer> Descend(AutomationPeer peer)
    {
        // Only a real screen reader keeps it up to date.
        peer.ResetChildrenCache();
        return (peer.GetChildren() ?? []).SelectMany(child => Descend(child).Prepend(child));
    }

    private sealed record Control(AutomationControlType Type, string Name, string Help, string? Group);

    /// <summary>Such as <c>Settings.Title</c>, or anything with a namespace.</summary>
    [GeneratedRegex(@"^[A-Z][A-Za-z]*(\.[A-Z][A-Za-z]*)+$|PetNotch\.\w")]
    private static partial Regex Internal();
}
