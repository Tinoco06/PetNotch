import AppKit

extension NSMenuItem {
    /// Opción de menú que ejecuta una función.
    convenience init(_ title: String, isOn: Bool = false, run: @escaping () -> Void) {
        let action = MenuAction(run)
        self.init(title: title, action: #selector(MenuAction.choose), keyEquivalent: "")
        target = action
        // `target` no retiene.
        representedObject = action
        state = isOn ? .on : .off
    }
}

private final class MenuAction: NSObject {
    private let run: () -> Void

    init(_ run: @escaping () -> Void) { self.run = run }

    @objc func choose() { run() }
}
