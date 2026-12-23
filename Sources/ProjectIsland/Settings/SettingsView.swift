import PetCore
import SwiftUI

/// Todo lo que se puede cambiar, en un solo sitio. Cada cambio se aplica al momento.
struct SettingsView: View {
    @Bindable var island: IslandHost
    let modules: ModuleRegistry
    @Bindable var pet: PetHost
    @Bindable var fullScreen: FullScreenOption
    let login: LoginItem

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $island.isEnabled) {
                    Text("Isla dinámica")
                    Text("Avisos y panel junto al notch")
                }
                ForEach(modules.descriptors, id: \.id) { module in
                    Toggle(isOn: Binding { modules.isOn(module.id) } set: { modules.setEnabled($0, id: module.id) }) {
                        Text(module.name)
                        if let failure = modules.failures[module.id] { Text(failure) }
                    }
                    .disabled(!island.isEnabled)
                }
            } header: {
                Text("Isla")
            }

            Section {
                Toggle(isOn: $pet.isEnabled) {
                    Text("Mostrar a \(pet.name)")
                    if let failure = pet.failure { Text(failure) }
                }
                Group {
                    PetPicker(pet: pet)
                    Picker("Actividad", selection: $pet.activity) {
                        ForEach(PetActivity.allCases, id: \.self) { Text($0.title) }
                    }
                    .pickerStyle(.segmented)
                    .disabled(!pet.isAnimated)
                    Toggle(isOn: $pet.isAnimated) {
                        Text("Animaciones")
                        Text("Sin ellas se queda en poses fijas y gasta aún menos")
                    }
                    LabeledContent(pet.isAway ? "Vuelve en una hora como mucho" : "Descansar de \(pet.name)") {
                        Button(pet.isAway ? "Mostrar ahora" : "Ocultar 1 hora") { pet.isAway ? pet.show() : pet.hide() }
                    }
                }
                .disabled(!pet.isEnabled)
            } header: {
                Text("Mascota")
            }

            Section {
                Toggle(isOn: $fullScreen.isOn) {
                    Text("Mostrar a pantalla completa")
                    Text("La isla y la mascota, también sobre vídeos, juegos y presentaciones")
                }
                Toggle(isOn: Binding { login.isEnabled } set: { login.set($0) }) {
                    Text("Abrir al iniciar sesión")
                    if let note = login.note { Text(note) }
                }
            } header: {
                Text("General")
            } footer: {
                HStack {
                    Text("PetNotch \(Self.version)").foregroundStyle(.secondary)
                    Spacer()
                    Button("Salir de PetNotch") { NSApp.terminate(nil) }
                }
                .padding(.top, 8)
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 460)
    }

    private static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
}
