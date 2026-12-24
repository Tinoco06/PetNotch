import PetCore
import SwiftUI

/// Las pestañas de Ajustes. Cada cambio se aplica al momento.
enum SettingsTab: CaseIterable {
    case island, pet, productivity, shortcuts, general

    var name: String {
        switch self {
        case .island: String(localized: "Island")
        case .pet: String(localized: "Pet")
        case .productivity: String(localized: "Productivity")
        case .shortcuts: String(localized: "Shortcuts")
        case .general: String(localized: "General")
        }
    }

    var symbol: String {
        switch self {
        case .island: "macbook"
        case .pet: "pawprint"
        case .productivity: "checklist"
        case .shortcuts: "keyboard"
        case .general: "gearshape"
        }
    }
}

/// Lo que hace falta para enseñarlas todas.
struct SettingsContent {
    let island: IslandHost
    let modules: ModuleRegistry
    let pet: PetHost
    let fullScreen: FullScreenOption
    let login: LoginItem
    let shortcuts: ShortcutOptions

    @ViewBuilder func view(for tab: SettingsTab) -> some View {
        Group {
            switch tab {
            case .island: IslandSettings(island: island, modules: modules, fullScreen: fullScreen)
            case .pet: PetSettings(pet: pet)
            case .productivity: ProductivitySettings(modules: modules)
            case .shortcuts: ShortcutsView(options: shortcuts)
            case .general: GeneralSettings(login: login)
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 480)
    }
}

private struct IslandSettings: View {
    @Bindable var island: IslandHost
    let modules: ModuleRegistry
    @Bindable var fullScreen: FullScreenOption

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $island.isEnabled) {
                    Text("Dynamic island")
                    Text("Alerts and a panel next to the notch")
                }
                Toggle(isOn: $fullScreen.isOn) {
                    Text("Show over full-screen apps")
                    Text("The island and the pet, also over videos, games and presentations")
                }
            }
            Section {
                ForEach(modules.descriptors, id: \.id) { module in
                    Toggle(isOn: Binding { modules.isOn(module.id) } set: { modules.setEnabled($0, id: module.id) }) {
                        Text(module.name)
                        if let note = modules.failures[module.id] ?? module.note { Text(note) }
                    }
                    .disabled(!island.isEnabled)
                    if module.page == .now { modules.options(of: module.id) }
                }
            }
        }
    }
}

/// Las opciones de los módulos que no son de la página principal. Aparte, porque algunas son listas.
private struct ProductivitySettings: View {
    let modules: ModuleRegistry

    var body: some View {
        let shown = modules.descriptors.filter { $0.page != .now && modules.options(of: $0.id) != nil }
        Form {
            ForEach(shown, id: \.id) { module in
                Section(module.name) { modules.options(of: module.id) }
            }
            if shown.isEmpty {
                Text("Turn on Reminders or Calendar to see their options here.").foregroundStyle(.secondary)
            }
        }
    }
}

private struct PetSettings: View {
    @Bindable var pet: PetHost

    var body: some View {
        Form {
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
            }
        }
    }
}

private struct GeneralSettings: View {
    let login: LoginItem

    var body: some View {
        Form {
            Section {
                Toggle(isOn: Binding { login.isEnabled } set: { login.set($0) }) {
                    Text("Open at login")
                    if let note = login.note { Text(note) }
                }
            } footer: {
                HStack {
                    Text(verbatim: "PetNotch \(Self.version)").foregroundStyle(.secondary)
                    Spacer()
                    Button("Quit PetNotch") { NSApp.terminate(nil) }
                }
                .padding(.top, 8)
            }
        }
    }

    private static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
}
