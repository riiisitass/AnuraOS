pragma Singleton
import QtQuick

// Duraciones y curvas de AnuraOS v2. Animar solo opacity, scale, y, rotation
// (propiedades baratas para el scene graph, también en llvmpipe).
QtObject {
    // Micro / Rápida
    readonly property int fast: 160
    readonly property int fastEasing: Easing.OutQuint

    // Ambiental / Suave
    readonly property int ambient: 300
    readonly property int ambientEasing: Easing.OutQuart

    // Escala completa, de menor a mayor (ms). Un movimiento nuevo usa el escalón que le toque, no un número suelto.
    readonly property int shake:   55       // cada vaivén de un «no» (contraseña incorrecta)
    readonly property int nudge:   80       // paso corto dentro de un vaivén
    readonly property int press:   110      // hundirse o saltar al hacer clic
    readonly property int release: 220      // volver de ese clic
    readonly property int settle:  420      // asentarse, cambiar de color un fondo entero
    readonly property int enter:   500      // entrar o salir algo grande
    readonly property int pulse:   700      // medio latido de un aviso; barras de avance
    readonly property int reveal:  900      // aparición en cascada
    readonly property int spin:    1100     // una vuelta de «cargando»
    readonly property int breath:  1600     // respiración del logo
    readonly property int drift:   2400     // vaivén de fondo
    readonly property int orbit:   11000    // vuelta de los íconos al buscar actualizaciones
    // coreografías con tiempo propio
    readonly property int fusionBoot: 1300  // Fusión Anura: del arranque al fondo
    readonly property int fusionWave: 1250  // Fusión Anura: la onda al desbloquear
    readonly property int setupIntro: 1500  // bienvenida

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
    bezier = anura, 0.16, 1, 0.3, 1
    animation = windowsIn, 1, 4, anura, popin 90%
    animation = windowsOut, 1, 4, anura, popin 90%
    animation = windowsMove, 1, 4, anura
    animation = fade, 1, 3, anura
    animation = layers, 1, 4, anura, fade
    animation = workspaces, 1, 4, anura, slide
}
─────────────────────────────────────────────────────────── */
