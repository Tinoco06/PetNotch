using PetNotch.Core.Island;

namespace PetNotch.Core.Modules;

/// <summary>Page of the expanded panel where a module puts its card.</summary>
public enum PanelPage { Now, Focus, Calendar, System }

/// <param name="Id">Never changes: settings are stored under it. Texts are looked up as <c>Module.{Id}</c>.</param>
/// <param name="DisplayTime">How long its temporary events stay on screen by default.</param>
/// <param name="Order">Position among the cards of the same page.</param>
/// <param name="ShowsEvents">Whether it makes sense to choose their priority and duration.</param>
public sealed record ModuleDescriptor(
    string Id, IconKind Icon, Version Version, IslandPriority Priority, TimeSpan DisplayTime,
    PanelPage Page, int Order, bool IsEnabledByDefault = true, bool ShowsEvents = true)
{
    public string NameKey => $"Module.{Id}";
    public string DescriptionKey => $"Module.{Id}.Description";
}

/// <summary>
/// A feature of the island. All members are called on the UI thread, in this order: initialize once;
/// then start, any number of suspend and resume pairs, and stop, as many times as the user likes;
/// and finally dispose. One that throws is turned off right away.
/// </summary>
public interface IIslandModule : IDisposable
{
    ModuleDescriptor Descriptor { get; }

    /// <summary>What the module offers below is different now.</summary>
    event Action? Changed;

    /// <summary>A fact for the hover preview, or null when there is nothing to say.</summary>
    Glance? Glance { get; }

    /// <summary>What the island shows at rest, if the module offers something for it.</summary>
    object? Ambient { get; }

    /// <summary>Model of its card in the expanded panel, or null when it has none.</summary>
    object? Panel { get; }

    void Initialize(IModuleContext context);
    void Start();
    void Suspend();
    void Resume();

    /// <summary>Drops every subscription and system resource.</summary>
    void Stop();

    /// <summary>Tells whether its card is on screen, for modules that measure only while being watched.</summary>
    void SetPanelVisible(bool isVisible);
}

/// <summary>All that a module can do outside itself. Except for <see cref="Run"/>, safe from any thread.</summary>
public interface IModuleContext
{
    /// <summary>
    /// Does what a timer or Windows asked the module for. If it throws, only this module is turned off.
    /// After that, and while the module is stopped, it does nothing.
    /// </summary>
    void Run(Action action);

    /// <summary>Shows something for a while, with the priority and duration the user chose.</summary>
    /// <param name="priority">Raises the priority for something exceptional; it never lowers it.</param>
    void Show(string key, object content, IslandPriority? priority = null);

    /// <summary>Shows something until it is removed.</summary>
    void Pin(string key, object content);

    void Remove(string key);
}
