#!/usr/bin/env swift
// Comprueba las ventanas de la app desde fuera, tal como las ve macOS: posición, clics y foco.
// No usa código de la app a propósito: así no hereda sus errores.
//
// Uso: scripts/diagnose.swift [--consumo [segundos] [isla|milo|dormido]]
// Con --consumo compara con PERF-01 (isla), PERF-02 (milo) o PERF-03 (dormido).
// Termina con 0 si todo pasa, 1 si algo falla y 2 si no se puede comprobar.
import AppKit

let bundleID = "com.yojoalabs.projectisland"
let islandLevel = NSWindow.Level.statusBar.rawValue + 1
let petLevel = NSWindow.Level.statusBar.rawValue
var failures = 0

func check(_ passed: Bool, _ text: String) {
    if !passed { failures += 1 }
    print(passed ? "  ✔" : "  ✘", text)
}

func stop(_ reason: String) -> Never {
    print(reason)
    exit(2)
}

func short(_ r: CGRect) -> String {
    String(format: "%g×%g en (%g, %g)", r.width, r.height, r.minX, r.minY)
}

_ = NSApplication.shared

// MARK: Pantallas

/// `notch` es el hueco que deja macOS, algo mayor que el notch físico.
var notchScreen: (screen: CGRect, notch: CGRect)?
print("Pantallas")
for screen in NSScreen.screens {
    let f = screen.frame
    var line = "  \(screen.localizedName): \(short(f)), escala \(screen.backingScaleFactor)"
    if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea, screen.safeAreaInsets.top > 0 {
        let top = screen.safeAreaInsets.top
        let notch = CGRect(x: f.minX + left.width, y: f.maxY - top, width: f.width - left.width - right.width, height: top)
        notchScreen = (f, notch)
        line += ", notch según macOS \(short(notch))"
    } else {
        line += ", sin notch"
    }
    print(line)
}

// MARK: App

let apps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
guard let app = apps.first else { stop("La app no está abierta. Usa scripts/run.sh") }
let pid = app.processIdentifier

if let i = CommandLine.arguments.firstIndex(of: "--consumo") {
    let options = CommandLine.arguments.dropFirst(i + 1)
    measureUsage(pid: pid, seconds: options.lazy.compactMap(Double.init).first ?? 20, against: options.last ?? "isla")
    exit(failures == 0 ? 0 : 1)
}

let session = CGSessionCopyCurrentDictionary() as? [String: Any]
if session?["CGSSessionScreenIsLocked"] as? Bool == true {
    stop("La sesión está bloqueada: desbloquéala y repite.")
}

// CGWindow mide desde arriba de la pantalla principal; AppKit, desde abajo.
let mainHeight = CGDisplayBounds(CGMainDisplayID()).height
struct Window {
    let number: Int
    let level: Int
    let frame: CGRect
}
/// Las que están en pantalla ahora mismo.
let visible: [Window] = (CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []).compactMap {
    guard $0[kCGWindowOwnerPID as String] as? pid_t == pid,
          let number = $0[kCGWindowNumber as String] as? Int, let level = $0[kCGWindowLayer as String] as? Int,
          let bounds = $0[kCGWindowBounds as String] as? NSDictionary, let b = CGRect(dictionaryRepresentation: bounds)
    else { return nil }
    return Window(number: number, level: level, frame: CGRect(x: b.minX, y: mainHeight - b.maxY, width: b.width, height: b.height))
}
func captures(_ window: Window, _ x: CGFloat, _ y: CGFloat) -> Bool {
    NSWindow.windowNumber(at: NSPoint(x: x, y: y), belowWindowWithWindowNumber: 0) == window.number
}

// A pantalla completa la isla se oculta a propósito. Una ventana propia, con la misma opción,
// dice si es el caso.
let probe = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
probe.collectionBehavior = [.canJoinAllSpaces, .fullScreenNone]
probe.alphaValue = 0
probe.orderFrontRegardless()
RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
if notchScreen != nil, !probe.isOnActiveSpace {
    stop("Hay una app a pantalla completa y la isla se oculta, como debe. Sal de ella y repite.")
}
probe.orderOut(nil)

print("Isla (proceso \(pid))")
check(apps.count == 1, "Hay una sola copia abierta")

let islands = visible.filter { $0.level == islandLevel }
if let (screen, notch) = notchScreen {
    check(islands.count == 1, "Su ventana está en pantalla")
    if let island = islands.first {
        let frame = island.frame
        print("    ventana \(short(frame))")
        check(abs(frame.maxY - screen.maxY) < 0.01, "Pegada al borde superior")
        check(abs(frame.midX - screen.midX) <= 0.5, "Centrada en la pantalla, con medio punto de margen")

        /// Hasta dónde llega la forma desde el centro del notch, en pasos de medio punto.
        func reach(_ dx: CGFloat, _ dy: CGFloat) -> CGFloat {
            stride(from: 0, to: frame.width, by: 0.5)
                .first { !captures(island, notch.midX + dx * $0, notch.midY + dy * $0) } ?? frame.width
        }
        // Se dibuja 2 pt por dentro, pero la zona de clic se desvía hasta 1 pt de lo dibujado.
        let left = notch.width / 2 - reach(-1, 0)
        let right = notch.width / 2 - reach(1, 0)
        let bottom = notch.height / 2 - reach(0, -1)
        check([left, right, bottom].allSatisfy { (0.5...5).contains($0) }, String(
            format: "Oculta tras el notch: por dentro %g pt a la izquierda, %g a la derecha y %g por abajo (±1)",
            left, right, bottom
        ))
        let top = stride(from: notch.midX - 60, through: notch.midX + 60, by: 20)
        check(top.allSatisfy { captures(island, $0, screen.maxY - 0.25) }, "Responde en la primera fila de la pantalla")

        // Dos puntos de margen: la línea de las guías va justo por fuera del notch.
        let outer = notch.insetBy(dx: -2, dy: -2)
        var total = 0, blocked = 0
        for x in stride(from: frame.minX + 1, to: frame.maxX, by: 8) {
            for y in stride(from: frame.minY + 1, to: frame.maxY, by: 8) where !outer.contains(NSPoint(x: x, y: y)) {
                total += 1
                if captures(island, x, y) { blocked += 1 }
            }
        }
        check(blocked == 0, "Deja pasar los clics alrededor (\(total - blocked) de \(total) puntos)")
    }

    // El icono de la barra de menús está en el mismo nivel, pero es bajo.
    if let pet = visible.first(where: { $0.level == petLevel && $0.frame.height > 60 }) {
        print("Mascota")
        let frame = pet.frame
        print("    ventana \(short(frame))")
        check(abs(frame.maxY - screen.maxY) < 0.01 && abs(frame.midX - screen.midX) <= 0.5, "Centrada y pegada al borde superior")

        var total = 0, held: [NSPoint] = []
        for x in stride(from: frame.minX + 1, to: frame.maxX, by: 4) {
            for y in stride(from: frame.minY + 1, to: frame.maxY, by: 4) {
                total += 1
                if captures(pet, x, y) { held.append(NSPoint(x: x, y: y)) }
            }
        }
        if let first = held.first {
            let box = held.reduce(CGRect(origin: first, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }
            print("    recibe clics en \(held.count) de \(total) puntos, en \(short(box))")
            // Su lienzo mide 48×33 pt. Si anda, avanza unos puntos mientras se comprueba.
            check(box.width <= 64 && box.height <= 33, "Solo recibe clics sobre su dibujo")
            check(box.minY >= notch.minY, "No sale de la franja de la barra de menús")
        } else {
            print("    ahora no se la ve: está tras el notch o en pausa")
        }
    } else {
        print("Mascota: no está en pantalla")
    }
} else if let screen = NSScreen.screens.first?.frame {
    // Sin notch lo dibuja la app, en la pantalla principal.
    check(islands.count == 1, "Su ventana está en pantalla")
    if let frame = islands.first?.frame {
        print("    ventana \(short(frame))")
        check(abs(frame.maxY - screen.maxY) < 0.01 && abs(frame.midX - screen.midX) <= 0.5, "Centrada y pegada al borde superior")
    }
}
check(!app.isActive, "No tiene el foco")

print(failures == 0 ? "Todo correcto" : "Fallos: \(failures)")
exit(failures == 0 ? 0 : 1)

// MARK: Consumo

func measureUsage(pid: pid_t, seconds: Double, against state: String) {
    let (name, maxCPU, maxWakeups, maxMemory) = switch state {
    case "milo": ("PERF-02", 0.5, 12.0, 40.0)
    case "dormido": ("PERF-03", 0.1, 3.0, 40.0)
    default: ("PERF-01", 0.1, 3.0, 30.0)
    }
    func usage() -> rusage_info_v4 {
        var info = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
        }
        guard result == 0 else { stop("La app se ha cerrado durante la medida. Repítela.") }
        return info
    }
    var timebase = mach_timebase_info()
    mach_timebase_info(&timebase)
    let tick = Double(timebase.numer) / Double(timebase.denom) / 1e9

    let before = usage(), start = Date()
    Thread.sleep(forTimeInterval: seconds)
    let after = usage(), elapsed = Date().timeIntervalSince(start)

    let cpu = Double(after.ri_user_time + after.ri_system_time - before.ri_user_time - before.ri_system_time) * tick / elapsed * 100
    let wakeups = Double(after.ri_interrupt_wkups + after.ri_pkg_idle_wkups - before.ri_interrupt_wkups - before.ri_pkg_idle_wkups) / elapsed
    let memory = Double(after.ri_phys_footprint) / 1_048_576

    print(String(format: "Consumo durante %.0f s, frente a \(name) (medir en release o measure)", elapsed))
    check(cpu <= maxCPU, String(format: "CPU %.3f %% (máx. %g)", cpu, maxCPU))
    check(wakeups <= maxWakeups, String(format: "Despertares/s %.1f (máx. %g)", wakeups, maxWakeups))
    check(memory <= maxMemory, String(format: "Memoria %.1f MB (máx. %g)", memory, maxMemory))
}
