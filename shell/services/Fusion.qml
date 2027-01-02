pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

// Fusión Anura: estado compartido de la onda del desbloqueo y del inicio de sesión
// (components/FusionSurface.qml dibuja; modules/lock/LockCurtain.qml y FusionIntro.qml la animan).
Singleton {
    id: root

    // barra y dock: 0 = escondidos tras el bloqueo, 1 = en su lugar. Durante la onda entran
    // justo detrás del anillo (TopBar y Dock se desplazan con esto; quieto en 1 no cuesta nada)
    // Arranca en 0: al iniciar la sesión la intro decide en unos milisegundos; si no hay intro, shell.qml
    // la pone en 1 (y un seguro la pone en 1 a los 4 s pase lo que pase). Así la barra y el dock no
    // asoman un instante antes de la intro.
    property real chrome: 0
    Timer { interval: 4000; running: true; onTriggered: if (!root.introRunning && !root.holdChrome) root.chrome = 1 }
    property bool introRunning: false
    // primer inicio: la bienvenida es la presentación. Barra, dock e íconos esperan detrás y entran al terminarla
    // (antes se asomaban un instante entre el símbolo del arranque y la bienvenida)
    property bool holdChrome: false
    function reveal() { holdChrome = false; if (Prefs.calm) { chrome = 1; return } enter.restart() }
    NumberAnimation { id: enter; target: root; property: "chrome"; from: 0; to: 1; duration: 700; easing.type: Easing.OutCubic }
    // seguro: si la bienvenida no llega a abrirse, el escritorio aparece igual
    Timer { interval: 30000; running: root.holdChrome; onTriggered: if (Overlays.active !== "setup") root.reveal() }

    // llvmpipe o máquina virtual: la onda sigue, pero sin desenfoque de 9 muestras, agua ni paralaje
    property bool lowPower: true
    Process {
        running: true
        command: ["sh", "-c", "systemd-detect-virt -q && { echo bajo; exit; }; command -v glxinfo >/dev/null || { echo alto; exit; }; glxinfo -B 2>/dev/null | grep -qiE 'llvmpipe|softpipe' && echo bajo || echo alto"]
        stdout: StdioCollector { onStreamFinished: root.lowPower = this.text.trim() !== "alto" }
    }

    // agua en el bloqueo, con cualquier fondo; se apaga en Personalizar › Fondo
    readonly property bool water: Prefs.lockWater !== "no"

    // color del destello: el dominante del fondo (lo mide Wallpaper.qml)
    readonly property vector3d tint: Qt.vector3d(Theme.wallTint.r, Theme.wallTint.g, Theme.wallTint.b)

    // OutCubic, para las curvas que se arman a mano desde un avance lineal
    function outCubic(t) { const u = 1 - Math.max(0, Math.min(1, t)); return 1 - u * u * u }
}
