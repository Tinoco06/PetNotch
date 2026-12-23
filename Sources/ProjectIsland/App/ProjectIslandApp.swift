import AppKit

@main
enum ProjectIslandApp {
    // NSApplication.delegate es una referencia débil: alguien tiene que retenerlo.
    private static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        app.run()
    }
}
