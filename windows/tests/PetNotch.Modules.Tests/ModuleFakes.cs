using PetNotch.Core.Island;
using PetNotch.Core.Modules;

namespace PetNotch.Tests;

/// <summary>Keeps what a module asked the island to show.</summary>
internal sealed class RecordingContext : IModuleContext
{
    public List<(string Key, object Content, IslandPriority? Priority)> Shown { get; } = [];
    public Dictionary<string, object> Pinned { get; } = [];
    public CompactPresentation Last => Assert.IsType<CompactPresentation>(Shown[^1].Content);

    public void Run(Action action) => action();
    public void Show(string key, object content, IslandPriority? priority = null) => Shown.Add((key, content, priority));
    public void Pin(string key, object content) => Pinned[key] = content;
    public void Remove(string key) => Pinned.Remove(key);
}

internal static class ModuleTesting
{
    /// <summary>Starts a module as the registry does.</summary>
    public static RecordingContext Run(this IIslandModule module)
    {
        var context = new RecordingContext();
        module.Initialize(context);
        module.Start();
        return context;
    }
}
