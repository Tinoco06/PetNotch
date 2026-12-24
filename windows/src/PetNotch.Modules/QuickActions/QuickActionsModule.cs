using CommunityToolkit.Mvvm.Input;
using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;

namespace PetNotch.Modules.QuickActions;

/// <param name="Label">The name, or the part of it that fits under the icon.</param>
public sealed record QuickActionItem(IconKind Icon, string Name, string Label, IRelayCommand Command);

public sealed record QuickActionsPanel(IReadOnlyList<QuickActionItem> Items);

/// <summary>Opens Windows tools and the programs the user picked in settings. It never runs command lines.</summary>
public sealed class QuickActionsModule(ILauncher launcher, IApplicationCommands application, ISettingsService settings, ILocalizationService text)
    : ModuleBase(new(ModuleIds.QuickActions, IconKind.Application, new(1, 0), IslandPriority.Low, TimeSpan.FromSeconds(3), PanelPage.System, 10, ShowsEvents: false))
{
    private QuickActionsPanel? _panel;

    public override object? Panel => _panel;

    protected override void OnStart()
    {
        Watch(settings, _ => Build());
        Listen(handler => text.Changed += handler, handler => text.Changed -= handler, Build);
    }

    private void Build() => _panel = new(
    [
        new(IconKind.Settings, text["QuickActions.WindowsSettings"], text["QuickActions.WindowsSettings.Label"], new RelayCommand(launcher.OpenWindowsSettings)),
        new(IconKind.TaskManager, text["QuickActions.TaskManager"], text["QuickActions.TaskManager.Label"], new RelayCommand(launcher.OpenTaskManager)),
        new(IconKind.Folder, text["QuickActions.FileExplorer"], text["QuickActions.FileExplorer.Label"], new RelayCommand(launcher.OpenFileExplorer)),
        new(IconKind.Hide, text["QuickActions.HideIsland"], text["QuickActions.HideIsland"], new RelayCommand(application.ToggleIsland)),
        .. settings.Current.QuickActions.Select(action => new QuickActionItem(IconKind.Application, action.Name, action.Name, new RelayCommand(() => Open(action)))),
    ]);

    private void Open(QuickAction action)
    {
        if (!launcher.OpenApplication(action.Path))
            Context.Show("missing", new CompactPresentation(IconKind.Warning, action.Name, text["QuickActions.Missing"], Tone: Tone.Warning));
    }
}
