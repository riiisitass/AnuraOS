import QtQuick
import "../theme"
import "../services"

// Símbolo de AnuraOS (5B) animado, armado con sus tres piezas vectoriales exactas
// (shell/assets/anura-part-{ola-sup,ola-inf,gota}-{blanco,tinta}.svg, mismo viewBox 64×64 y mismo
// traslado óptico: encajan píxel a píxel con anura-logo-display.svg). Sin QtQuick.Shapes.
//
// Entrada en dos tiempos: las olas llegan en diagonales opuestas y encajan (500 ms OutCubic);
// a los 240 ms la gota emerge con rebote elástico. Reposo vivo opcional (idlePulse): la gota
// flota y pulsa, las olas respiran apenas. El reposo solo corre visible, con la ventana abierta,
// `active` y fuera del Modo Juego: oculto no queda ningún timer ni animación andando.
//
//   AnuraLogoAnimated { size: 88; idlePulse: true; active: step === 0 }
//   logo.replay()
Item {
    id: root

    property int size: 88
    property bool onAccent: false
    property bool playing: true          // reproduce la entrada al aparecer
    property bool idlePulse: false
    property bool active: true           // quien lo usa puede apagar el reposo (p. ej. otro paso del asistente)
    readonly property bool white: onAccent || Theme.isDark
    readonly property real k: size / 64  // unidades del viewBox → px

    implicitWidth: size
    implicitHeight: size

    // progreso de la entrada: olas (0→1, OutCubic) y gota (0→1, resorte con rebote)
    property real waveT: playing ? 0 : 1
    property real dropT: playing ? 0 : 1
    property bool _spring: false
    Behavior on dropT { enabled: root._spring; SpringAnimation { spring: 3.4; damping: 0.22; mass: 1.0; epsilon: 0.002 } }

    // reposo: −1 ↔ 1 alrededor de 0 (en 0 el símbolo queda exacto)
    property real breath: 0
    readonly property bool _windowShown: Window.window ? Window.window.visible : true

    function replay() {
        intro.stop(); dropDelay.stop()
        _spring = false
        waveT = 0; dropT = 0
        intro.start()
        dropDelay.start()
    }
    Component.onCompleted: if (playing) replay()

    NumberAnimation { id: intro; target: root; property: "waveT"; from: 0; to: 1; duration: Motion.enter; easing.type: Easing.OutCubic }
    Timer { id: dropDelay; interval: 240; onTriggered: { root._spring = true; root.dropT = 1 } }

    SequentialAnimation {
        id: idle
        loops: Animation.Infinite
        running: root.idlePulse && root.active && root.visible && root._windowShown
                 && !SystemStatus.gameMode && root.waveT >= 1
        NumberAnimation { target: root; property: "breath"; to: 1; duration: Motion.breath / 2; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "breath"; to: -1; duration: Motion.breath; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "breath"; to: 0; duration: Motion.breath / 2; easing.type: Easing.InOutSine }
        onRunningChanged: if (!running) root.breath = 0
    }

    readonly property string tone: white ? "blanco" : "tinta"
    function src(p) { return Qt.resolvedUrl("../assets/anura-part-" + p + "-" + tone + ".svg") }

    // ola de arriba: entra desde (−10, −8)
    Image {
        anchors.fill: parent
        source: root.src("ola-sup")
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        smooth: true; mipmap: true
        opacity: root.waveT
        transform: [
            Scale { origin.x: root.size * 0.42; origin.y: root.size * 0.36
                    xScale: (0.92 + 0.08 * root.waveT) * (1 + 0.006 * root.breath); yScale: xScale },
            Translate { x: -10 * root.k * (1 - root.waveT); y: -8 * root.k * (1 - root.waveT) }
        ]
    }
    // ola de abajo: entra desde (+10, +8)
    Image {
        anchors.fill: parent
        source: root.src("ola-inf")
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        smooth: true; mipmap: true
        opacity: root.waveT
        transform: [
            Scale { origin.x: root.size * 0.52; origin.y: root.size * 0.68
                    xScale: (0.92 + 0.08 * root.waveT) * (1 - 0.006 * root.breath); yScale: xScale },
            Translate { x: 10 * root.k * (1 - root.waveT); y: 8 * root.k * (1 - root.waveT) }
        ]
    }
    // gota: emerge desde (−4, +4) con rebote; en reposo flota ±1.2 px y pulsa 0.96 ↔ 1.05
    Image {
        anchors.fill: parent
        source: root.src("gota")
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        smooth: true; mipmap: true
        opacity: Math.min(1, root.dropT * 1.6)
        transform: [
            Scale { origin.x: 50.23 * root.k; origin.y: 20.22 * root.k
                    xScale: (0.15 + 0.85 * root.dropT) * (1 + (root.breath >= 0 ? 0.05 : 0.04) * root.breath); yScale: xScale },
            Translate { x: -4 * root.k * (1 - root.dropT)
                        y: 4 * root.k * (1 - root.dropT) - 1.2 * root.breath }
        ]
    }
}
