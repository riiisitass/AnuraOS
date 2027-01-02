// GENERADO desde assets/tokens/tokens.json por scripts/gen-tokens.py — NO editar a mano.
pragma Singleton
import QtQuick

// Duraciones y curva estándar de AnuraOS: una sola voz de movimiento.
// Respeta prefers-reduced-motion / Modo Ligero mediante `reduced` (lo enlaza Prefs.qml).
QtObject {
    property bool reduced: false

    // Escala estándar (ms)
    readonly property int fast:    reduced ? 0 : 160     // hover/press de controles
    readonly property int flyout:  reduced ? 0 : 180   // flyouts, menús, launcher, tooltips
    readonly property int medium:  reduced ? 0 : 220   // ventanas, tabs y páginas
    readonly property int slow:    reduced ? 0 : 320     // transiciones grandes

    readonly property var stdCurve: [0.2, 0.8, 0.2, 1.0, 1.0, 1.0]
    readonly property int fastEasing: Easing.OutQuart
    readonly property int ambient: medium
    readonly property int ambientEasing: Easing.OutQuart

    // Escala extendida (compatibilidad)
    readonly property int shake:   reduced ? 0 : 55
    readonly property int nudge:   reduced ? 0 : 80
    readonly property int press:   reduced ? 0 : 110
    readonly property int release: medium
    readonly property int settle:  slow
    readonly property int enter:   slow
    readonly property int pulse:   700
    readonly property int reveal:  medium
    readonly property int spin:    1100
    readonly property int breath:  1600
    readonly property int drift:   2400
    readonly property int orbit:   11000
    readonly property int fusionBoot: 1300
    readonly property int fusionWave: 1250
    readonly property int setupIntro: 1500

    // Resortes amortiguados (sin rebote excesivo)
    readonly property real springMass:      1.0
    readonly property real springStiffness: 380
    readonly property real springDamping:   34
    readonly property real qtSpring:  Math.sqrt(springStiffness / springMass)
    readonly property real qtDamping: springDamping / (2 * Math.sqrt(springStiffness * springMass))
    readonly property real qtEpsilon: 0.005

    readonly property real snappySpring:  22.0
    readonly property real snappyDamping: 0.86
    readonly property real fluidSpring:   16.5
    readonly property real fluidDamping:  0.90
}
