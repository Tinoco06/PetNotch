using System.Runtime.InteropServices;
using Microsoft.Extensions.Logging;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using Windows.Win32;
using Windows.Win32.Foundation;
using Windows.Win32.Media.Audio;
using Windows.Win32.Media.Audio.Endpoints;
using Windows.Win32.System.Com;

namespace PetNotch.Platform.Windows.Audio;

/// <summary>Follows the default output, whichever it is, through the callbacks of Core Audio.</summary>
public sealed partial class AudioService(IUiDispatcher ui, ILogger<AudioService> logger) : StateSource<AudioState?>(ui, null), IAudioService
{
    private IMMDeviceEnumerator? _devices;
    private Output? _output;
    private Listener? _listener;

    public void SetLevel(double level) => Use(volume => volume.SetMasterVolumeLevelScalar((float)Math.Clamp(level, 0, 1), Guid.Empty));
    public void SetMuted(bool muted) => Use(volume => volume.SetMute(muted, Guid.Empty));

    protected override AudioState? Start()
    {
        _devices = (IMMDeviceEnumerator)new MMDeviceEnumerator();
        _listener = new Listener(() => Ui.Post(Read), () => Ui.Post(Reattach));
        _devices.RegisterEndpointNotificationCallback(_listener);
        Attach();
        return Capture();
    }

    protected override void Stop()
    {
        Detach();
        _devices!.UnregisterEndpointNotificationCallback(_listener!);
        Marshal.ReleaseComObject(_devices);
        (_devices, _listener) = (null, null);
    }

    private void Read()
    {
        if (!IsActive) return;
        _listener!.AcceptMore();
        Publish(Capture());
    }

    private void Reattach()
    {
        if (!IsActive) return;
        Detach();
        Attach();
        Publish(Capture());
    }

    private void Attach()
    {
        try
        {
            _devices!.GetDefaultAudioEndpoint(EDataFlow.eRender, ERole.eMultimedia, out var device);
            device.Activate(typeof(IAudioEndpointVolume).GUID, CLSCTX.CLSCTX_ALL, null, out var volume);
            _output = new(ReadId(device), ReadName(device), (IAudioEndpointVolume)volume);
            _output.Volume.RegisterControlChangeNotify(_listener!);
        }
        catch (Exception error) when (error is COMException or IOException or InvalidCastException)
        {
            // There is no output now. The listener hears about the next one.
            LogNoOutput(logger, error.HResult);
            Detach();
        }
    }

    private void Detach()
    {
        if (_output is not { } output) return;
        _output = null;
        try
        {
            output.Volume.UnregisterControlChangeNotify(_listener!);
        }
        catch (COMException error)
        {
            LogNoOutput(logger, error.HResult);
        }
        Marshal.ReleaseComObject(output.Volume);
    }

    private AudioState? Capture()
    {
        AudioState? state = null;
        Use(volume =>
        {
            volume.GetMasterVolumeLevelScalar(out var level);
            volume.GetMute(out var isMuted);
            state = new(_output!.Id, _output.Name, Math.Round(level, 2), isMuted);
        });
        return state;
    }

    private void Use(Action<IAudioEndpointVolume> action)
    {
        if (_output is null) return;
        try
        {
            action(_output.Volume);
        }
        catch (COMException error)
        {
            // Unplugged a moment ago: Windows is about to announce the new default output.
            LogNoOutput(logger, error.HResult);
        }
    }

    private static unsafe string ReadId(IMMDevice device)
    {
        device.GetId(out var id);
        var text = id.ToString();
        Marshal.FreeCoTaskMem((nint)id.Value);
        return text;
    }

    private static unsafe string ReadName(IMMDevice device)
    {
        device.OpenPropertyStore(STGM.STGM_READ, out var properties);
        var key = PInvoke.PKEY_Device_FriendlyName;
        properties.GetValue(&key, out var value);
        var name = value.Anonymous.Anonymous.Anonymous.pwszVal.ToString();
        PInvoke.PropVariantClear(ref value);
        return name;
    }

    [LoggerMessage(LogLevel.Information, "The audio output is not available (0x{Code:X8})")]
    private static partial void LogNoOutput(ILogger logger, int code);

    private sealed record Output(string Id, string Name, IAudioEndpointVolume Volume);

    /// <summary>Called by Windows from its own threads, where the only thing allowed is to take note.</summary>
    [ComVisible(true)]
    private sealed class Listener(Action volumeChanged, Action deviceChanged) : IAudioEndpointVolumeCallback, IMMNotificationClient
    {
        private int _isPending;

        /// <summary>Holding a volume key sends more changes than can be shown, so only one waits at a time.</summary>
        public unsafe void OnNotify(AUDIO_VOLUME_NOTIFICATION_DATA* change)
        {
            if (Interlocked.Exchange(ref _isPending, 1) == 0) volumeChanged();
        }

        public void AcceptMore() => Volatile.Write(ref _isPending, 0);

        public void OnDefaultDeviceChanged(EDataFlow flow, ERole role, PCWSTR id)
        {
            if (flow == EDataFlow.eRender && role == ERole.eMultimedia) deviceChanged();
        }

        public void OnDeviceStateChanged(PCWSTR id, DEVICE_STATE state) { }
        public void OnDeviceAdded(PCWSTR id) { }
        public void OnDeviceRemoved(PCWSTR id) { }
        public void OnPropertyValueChanged(PCWSTR id, PROPERTYKEY key) { }
    }
}
