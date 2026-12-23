import Observation
import os
import ServiceManagement

/// Abrir la app al iniciar sesión. Lo guarda macOS, no la app: también se puede quitar desde Ajustes
/// del Sistema.
@Observable
final class LoginItem {
    @ObservationIgnored private let log = Logger(category: "settings")
    private(set) var isEnabled = false
    /// Qué ha fallado o qué falta por hacer, en palabras para el usuario.
    private(set) var note: String?

    func refresh() {
        let status = SMAppService.mainApp.status
        isEnabled = status == .enabled || status == .requiresApproval
        note = status == .requiresApproval
            ? String(localized: "Allow it in System Settings → General → Login Items.") : nil
    }

    func set(_ enabled: Bool) {
        var failure: String?
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            failure = String(localized: "macOS didn’t allow it: \(error.localizedDescription)")
            log.error("arranque automático: \(error.localizedDescription, privacy: .public)")
        }
        refresh()
        // Si solo falta permitirlo, `register` también da error, pero lo útil es decir dónde.
        note = note ?? failure
    }
}
