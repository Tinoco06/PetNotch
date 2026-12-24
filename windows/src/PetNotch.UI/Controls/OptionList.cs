using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;

namespace PetNotch.UI.Controls;

/// <summary>
/// A list to choose one option from. The standard one ignores clicks when its window cannot take the
/// focus, which is how the island works.
/// </summary>
public sealed class OptionList : ListBox
{
    protected override DependencyObject GetContainerForItemOverride() => new Option();

    private sealed class Option : ListBoxItem
    {
        protected override void OnMouseLeftButtonDown(MouseButtonEventArgs e)
        {
            base.OnMouseLeftButtonDown(e);
            SetCurrentValue(IsSelectedProperty, true);
        }
    }
}
