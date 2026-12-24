import Foundation

/// La app en modo aviso: `ProjectIsland notify done "Compilación"`. Se lo cuenta a la que está abierta y
/// termina. Si no hay ninguna, no pasa nada.
///
/// Siempre acaba bien y sin escribir nada, salvo que se use mal: quien la llama no debe pararse por ella.
enum NotifyCommand {
    static let usage = """
        Uso: ProjectIsland notify done|failed|waiting <nombre>
             ProjectIsland notify claude    (lee de la entrada lo que Claude Code da a sus hooks)

        """

    /// - Returns: `nil` si la app se ha abierto de la forma normal.
    static func run(
        _ arguments: [String] = CommandLine.arguments,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        input: () -> Data = { FileHandle.standardInput.readDataToEndOfFile() },
        send: (TaskNotice) -> Void = { post($0) }
    ) -> Int32? {
        let arguments = arguments.dropFirst()
        guard arguments.first == "notify" else { return nil }
        // La pone macOS en todo lo que nace de una app.
        let app = environment["__CFBundleIdentifier"]
        if arguments.dropFirst() == ["claude"] {
            TaskNotice(claudeEvent: input(), app: app).map(send)
            return 0
        }
        guard let kind = arguments.dropFirst().first.flatMap(TaskNotice.Kind.init),
              let notice = TaskNotice(kind: kind, name: arguments.dropFirst(2).joined(separator: " "), app: app)
        else {
            FileHandle.standardError.write(Data(usage.utf8))
            return 64
        }
        send(notice)
        return 0
    }

    private static func post(_ notice: TaskNotice) {
        DistributedNotificationCenter.default().postNotificationName(
            TaskNotice.notification, object: nil, userInfo: notice.userInfo, deliverImmediately: true
        )
    }
}
