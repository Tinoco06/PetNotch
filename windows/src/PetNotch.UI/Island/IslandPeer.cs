using System.Windows.Automation;
using System.Windows.Automation.Peers;
using System.Windows.Automation.Provider;
using PetNotch.Core.Island;

namespace PetNotch.UI.Island;

/// <summary>The island as screen readers see it: something that opens and closes.</summary>
internal sealed class IslandPeer(IslandWindow window, IIslandCoordinator island) : WindowAutomationPeer(window), IExpandCollapseProvider
{
    public ExpandCollapseState ExpandCollapseState => StateOf(island.Snapshot.Target);

    public void Expand()
    {
        if (island.Snapshot.Target != IslandState.Expanded) window.OpenWithKeyboard();
    }

    public void Collapse() => island.Close();

    public override object GetPattern(PatternInterface patternInterface) =>
        patternInterface == PatternInterface.ExpandCollapse ? this : base.GetPattern(patternInterface);

    public void Report(IslandSnapshot snapshot) => RaisePropertyChangedEvent(
        ExpandCollapsePatternIdentifiers.ExpandCollapseStateProperty, StateOf(snapshot.Previous), StateOf(snapshot.Target));

    private static ExpandCollapseState StateOf(IslandState state) =>
        state == IslandState.Expanded ? ExpandCollapseState.Expanded : ExpandCollapseState.Collapsed;
}
