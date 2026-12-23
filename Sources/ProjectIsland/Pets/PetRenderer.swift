import CoreGraphics
import Foundation
import PetCore

/// Dibuja a la mascota. No sabe qué hace ni por qué.
///
/// Las posiciones van en píxeles de arte desde el centro del notch. Con este protocolo, pasar a
/// SpriteKit solo cambiaría la clase que lo cumple.
protocol PetRenderer: AnyObject {
    /// Dónde se ve ahora, también a mitad de un paseo.
    var x: Int { get }
    /// Lo que ocupa en la ventana, estando quieta.
    var spriteFrame: CGRect { get }

    /// - Parameter rate: velocidad de la animación. Con 0 se queda en una pose.
    func play(_ clip: PetSprites.Clip, rate: Double)
    func face(_ facing: PetFacing)
    /// Con duración 0 cambia de sitio con un fundido.
    func move(to x: Int, duration: TimeInterval)
    /// Deja de moverse justo donde se ve.
    func stop()
    /// Desaparece y deja de gastar. Conserva el sitio.
    func hide()
}
