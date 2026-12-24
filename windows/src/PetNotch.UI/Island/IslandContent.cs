using PetNotch.Core.Island;
using PetNotch.Core.Modules;

namespace PetNotch.UI.Island;

/// <summary>What the island shows while the pointer rests on it: the same as before, and a few facts under it.</summary>
public sealed record PreviewModel(object? Main, IReadOnlyList<Glance> Glances);

/// <summary>Chooses what to show in each state.</summary>
public sealed class IslandContent
{
    private readonly ModuleRegistry _modules;
    private readonly PanelViewModel _panel;

    public IslandContent(ModuleRegistry modules, PanelViewModel panel)
    {
        (_modules, _panel) = (modules, panel);
        modules.Changed += () => Changed?.Invoke();
        foreach (var module in modules.Modules) module.Changed += () => Changed?.Invoke();
    }

    /// <summary>Some module has something different to say.</summary>
    public event Action? Changed;

    public object? For(IslandSnapshot snapshot)
    {
        _panel.SetVisible(snapshot.Target == IslandState.Expanded);
        return snapshot.Target switch
        {
            IslandState.Expanded => _panel,
            IslandState.HoverPreview => new PreviewModel(snapshot.Activity?.Content ?? Ambient, GlancesBeside(snapshot.Activity)),
            IslandState.TemporaryEvent or IslandState.PersistentActivity => snapshot.Activity!.Content,
            IslandState.Compact => Ambient,
            _ => null,
        };
    }

    /// <summary>A module that is already the main thing has nothing to add.</summary>
    private Glance[] GlancesBeside(IslandEvent? activity) =>
        [.. _modules.Running.Where(module => module.Descriptor.Id != activity?.ModuleId).Select(module => module.Glance).OfType<Glance>()];

    private object? Ambient => _modules.Running.Select(module => module.Ambient).FirstOrDefault(ambient => ambient is not null);
}
