pragma Singleton
import QtQuick

// Duraciones y curvas de RanitaxOS v2.0. Animar solo opacity, scale, y, rotation
// (propiedades baratas para el scene graph, también en llvmpipe).
QtObject {
    // Micro / Rápida
    readonly property int fast: 160
    readonly property int fastEasing: Easing.OutQuint

    // Ambiental / Suave
    readonly property int ambient: 300
    readonly property int ambientEasing: Easing.OutQuart

    // Física / Elástica — valores de diseño (masa, rigidez, amortiguación)
    readonly property real springMass:      1.0
    readonly property real springStiffness: 360
    readonly property real springDamping:   29

    // Conversión a los parámetros de SpringAnimation de Qt:
    readonly property real qtSpring:  Math.sqrt(springStiffness / springMass)
    readonly property real qtDamping: springDamping / (2 * Math.sqrt(springStiffness * springMass))
    readonly property real qtEpsilon: 0.005

    // Perfiles dedicados: ágil (dock, píldoras, pestañas) y fluido (paneles grandes)
    readonly property real snappySpring:  22.0
    readonly property real snappyDamping: 0.78
    readonly property real fluidSpring:   15.5
    readonly property real fluidDamping:  0.84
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
