using CommunityToolkit.Mvvm.ComponentModel;
using PetNotch.Core.Localization;

namespace PetNotch.UI.Settings;

/// <summary>The pages of the settings window, and which one is open.</summary>
public sealed partial class SettingsViewModel : ObservableObject, IDisposable
{
    private readonly ILocalizationService _text;
    private readonly Func<IEnumerable<SettingsPage>> _createPages;
    private IDisposable? _visit;

    public SettingsViewModel(ILocalizationService text, Func<IEnumerable<SettingsPage>> createPages)
    {
        (_text, _createPages) = (text, createPages);
        text.Changed += Rebuild;
        Rebuild();
    }

    [ObservableProperty]
    public partial IReadOnlyList<SettingsPage> Pages { get; private set; } = [];

    [ObservableProperty]
    public partial SettingsPage? Selected { get; set; }

    /// <summary>What the page shows is followed only while someone can see it.</summary>
    public bool IsVisible
    {
        get;
        set
        {
            field = value;
            Visit();
        }
    } = true;

    public void Open(string pageId) => Selected = Pages.FirstOrDefault(page => page.Id == pageId) ?? Selected;

    public void Dispose()
    {
        _text.Changed -= Rebuild;
        Selected = null;
        // Pages do not announce changes, so WPF watches them in a way that would keep them for a while after the window is closed.
        Pages = [];
    }

    partial void OnSelectedChanged(SettingsPage? value) => Visit();

    private void Visit()
    {
        _visit?.Dispose();
        _visit = IsVisible ? Selected?.Show() : null;
    }

    /// <summary>Rows take their texts when they are created, so another language means other rows.</summary>
    private void Rebuild()
    {
        var open = Selected?.Id;
        Pages = [.. _createPages()];
        Selected = Pages.FirstOrDefault(page => page.Id == open) ?? Pages[0];
    }
}
