using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Interop;
using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.UI.Settings;

namespace PetNotch.UI.Tray;

/// <summary>What can be done without opening any window. The icon of the notification area and the island share it.</summary>
public sealed class TrayMenu(
    IApplicationCommands application, ModuleRegistry modules, FocusMode focus, ISettingsService settings,
    IDisplayService displays, IWindowManager windows, ILocalizationService text)
{
    public void Open()
    {
        var menu = Build();
        menu.Placement = PlacementMode.MousePoint;
        menu.IsOpen = true;
        // Without being active it would not notice a click anywhere else, and would stay open.
        if (PresentationSource.FromVisual(menu) is HwndSource source) windows.Activate(source.Handle);
        menu.Focus();
    }

    /// <summary>It is made each time, so there is nothing to keep up to date.</summary>
    public ContextMenu Build()
    {
        var current = settings.Current;
        var menu = new ContextMenu();
        object?[] items =
        [
            Switch("General.Island", current.General.IsIslandEnabled, application.ToggleIsland),
            Switch("Pets.Enabled", current.Pet.IsEnabled, () => settings.Update(s => s with { Pet = s.Pet with { IsEnabled = !s.Pet.IsEnabled } })),
            Switch("FocusMode", focus.Value, focus.Toggle),
            Switch("Tray.Pause", modules.IsPaused, () => modules.SetPaused(!modules.IsPaused)),
            displays.Current.Count > 1 ? Monitors(current.Appearance.MonitorId) : null,
            new Separator(),
            Command("Panel.Settings", () => application.OpenSettings()),
            new Separator(),
            Command("Tray.Restart", application.Restart),
            Command("Tray.Exit", application.Exit),
        ];
        foreach (var item in items) if (item is not null) menu.Items.Add(item);
        return menu;
    }

    private MenuItem Monitors(string? chosen)
    {
        var menu = new MenuItem { Header = text["Appearance.Monitor"] };
        foreach (var option in MonitorOptions.Read(displays, chosen, text))
            menu.Items.Add(Item(option.Name, () => MoveTo((string?)option.Value), Equals(option.Value, chosen)));
        return menu;
    }

    private void MoveTo(string? monitor) =>
        settings.Update(current => current with { Appearance = current.Appearance with { MonitorId = monitor } });

    private MenuItem Switch(string key, bool isOn, Action toggle) => Item(text[key], toggle, isOn);
    private MenuItem Command(string key, Action run) => Item(text[key], run);

    private static MenuItem Item(string header, Action run, bool? isChecked = null)
    {
        var item = new MenuItem { Header = header, IsCheckable = isChecked is not null, IsChecked = isChecked == true };
        item.Click += (_, _) => run();
        return item;
    }
}
