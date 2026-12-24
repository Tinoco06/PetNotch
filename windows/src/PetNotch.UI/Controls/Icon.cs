using System.Windows;
using System.Windows.Automation.Peers;
using System.Windows.Controls;
using PetNotch.Core.Modules;
using PetNotch.UI.Theming;

namespace PetNotch.UI.Controls;

/// <summary>One of the icons that come with Windows. Screen readers skip it: something next to it says what it means.</summary>
public sealed class Icon : TextBlock
{
    public static readonly DependencyProperty KindProperty = DependencyProperty.Register(
        nameof(Kind), typeof(IconKind), typeof(Icon),
        new(IconKind.None, (target, e) => ((Icon)target).Text = IconGlyphs.For((IconKind)e.NewValue)));

    public static readonly DependencyProperty ToneProperty = DependencyProperty.Register(
        nameof(Tone), typeof(Tone?), typeof(Icon),
        new((target, e) => ((Icon)target).SetResourceReference(ForegroundProperty, ToneResources.For(((Tone?)e.NewValue).GetValueOrDefault()))));

    public IconKind Kind
    {
        get => (IconKind)GetValue(KindProperty);
        set => SetValue(KindProperty, value);
    }

    /// <summary>Without it, the icon has the color of the text around it.</summary>
    public Tone? Tone
    {
        get => (Tone?)GetValue(ToneProperty);
        set => SetValue(ToneProperty, value);
    }

    protected override AutomationPeer? OnCreateAutomationPeer() => null;
}
