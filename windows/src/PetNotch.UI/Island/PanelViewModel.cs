using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using PetNotch.Core.Island;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;

namespace PetNotch.UI.Island;

public sealed record PanelTab(PanelPage Page, IconKind Icon)
{
    /// <summary>Name of the page, as a key of the texts.</summary>
    public string TitleKey => $"Panel.{Page}";
}

/// <summary>The place of a module on the panel. It stays the same while its content changes, and so do the controls in use.</summary>
public sealed partial class PanelCard(IIslandModule module) : ObservableObject
{
    public IIslandModule Module { get; } = module;

    [ObservableProperty]
    public partial object? Content { get; set; }
}

/// <summary>The expanded island. It only knows that modules offer cards, not what they are.</summary>
public sealed partial class PanelViewModel : ObservableObject
{
    private readonly ModuleRegistry _registry;
    private readonly IIslandCoordinator _island;
    private readonly IApplicationCommands _application;
    private readonly PanelCard[] _cards;
    private bool _isVisible;

    public PanelViewModel(ModuleRegistry registry, IIslandCoordinator island, IApplicationCommands application)
    {
        (_registry, _island, _application) = (registry, island, application);
        _cards = [.. registry.Modules.Select(module => new PanelCard(module))];
        foreach (var card in _cards) card.Module.Changed += Refresh;
        registry.Changed += () =>
        {
            Refresh();
            TellModules();
        };
        SelectedTab = Tabs[0];
    }

    public IReadOnlyList<PanelTab> Tabs { get; } =
    [
        new(PanelPage.Now, IconKind.Home), new(PanelPage.Focus, IconKind.Focus),
        new(PanelPage.Calendar, IconKind.Calendar), new(PanelPage.System, IconKind.Performance),
    ];

    [ObservableProperty]
    public partial PanelTab SelectedTab { get; set; }

    /// <summary>Cards from top to bottom. The small ones that go together share a row.</summary>
    [ObservableProperty]
    public partial IReadOnlyList<EquatableList<PanelCard>> Rows { get; private set; } = [];

    /// <summary>The clock at the top.</summary>
    [ObservableProperty]
    public partial object? Ambient { get; private set; }

    public bool IsEmpty => Rows.Count == 0;

    /// <summary>Modules that measure something only do it while their card can be seen.</summary>
    public void SetVisible(bool isVisible)
    {
        if (isVisible == _isVisible) return;
        _isVisible = isVisible;
        Refresh();
        TellModules();
    }

    partial void OnSelectedTabChanged(PanelTab value)
    {
        Refresh();
        TellModules();
    }

    private void TellModules()
    {
        foreach (var card in _cards) card.Module.SetPanelVisible(_isVisible && card.Module.Descriptor.Page == SelectedTab.Page);
    }

    private void Refresh()
    {
        if (!_isVisible) return;
        var running = _registry.Running.ToHashSet();
        foreach (var card in _cards) card.Content = running.Contains(card.Module) ? card.Module.Panel : null;
        Ambient = running.Select(module => module.Ambient).FirstOrDefault(ambient => ambient is not null);

        var rows = Arrange(_cards.Where(card => card.Content is not null && card.Module.Descriptor.Page == SelectedTab.Page)).ToArray();
        if (rows.SequenceEqual(Rows)) return;
        Rows = rows;
        OnPropertyChanged(nameof(IsEmpty));
    }

    private static IEnumerable<EquatableList<PanelCard>> Arrange(IEnumerable<PanelCard> cards)
    {
        var small = new List<PanelCard>();
        foreach (var card in cards)
        {
            if (card.Content is StatusPanel)
            {
                small.Add(card);
                continue;
            }
            if (small.Count > 0) yield return small.ToEquatableList();
            small.Clear();
            yield return [card];
        }
        if (small.Count > 0) yield return small.ToEquatableList();
    }

    [RelayCommand]
    private void OpenSettings()
    {
        _island.Close();
        _application.OpenSettings();
    }

    [RelayCommand]
    private void Minimize() => _island.SetMinimized(true);
}
