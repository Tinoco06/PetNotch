using System.Windows;
using System.Windows.Automation;
using System.Windows.Automation.Peers;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;

namespace PetNotch.UI.Controls;

/// <summary>For what only arranges or decorates. Screen readers go straight to what is inside, unless it has a name: then it is a group.</summary>
internal sealed class LayoutPeer(FrameworkElement owner) : FrameworkElementAutomationPeer(owner)
{
    private bool IsGroup => AutomationProperties.GetName(Owner).Length > 0;

    protected override AutomationControlType GetAutomationControlTypeCore() => AutomationControlType.Group;
    protected override bool IsControlElementCore() => IsGroup;
    protected override bool IsContentElementCore() => IsGroup;
}

/// <summary>Places one view for each item, without being a list that the keyboard could enter.</summary>
public sealed class Repeater : ItemsControl
{
    static Repeater() => FocusableProperty.OverrideMetadata(typeof(Repeater), new FrameworkPropertyMetadata(false));

    protected override AutomationPeer OnCreateAutomationPeer() => new LayoutPeer(this);
}

/// <summary>The part of a track on one side of the thumb. It is for the mouse; the slider itself offers the rest.</summary>
public sealed class TrackButton : RepeatButton
{
    static TrackButton() => FocusableProperty.OverrideMetadata(typeof(TrackButton), new FrameworkPropertyMetadata(false));

    protected override AutomationPeer OnCreateAutomationPeer() => new LayoutPeer(this);
}
