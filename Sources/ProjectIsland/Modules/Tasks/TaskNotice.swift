import Foundation

/// Lo que cuenta una tarea que corre fuera de la app: una compilación, Claude Code…
struct TaskNotice: Equatable {
    enum Kind: String, CaseIterable {
        case done, failed
        /// Está parada esperando una respuesta.
        case waiting
    }

    /// Un nombre más largo no cabría, y puede venir de cualquier programa.
    static let longestName = 60

    let kind: Kind
    let name: String
    /// La app desde la que se lanzó, para poder ir a ella.
    let app: String?

    init?(kind: Kind, name: String, app: String?) {
        let clean = name.components(separatedBy: .controlCharacters).joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return nil }
        self.kind = kind
        self.name = String(clean.prefix(Self.longestName))
        self.app = app
    }
}

// MARK: Entre procesos

extension TaskNotice {
    /// macOS lo reparte a todas las apps del usuario: aquí no va nada más que lo imprescindible.
    static let notification = Notification.Name("com.yojoalabs.projectisland.task")

    var userInfo: [String: String] {
        var info = ["kind": kind.rawValue, "name": name]
        info["app"] = app
        return info
    }

    init?(userInfo: [AnyHashable: Any]?) {
        guard let kind = (userInfo?["kind"] as? String).flatMap(Kind.init), let name = userInfo?["name"] as? String
        else { return nil }
        self.init(kind: kind, name: name, app: userInfo?["app"] as? String)
    }
}

// MARK: Claude Code

extension TaskNotice {
    /// Lo que Claude Code entrega a sus hooks. Trae más, también texto de la conversación: no se lee.
    private struct ClaudeEvent: Decodable {
        let hook_event_name: String
        let cwd: String
        let notification_type: String?
    }

    /// `nil` si no es de los que interesan.
    init?(claudeEvent data: Data, app: String?) {
        guard let event = try? JSONDecoder().decode(ClaudeEvent.self, from: data) else { return nil }
        let kind: Kind
        switch (event.hook_event_name, event.notification_type) {
        case ("Stop", _): kind = .done
        case ("StopFailure", _): kind = .failed
        case ("Notification", "permission_prompt"), ("Notification", "elicitation_dialog"),
             ("Notification", "agent_needs_input"): kind = .waiting
        default: return nil
        }
        self.init(kind: kind, name: Self.project(at: event.cwd), app: app)
    }

    /// La carpeta del proyecto. Si es una copia de trabajo de Claude, la del proyecto del que sale.
    private static func project(at path: String) -> String {
        let folder = path.range(of: "/.claude/worktrees/").map { String(path[..<$0.lowerBound]) } ?? path
        return URL(filePath: folder).lastPathComponent
    }
}
