/// Modo concentración: mientras dura, en la isla solo aparece lo importante.
///
/// Lo pone el usuario, o un módulo mientras lo necesite. Lo que haga el usuario manda: si lo quita a
/// mitad, no vuelve solo, y si ya estaba puesto, nadie se lo quita.
public struct FocusMode: Sendable, Equatable {
    public private(set) var isOn = false
    /// Lo encendió un módulo, y no el usuario.
    private var isBorrowed = false

    public init() {}

    /// El usuario lo cambia.
    public mutating func toggle() {
        isOn.toggle()
        isBorrowed = false
    }

    /// Un módulo empieza o termina de necesitarlo.
    public mutating func hold(_ isNeeded: Bool) {
        if isNeeded, !isOn {
            (isOn, isBorrowed) = (true, true)
        } else if !isNeeded, isBorrowed {
            (isOn, isBorrowed) = (false, false)
        }
    }
}
