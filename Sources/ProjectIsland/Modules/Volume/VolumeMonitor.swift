import AudioToolbox
import CoreAudio

struct VolumeReading: Equatable {
    /// De 0 a 1.
    var level: Double
    var isMuted: Bool
}

/// Volumen de la salida de audio en uso.
///
/// CoreAudio avisa de cada cambio, así que no hay sondeo. Algunas salidas, como HDMI, no tienen
/// volumen: entonces `reading` es `nil`.
final class VolumeMonitor {
    enum Change {
        /// Cambió el volumen o el silencio.
        case level
        /// Se está usando otra salida. No es un cambio de volumen del usuario.
        case device
    }

    private(set) var reading: VolumeReading?
    private(set) var deviceName = ""

    private let onChange: (Change) -> Void
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var isListening = false

    // CoreAudio necesita el mismo bloque para registrarlo y para retirarlo.
    private lazy var deviceListener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
        // El registro pide la cola principal.
        MainActor.assumeIsolated { self?.outputChanged() }
    }
    private lazy var levelListener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
        MainActor.assumeIsolated { self?.levelChanged() }
    }

    init(onChange: @escaping (Change) -> Void) {
        self.onChange = onChange
    }

    func start() throws {
        var address = AudioObjectPropertyAddress.defaultOutput
        let status = AudioObjectAddPropertyListenerBlock(.system, &address, .main, deviceListener)
        guard status == noErr else {
            throw ModuleError(String(localized: "macOS doesn’t allow following the audio output (code \(status))."))
        }
        isListening = true
        attach()
    }

    func stop() {
        detach()
        guard isListening else { return }
        var address = AudioObjectPropertyAddress.defaultOutput
        AudioObjectRemovePropertyListenerBlock(.system, &address, .main, deviceListener)
        isListening = false
    }

    // MARK: Cambios pedidos por el usuario

    func setLevel(_ level: Double) {
        let level = Float32(min(max(level, 0), 1))
        write(level, to: .volume)
        if level > 0, reading?.isMuted == true { setMuted(false) }
    }

    func setMuted(_ muted: Bool) {
        write(UInt32(muted ? 1 : 0), to: .mute)
    }

    // MARK: Avisos

    private func outputChanged() {
        detach()
        attach()
        onChange(.device)
    }

    private func levelChanged() {
        // Un mismo cambio puede llegar repetido.
        let new = read()
        guard new != reading else { return }
        reading = new
        onChange(.level)
    }

    private func attach() {
        device = AudioObjectID.system.value(of: .defaultOutput, default: AudioObjectID(kAudioObjectUnknown))
        for var address in [AudioObjectPropertyAddress.volume, .mute] where device.has(address) {
            AudioObjectAddPropertyListenerBlock(device, &address, .main, levelListener)
        }
        deviceName = device.name
        reading = read()
    }

    private func detach() {
        for var address in [AudioObjectPropertyAddress.volume, .mute] where device.has(address) {
            AudioObjectRemovePropertyListenerBlock(device, &address, .main, levelListener)
        }
        device = AudioObjectID(kAudioObjectUnknown)
        reading = nil
    }

    private func read() -> VolumeReading? {
        guard device.has(.volume) else { return nil }
        return VolumeReading(
            level: Double(device.value(of: .volume, default: Float32(0))),
            isMuted: device.value(of: .mute, default: UInt32(0)) != 0
        )
    }

    private func write<Value: BitwiseCopyable>(_ value: Value, to address: AudioObjectPropertyAddress) {
        var address = address, value = value
        var settable = DarwinBoolean(false)
        guard device.has(address),
              AudioObjectIsPropertySettable(device, &address, &settable) == noErr, settable.boolValue
        else { return }
        AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<Value>.size), &value)
    }
}

private extension AudioObjectPropertyAddress {
    static let defaultOutput = Self(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal)
    static let volume = Self(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyScopeOutput)
    static let mute = Self(kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput)
    static let name = Self(kAudioObjectPropertyName, kAudioObjectPropertyScopeGlobal)

    init(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope) {
        self.init(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
}

private extension AudioObjectID {
    static let system = AudioObjectID(kAudioObjectSystemObject)

    func has(_ address: AudioObjectPropertyAddress) -> Bool {
        var address = address
        return self != kAudioObjectUnknown && AudioObjectHasProperty(self, &address)
    }

    func value<Value: BitwiseCopyable>(of address: AudioObjectPropertyAddress, default fallback: Value) -> Value {
        var address = address, value = fallback
        var size = UInt32(MemoryLayout<Value>.size)
        let status = AudioObjectGetPropertyData(self, &address, 0, nil, &size, &value)
        return status == noErr ? value : fallback
    }

    var name: String {
        var address = AudioObjectPropertyAddress.name
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard has(address), AudioObjectGetPropertyData(self, &address, 0, nil, &size, &value) == noErr else { return "" }
        return value?.takeRetainedValue() as String? ?? ""
    }
}
