using System.Windows;
using System.Windows.Controls;

namespace PetNotch.UI.Controls;

/// <summary>
/// Finds how to draw a presentation model by convention: the template of a <c>MediaPanel</c> in the
/// compact island is the resource <c>MediaPanel.Compact</c>. Base classes also count.
/// </summary>
public sealed class ViewSelector : DataTemplateSelector
{
    public string View { get; set; } = "";

    /// <summary>Used by models without a template of their own for the view.</summary>
    public string? Fallback { get; set; }

    public override DataTemplate? SelectTemplate(object? item, DependencyObject container) =>
        item is null ? null : Find(item, View, container) ?? (Fallback is null ? null : Find(item, Fallback, container));

    private static DataTemplate? Find(object item, string view, DependencyObject container)
    {
        for (var type = item.GetType(); type is not null; type = type.BaseType)
        {
            if ((container as FrameworkElement)?.TryFindResource($"{type.Name}.{view}") is DataTemplate template) return template;
        }
        return null;
    }
}
