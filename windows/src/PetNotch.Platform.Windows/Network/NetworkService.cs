using Microsoft.Extensions.Logging;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using PetNotch.Platform.Windows.Interop;
using Windows.Networking.Connectivity;

namespace PetNotch.Platform.Windows.Network;

/// <summary>Asks Windows about the connection when it changes. It never sends anything to the network.</summary>
public sealed partial class NetworkService(IUiDispatcher ui, ILogger<NetworkService> logger)
    : StateSource<NetworkState?>(ui, null), INetworkService
{
    private const uint EthernetInterface = 6, WirelessInterface = 71;
    private static readonly TimeSpan Settle = TimeSpan.FromMilliseconds(500);

    private RefreshLoop? _refresh;

    protected override NetworkState? Start()
    {
        _refresh = new RefreshLoop(_ =>
        {
            Publish(Read());
            return Task.CompletedTask;
        }, Settle, error => LogFailure(logger, error));
        NetworkInformation.NetworkStatusChanged += OnChanged;
        _refresh.Request();
        return null;
    }

    protected override void Stop()
    {
        NetworkInformation.NetworkStatusChanged -= OnChanged;
        _refresh?.Dispose();
    }

    private void OnChanged(object? sender) => _refresh?.Request();

    private static NetworkState Read()
    {
        var profile = NetworkInformation.GetInternetConnectionProfile()
            ?? NetworkInformation.GetConnectionProfiles().FirstOrDefault(candidate => candidate.GetNetworkConnectivityLevel() != NetworkConnectivityLevel.None);
        if (profile is null) return NetworkState.Offline;
        var hasInternet = profile.GetNetworkConnectivityLevel() == NetworkConnectivityLevel.InternetAccess;
        return new(KindOf(profile), string.IsNullOrWhiteSpace(profile.ProfileName) ? null : profile.ProfileName, hasInternet);
    }

    private static NetworkKind KindOf(ConnectionProfile profile) => profile switch
    {
        { IsWlanConnectionProfile: true } => NetworkKind.WiFi,
        { IsWwanConnectionProfile: true } => NetworkKind.Cellular,
        _ => profile.NetworkAdapter?.IanaInterfaceType switch
        {
            EthernetInterface => NetworkKind.Ethernet,
            WirelessInterface => NetworkKind.WiFi,
            _ => NetworkKind.Other,
        },
    };

    [LoggerMessage(LogLevel.Warning, "The state of the network could not be read")]
    private static partial void LogFailure(ILogger logger, Exception error);
}
