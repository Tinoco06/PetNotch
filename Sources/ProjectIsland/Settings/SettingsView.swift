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
                    Text("Dynamic island")
                    Text("Alerts and a panel next to the notch")
                }
                ForEach(modules.descriptors, id: \.id) { module in
                    Toggle(isOn: Binding { modules.isOn(module.id) } set: { modules.setEnabled($0, id: module.id) }) {
                        Text(module.name)
                        if let failure = modules.failures[module.id] { Text(failure) }
                    }
                    .disabled(!island.isEnabled)
                }
            } header: {
                Text("Island")
            }

            Section {
                Toggle(isOn: $pet.isEnabled) {
                    Text("Show \(pet.name)")
                    if let failure = pet.failure { Text(failure) }
                }
                Group {
                    PetPicker(pet: pet)
                    Picker("Activity", selection: $pet.activity) {
                        ForEach(PetActivity.allCases, id: \.self) { Text($0.title) }
                    }
                    .pickerStyle(.segmented)
                    .disabled(!pet.isAnimated)
                    Toggle(isOn: $pet.isAnimated) {
                        Text("Animations")
                        Text("Without them it only holds still poses, and uses even less power")
                    }
                    LabeledContent(pet.isAway ? "Back within an hour" : "Take a break from \(pet.name)") {
                        Button(pet.isAway ? "Show now" : "Hide for 1 hour") { pet.isAway ? pet.show() : pet.hide() }
                    }
                }
                .disabled(!pet.isEnabled)
            } header: {
                Text("Pet")
            }

            Section {
                Toggle(isOn: $fullScreen.isOn) {
                    Text("Show over full-screen apps")
                    Text("The island and the pet, also over videos, games and presentations")
                }
                Toggle(isOn: Binding { login.isEnabled } set: { login.set($0) }) {
                    Text("Open at login")
                    if let note = login.note { Text(note) }
                }
            } header: {
                Text("General")
            } footer: {
                HStack {
                    Text(verbatim: "PetNotch \(Self.version)").foregroundStyle(.secondary)
                    Spacer()
                    Button("Quit PetNotch") { NSApp.terminate(nil) }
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
