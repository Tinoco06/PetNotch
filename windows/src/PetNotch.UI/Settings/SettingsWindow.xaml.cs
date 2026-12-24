using System.ComponentModel;
using System.Windows;
using System.Windows.Input;
using System.Windows.Interop;
using PetNotch.Core.Platform;
using PetNotch.UI.Theming;

namespace PetNotch.UI.Settings;

/// <summary>It exists only while it is open, so that it costs nothing the rest of the time.</summary>
public sealed partial class SettingsWindow : Window
{
    private readonly SettingsViewModel _model;
    private readonly IWindowManager _windows;
    private readonly IThemeService _theme;

    public SettingsWindow(SettingsViewModel model, IWindowManager windows, IThemeService theme)
    {
        (_model, _windows, _theme) = (model, windows, theme);
        DataContext = model;
        InitializeComponent();
        PaintTitleBar();
        theme.Changed += PaintTitleBar;
        model.PropertyChanged += OnModelChanged;
        Loaded += (_, _) => Navigation.MoveFocus(new(FocusNavigationDirection.First));
    }

    /// <summary>Brings it to the front, on some page if one is given.</summary>
    public void Open(string? pageId)
    {
        if (pageId is not null) _model.Open(pageId);
        if (WindowState == WindowState.Minimized) WindowState = WindowState.Normal;
        Show();
        _windows.Activate(new WindowInteropHelper(this).Handle);
    }

    protected override void OnStateChanged(EventArgs e)
    {
        base.OnStateChanged(e);
        _model.IsVisible = WindowState != WindowState.Minimized;
    }

    protected override void OnClosed(EventArgs e)
    {
        base.OnClosed(e);
        _theme.Changed -= PaintTitleBar;
        _model.PropertyChanged -= OnModelChanged;
        _model.Dispose();
    }

    private void OnModelChanged(object? sender, PropertyChangedEventArgs e)
    {
        if (e.PropertyName == nameof(SettingsViewModel.Selected)) Scroller.ScrollToTop();
    }

    private void PaintTitleBar()
    {
        var palette = _theme.Palette;
        _windows.SetTitleBar(new WindowInteropHelper(this).EnsureHandle(), palette.IsDark, palette.NeedsOutlines ? null : palette.Surface);
    }
}
