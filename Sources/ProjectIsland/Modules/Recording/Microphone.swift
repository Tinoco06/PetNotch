import AppKit
import AVFoundation

/// El permiso del micrófono. Se pide al activarlo en la tarjeta, nunca antes. Las pruebas usan uno de mentira.
struct Microphone {
    enum Answer {
        case allowed
        /// Acaba de decir que no.
        case refused
        /// Ya dijo que no otra vez, y macOS no vuelve a preguntar: solo se cambia en Ajustes del Sistema.
        case blocked
    }

    var ask: @MainActor () async -> Answer
    var openSettings: () -> Void

    static let system = Microphone(
        ask: {
            switch AVCaptureDevice.authorizationStatus(for: .audio) {
            case .authorized: .allowed
            case .notDetermined: await AVCaptureDevice.requestAccess(for: .audio) ? .allowed : .refused
            default: .blocked
            }
        },
        openSettings: {
            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone").map { _ = NSWorkspace.shared.open($0) }
        }
    )
}
