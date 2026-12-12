pragma Singleton
import QtQuick

// Duraciones y curvas de RanitaxOS v2.0. Animar solo opacity, scale, y, rotation
// (propiedades baratas para el scene graph, también en llvmpipe).
QtObject {
    // Micro / Rápida
    readonly property int fast: 150
    readonly property int fastEasing: Easing.OutCubic

    // Ambiental / Suave
    readonly property int ambient: 320
    readonly property int ambientEasing: Easing.InOutQuad

    // Física / Elástica — valores de diseño (masa, rigidez, amortiguación)
    readonly property real springMass:      1.0
    readonly property real springStiffness: 320
    readonly property real springDamping:   26

    // Conversión a los parámetros de SpringAnimation de Qt:
    //   spring  = sqrt(k / m)              ≈ 17.9
    //   damping = c / (2 · sqrt(k · m))    ≈ 0.73 (razón de amortiguación)
    readonly property real qtSpring:  Math.sqrt(springStiffness / springMass)
    readonly property real qtDamping: springDamping / (2 * Math.sqrt(springStiffness * springMass))
    readonly property real qtEpsilon: 0.005
}

/* ── hyprland.conf ──────────────────────────────────────────
animations {
    enabled = true
    bezier = ranitax, 0.16, 1, 0.3, 1
    animation = windowsIn, 1, 4, ranitax, popin 90%
    animation = windowsOut, 1, 4, ranitax, popin 90%
    animation = windowsMove, 1, 4, ranitax
    animation = fade, 1, 3, ranitax
    animation = layers, 1, 4, ranitax, fade
    animation = workspaces, 1, 4, ranitax, slide
}
─────────────────────────────────────────────────────────── */
