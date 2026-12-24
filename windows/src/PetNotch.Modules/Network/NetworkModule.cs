using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;

namespace PetNotch.Modules.Network;

public sealed class NetworkModule(INetworkService network, ILocalizationService text) : ModuleBase(new(
    ModuleIds.Network, IconKind.WiFi, new(1, 0), IslandPriority.Medium, TimeSpan.FromSeconds(3), PanelPage.Now, 30))
{
    public override object? Panel => network.Current is { } state ? new StatusPanel(IconFor(state), NameOf(state), Describe(state), ToneFor(state)) : null;
    public override Glance? Glance => network.Current is { } state ? new(IconFor(state), NameOf(state), ToneFor(state)) : null;

    protected override void OnStart() => WatchChanges(network, (previous, current) =>
    {
        // The first answer only tells how things already were.
        if (previous is not null && current is not null)
            Context.Show("state", new CompactPresentation(IconFor(current), NameOf(current), Describe(current), Tone: ToneFor(current)));
    });

    private static IconKind IconFor(NetworkState state) => state.Kind switch
    {
        NetworkKind.None => IconKind.Offline,
        NetworkKind.Ethernet => IconKind.Ethernet,
        NetworkKind.Cellular => IconKind.Cellular,
        NetworkKind.WiFi => IconKind.WiFi,
        _ => IconKind.Globe,
    };

    private static Tone ToneFor(NetworkState state) => state.HasInternet ? Tone.Neutral : Tone.Warning;

    private string NameOf(NetworkState state) =>
        state.Kind == NetworkKind.None ? text["Network.Offline"] : state.Name ?? text[$"Network.{state.Kind}"];

    private string Describe(NetworkState state) =>
        text[state.HasInternet ? "Network.Connected" : state.Kind == NetworkKind.None ? "Network.Disconnected" : "Network.NoInternet"];
}
